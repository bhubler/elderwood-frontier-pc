extends Node2D

const Layout := preload("res://scripts/frontier/overworld_layout.gd")
const ForestLayout := preload("res://scripts/forest_layout.gd")
const WorldCollision := preload("res://scripts/world_collision.gd")
const Vegetation := preload("res://scripts/wilderness_vegetation.gd")
const Ruins := preload("res://scripts/frontier/awakening_ruins.gd")
const CHUNK_SIZE := 880
const OVERHAUL_ROOT := "res://art/overhaul/environment/vegetation/pinewood_pilot/"
const LANDMARKS := [Layout.CARAVAN, Layout.WATCH, Layout.CRYPT, Layout.CABIN, Layout.SHRINE, Ruins.ENTRANCE + Vector2(0, -110)]
const GROVE_PATH := "res://art/landmarks/pine_grove.png"

var player: Node2D
var grove: Texture2D
var vegetation: Vegetation
var chunks: Dictionary = {}
var center := Vector2i(9999, 9999)
var active_chunks: Array[Vector2i] = []
var pending_chunks: Array[Vector2i] = []
var unfinished: Dictionary = {}
var overhaul_trees: Array[Dictionary] = []
var overhaul_shadow: Texture2D
var tree_depth_groups: Dictionary = {}

func _ready() -> void:
    if DirAccess.dir_exists_absolute(Vegetation.PACK_ROOT):
        vegetation = Vegetation.new()
        vegetation.use_authored_layout = true
        add_child(vegetation)
    _load_overhaul_trees()
    grove = load(GROVE_PATH)
    resume_at_player()

func resume_at_player() -> void:
    _set_center(Vector2i((player.position / CHUNK_SIZE).floor()))
    # Finish the nearby landing area before the transition releases the player.
    for key in pending_chunks:
        _grow_chunk(key, 16)
    pending_chunks.clear()
    _update_tree_depth()

func update_player_chunk() -> void:
    var current := Vector2i((player.position / CHUNK_SIZE).floor())
    if current != center:
        _set_center(current)
    _update_tree_depth()

func stream_next_trees() -> void:
    if not pending_chunks.is_empty() and _grow_chunk(pending_chunks.back(), 4):
        pending_chunks.pop_back()

func _set_center(current: Vector2i) -> void:
    center = current
    pending_chunks.clear()
    var nearby: Array[Vector2i] = []
    for offset in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
        Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
        var key: Vector2i = center + offset
        if not Rect2(Vector2(key) * CHUNK_SIZE, Vector2.ONE * CHUNK_SIZE).intersects(Layout.FOREST.grow(710)):
            continue
        nearby.append(key)
        if not chunks.has(key) or unfinished.has(key):
            pending_chunks.push_front(key)
        if chunks.has(key) and key not in active_chunks:
            var chunk: Node2D = chunks[key]
            chunk.process_mode = Node.PROCESS_MODE_INHERIT
            chunk.show()
    for key in active_chunks:
        if key in nearby or not chunks.has(key):
            continue
        var chunk: Node2D = chunks[key]
        chunk.hide()
        chunk.process_mode = Node.PROCESS_MODE_DISABLED
    active_chunks = nearby

func _grow_chunk(key: Vector2i, slots: int) -> bool:
    if not chunks.has(key):
        var node := Node2D.new()
        node.position = Vector2(key) * CHUNK_SIZE
        add_child(node)
        chunks[key] = node
        var generator := RandomNumberGenerator.new()
        generator.seed = hash(key) + 937721
        unfinished[key] = [0, generator]
    var chunk: Node2D = chunks[key]
    var progress: Array = unfinished[key]
    var rng: RandomNumberGenerator = progress[1]
    var road_check_bounds := Rect2(chunk.position - Vector2(0, 90), Vector2(CHUNK_SIZE, CHUNK_SIZE + 90))
    var nearby_roads := ForestLayout.routes_near_bounds(Layout.FOREST_ROADS, road_check_bounds, 113.0)
    var end := mini(int(progress[0]) + slots, 16)
    for index in range(int(progress[0]), end):
        var column := index >> 2
        var row := index % 4
        var p := Vector2(column, row) * 220 + Vector2(rng.randf_range(35, 174), rng.randf_range(35, 174))
        var world_point := p + chunk.position
        if not Layout.FOREST.grow(710).has_point(world_point):
            continue
        if world_point.distance_to(Layout.FOREST_WEST) < 210.0 or _near_landmark(world_point):
            continue
        if ForestLayout.near_route(world_point, nearby_roads, 112.0) \
            or ForestLayout.near_route(world_point - Vector2(0, 90), nearby_roads, 113.0):
            continue
        var selection := rng.randi()
        var bundled := false
        if is_instance_valid(vegetation) and not vegetation.tree_scenes.is_empty():
            bundled = _place_overhaul_tree(chunk, p, selection, nearby_roads, world_point)
        if not bundled:
            bundled = is_instance_valid(vegetation) and vegetation.place_tree(chunk, p, selection)
        if not bundled:
            var sprite := Sprite2D.new()
            sprite.texture = grove
            sprite.position = p
            sprite.offset.y = -grove.get_height() * 0.5
            sprite.z_index = -2
            chunk.add_child(sprite)
        if Layout.FOREST.has_point(world_point):
            if bundled:
                WorldCollision.circle(chunk, "TreeTrunk", p, 12.0)
            else:
                WorldCollision.box(chunk, "Roots", Rect2(p - Vector2(45, 30), Vector2(90, 25)))
    if end == 16:
        unfinished.erase(key)
        return true
    progress[0] = end
    return false

# Optional local artwork pack. Never regenerate textures on area entry.
# An incomplete pack retains the existing vegetation path.
func _load_overhaul_trees() -> void:
    var manifest_path := OVERHAUL_ROOT + "trees.json"
    if not FileAccess.file_exists(manifest_path):
        return
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
    if not parsed is Dictionary:
        return
    var entries: Variant = parsed.get("trees", [])
    if not entries is Array or entries.is_empty():
        return
    var loaded: Array[Dictionary] = []
    for entry in entries:
        if not entry is Dictionary:
            return
        var filename := str(entry.get("file", ""))
        if filename.is_empty() or filename.get_file() != filename:
            return
        var height := float(entry.get("height", 0))
        if height <= 0.0 or height > 450.0:
            return
        var path := OVERHAUL_ROOT + filename
        if not ResourceLoader.exists(path):
            push_warning("Pinewood pilot artwork incomplete; retaining original trees.")
            return
        var texture := load(path) as Texture2D
        if texture == null:
            return
        loaded.append({"texture": texture, "height": height, "age": str(entry.get("age", "mature"))})
    overhaul_trees = loaded
    var shadow_path := OVERHAUL_ROOT + "contact_shadow.png"
    if ResourceLoader.exists(shadow_path):
        overhaul_shadow = load(shadow_path) as Texture2D

func _place_overhaul_tree(parent: Node2D, pos: Vector2, selection: int, nearby_roads: Array, world_point: Vector2) -> bool:
    if overhaul_trees.is_empty():
        return false
    var entry: Dictionary = overhaul_trees[posmod(selection, overhaul_trees.size())]
    # Keep large canopies away from road approaches without moving the existing trunk.
    if float(entry["height"]) > 300.0 and ForestLayout.near_route(world_point, nearby_roads, 210.0):
        for offset in range(1, overhaul_trees.size()):
            var candidate: Dictionary = overhaul_trees[posmod(selection + offset, overhaul_trees.size())]
            if float(candidate["height"]) <= 300.0:
                entry = candidate
                break
    var texture: Texture2D = entry["texture"]
    var height: float = entry["height"]
    var factor := height / float(texture.get_height())
    if overhaul_shadow != null:
        var shadow := Sprite2D.new()
        shadow.name = "TreeContactShadow"
        shadow.texture = overhaul_shadow
        shadow.position = pos
        shadow.scale = Vector2(texture.get_width() * factor * 0.44 / overhaul_shadow.get_width(), height * 0.12 / overhaul_shadow.get_height())
        shadow.z_index = -1
        parent.add_child(shadow)
    var tree := Sprite2D.new()
    tree.name = "OverhaulTree"
    tree.texture = texture
    tree.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    tree.position = pos
    tree.scale = Vector2.ONE * factor
    tree.offset = Vector2(0, -texture.get_height() * 0.5)
    parent.add_child(tree)
    if not tree_depth_groups.has(parent):
        tree_depth_groups[parent] = []
    tree_depth_groups[parent].append(tree)
    _set_tree_depth(tree)
    return true

# Compare the player's physical feet with each grounded tree anchor.
# Only active chunk sprites are visited; collisions and shadow layers stay unchanged.
func _update_tree_depth() -> void:
    for key in active_chunks:
        if not chunks.has(key):
            continue
        for tree in tree_depth_groups.get(chunks[key], []):
            if is_instance_valid(tree):
                _set_tree_depth(tree)

func _set_tree_depth(tree: Sprite2D) -> void:
    var player_feet_y := player.global_position.y + 16.0
    var target := player.z_index + 1 if player_feet_y < tree.global_position.y else player.z_index - 1
    if tree.z_index != target:
        tree.z_index = target

func _near_landmark(where: Vector2) -> bool:
    for landmark in LANDMARKS:
        if where.distance_to(landmark) < 240.0:
            return true
    return false
