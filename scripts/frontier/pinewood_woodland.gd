extends Node2D

const Layout := preload("res://scripts/frontier/overworld_layout.gd")
const ForestLayout := preload("res://scripts/forest_layout.gd")
const WorldCollision := preload("res://scripts/world_collision.gd")
const Vegetation := preload("res://scripts/wilderness_vegetation.gd")
const Ruins := preload("res://scripts/frontier/awakening_ruins.gd")
const FloorDressing := preload("res://scripts/frontier/pinewood_floor_dressing.gd")
const StaticShadows := preload("res://scripts/frontier/pinewood_static_shadows.gd")
const Occlusion := preload("res://scripts/frontier/scenery_occlusion.gd")
var occlusion := Occlusion.new()
const PLAYER_FADE_INTERVAL := 0.05
const PLAYER_TREE_ALPHA := 0.18
const PLAYER_FADE_SPEED := 7.0
var _player_fade_clock := 0.0
var _player_faded: Dictionary = {}
var _player_covering: Dictionary = {}
const CHUNK_SIZE := 880
const OVERHAUL_ROOT := "res://art/overhaul/environment/vegetation/pinewood_pilot/"
const LANDMARKS := [Layout.CARAVAN, Layout.WATCH, Layout.CRYPT, Layout.CABIN, Layout.SHRINE, Ruins.ENTRANCE + Vector2(0, -110)]
const GROVE_PATH := "res://art/landmarks/pine_grove.png"
# Ground-plane footprints measured against the installed pilot sprites at their
# approved display heights. Vector4 = offset x/y, horizontal/vertical radius.
# Deliberately excludes the canopy and thin root tips.
const TREE_FOOTPRINTS := {
    "ef_tree_ancientoak_01.png": Vector4(-8, -34, 89, 31),
    "ef_tree_ancientpine_01.png": Vector4(-3, -32, 68, 28),
    "ef_tree_dead_01.png": Vector4(-6, -17, 24, 14),
    "ef_tree_dead_02.png": Vector4(-46, -18, 25, 15),
    "ef_tree_dead_03.png": Vector4(-30, -17, 32, 15),
    "ef_tree_juvenileoak_01.png": Vector4(0, -5, 7, 5),
    "ef_tree_juvenileoak_02.png": Vector4(2, -6, 8, 5),
    "ef_tree_largeoak_01.png": Vector4(-4, -24, 55, 21),
    "ef_tree_largeoak_02.png": Vector4(-9, -24, 53, 21),
    "ef_tree_largepine_01.png": Vector4(1, -13, 24, 12),
    "ef_tree_largepine_02.png": Vector4(0, -14, 30, 13),
    "ef_tree_oak_01.png": Vector4(-4, -21, 49, 18),
    "ef_tree_oak_02.png": Vector4(-8, -20, 44, 17),
    "ef_tree_oak_03.png": Vector4(-9, -20, 48, 18),
    "ef_tree_pine_01.png": Vector4(3, -10, 20, 9),
    "ef_tree_pine_02.png": Vector4(1, -10, 20, 9),
    "ef_tree_pine_03.png": Vector4(-2, -12, 23, 10),
    "ef_tree_saplingoak_01.png": Vector4(0, -3, 5, 3),
    "ef_tree_saplingoak_02.png": Vector4(0, -3, 5, 3),
    "ef_tree_young_01.png": Vector4(0, -5, 7, 5),
    "ef_tree_young_02.png": Vector4(0, -5, 7, 5),
    "ef_tree_young_03.png": Vector4(0, -3, 5, 3),
}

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
# Tree visuals share the player's canvas parent so Godot sorts them by ground Y.
# Collision and contact shadows stay owned by the original streamed chunks.
const PLAYER_FEET_OFFSET := Vector2(0, 16)
var depth_parent: Node2D
var original_y_sort := false
var tree_visuals: Array[Sprite2D] = []
var sorted_visuals_by_chunk: Dictionary = {}
var floor_library: Dictionary = {}
var shadow_library: Dictionary = {}
var lighting_phase := "day"
var ambient_light: CanvasModulate
var shadow_layers: Array[StaticShadows] = []

func _ready() -> void:
    if DirAccess.dir_exists_absolute(Vegetation.PACK_ROOT):
        vegetation = Vegetation.new()
        vegetation.use_authored_layout = true
        add_child(vegetation)
    _load_overhaul_trees()
    if not overhaul_trees.is_empty():
        depth_parent = player.get_parent() as Node2D
        original_y_sort = depth_parent.y_sort_enabled
        visibility_changed.connect(_sync_depth_sort)
        _sync_depth_sort()
        floor_library = FloorDressing.load_library()
        shadow_library = StaticShadows.load_library(overhaul_trees)
        if not shadow_library.is_empty():
            ambient_light = CanvasModulate.new()
            ambient_light.name = "WoodlandAmbient"
            ambient_light.color = shadow_library[lighting_phase]["ambient"]
            add_child(ambient_light)
            visibility_changed.connect(_sync_ambient_visibility)
            _sync_ambient_visibility()
    grove = load(GROVE_PATH)
    resume_at_player()

func resume_at_player() -> void:
    _set_center(Vector2i((player.position / CHUNK_SIZE).floor()))
    # Finish the nearby landing area before the transition releases the player.
    for key in pending_chunks:
        _grow_chunk(key, 16)
    pending_chunks.clear()

func update_player_chunk() -> void:
    var current := Vector2i((player.position / CHUNK_SIZE).floor())
    if current != center:
        _set_center(current)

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
        node.set_meta("floor_tree_bases", [])
        add_child(node)
        chunks[key] = node
        if not shadow_library.is_empty():
            var layer := StaticShadows.new()
            layer.configure(shadow_library, lighting_phase)
            node.add_child(layer)
            shadow_layers.append(layer)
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
        var custom := false
        if is_instance_valid(vegetation) and not vegetation.tree_scenes.is_empty():
            custom = _place_overhaul_tree(chunk, p, selection, nearby_roads, world_point)
        var bundled := custom
        if not bundled:
            bundled = is_instance_valid(vegetation) and vegetation.place_tree(chunk, p, selection)
        if not bundled:
            var sprite := Sprite2D.new()
            sprite.texture = grove
            sprite.position = p
            sprite.offset.y = -grove.get_height() * 0.5
            sprite.z_index = -2
            chunk.add_child(sprite)
        if Layout.FOREST.has_point(world_point) and not custom:
            if bundled:
                WorldCollision.circle(chunk, "TreeTrunk", p, 12.0)
            else:
                WorldCollision.box(chunk, "Roots", Rect2(p - Vector2(45, 30), Vector2(90, 25)))
    if end == 16:
        if not floor_library.is_empty() and is_instance_valid(depth_parent):
            var dressing := FloorDressing.new()
            chunk.add_child(dressing)
            dressing.populate(chunk, key, chunk.get_meta("floor_tree_bases", []), floor_library, _attach_floor_visual)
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
        loaded.append({"texture": texture, "height": height, "age": str(entry.get("age", "mature")), "file": filename})
    overhaul_trees = loaded
    var shadow_path := OVERHAUL_ROOT + "contact_shadow.png"
    if ResourceLoader.exists(shadow_path):
        overhaul_shadow = load(shadow_path) as Texture2D

func _place_overhaul_tree(parent: Node2D, pos: Vector2, selection: int, nearby_roads: Array, world_point: Vector2, solid: bool = true) -> bool:
    if overhaul_trees.is_empty() or not is_instance_valid(depth_parent):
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
    tree.set_meta("silhouette_occluder", true)
    tree.texture = texture
    tree.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    var footprint: Vector4 = TREE_FOOTPRINTS.get(entry["file"], Vector4(0, -10, 12, 10))
    var ground_center := Vector2(footprint.x, footprint.y)
    var shadow_layer := parent.get_node_or_null("StaticTreeShadows") as StaticShadows
    if shadow_layer != null:
        shadow_layer.add_tree(str(entry["file"]), pos + Vector2(0, ground_center.y))
    # Shift the sort origin to the trunk, compensating for the player's feet
    # offset. Counter-shift the sprite artwork to preserve its exact position.
    var anchor_shift := ground_center - PLAYER_FEET_OFFSET
    tree.scale = Vector2.ONE * factor
    tree.offset = Vector2(0, -texture.get_height() * 0.5) - anchor_shift / factor
    # Use the shared sorted-visual hook for both trees and taller floor props.
    _attach_floor_visual(parent, tree, pos + anchor_shift)
    var bases: Array = parent.get_meta("floor_tree_bases", [])
    bases.append({"center": pos + ground_center, "radius": maxf(footprint.z, footprint.w), "file": str(entry["file"])})
    parent.set_meta("floor_tree_bases", bases)
    if solid and Layout.FOREST.has_point(world_point):
        _add_tree_footprint(parent, pos + ground_center, Vector2(footprint.z, footprint.w))
    return true

# One convex ground-plane collider per custom tree, attached to its existing
# streamed chunk. No runtime image analysis or additional bodies per root.
func _add_tree_footprint(parent: Node2D, center_pos: Vector2, radii: Vector2) -> void:
    var outline := PackedVector2Array()
    for i in range(12):
        var angle := TAU * float(i) / 12.0
        outline.append(center_pos + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
    WorldCollision.polygon(parent, "TreeTrunk", outline)

# All custom trees and the player share a single Z layer. Godot's native
# Y-sort orders both tree/tree and tree/player overlap without per-frame Z flips.
func _sync_depth_sort() -> void:
    if is_instance_valid(depth_parent):
        depth_parent.y_sort_enabled = is_visible_in_tree() or original_y_sort
    if not is_visible_in_tree():
        _restore_player_trees()
    _player_fade_clock = 0.0

func _process(delta: float) -> void:
    if not is_visible_in_tree() or not is_instance_valid(player) or not player.is_visible_in_tree() or not player.has_method("visibility_body_bounds"):
        _restore_player_trees()
        return
    _player_fade_clock -= delta
    if _player_fade_clock <= 0.0:
        _player_fade_clock = PLAYER_FADE_INTERVAL
        var body: Rect2 = player.call("visibility_body_bounds")
        _player_covering.clear()
        for tree in occlusion.player_covering_sprites(player, body):
            _player_covering[tree] = true
            if not _player_faded.has(tree):
                _player_faded[tree] = tree.self_modulate.a
    # Animate only the small set of trees that currently fade or recover.
    for tree in _player_faded.keys():
        if not is_instance_valid(tree):
            _player_faded.erase(tree)
            continue
        var original: float = _player_faded[tree]
        if not tree.is_visible_in_tree():
            _restore_player_tree(tree)
            continue
        var covering := _player_covering.has(tree)
        var target := original * PLAYER_TREE_ALPHA if covering else original
        tree.self_modulate.a = move_toward(tree.self_modulate.a, target, delta * PLAYER_FADE_SPEED)
        if not covering and is_equal_approx(tree.self_modulate.a, original):
            _restore_player_tree(tree)

func _restore_player_tree(tree: Sprite2D) -> void:
    if _player_faded.has(tree):
        if is_instance_valid(tree):
            tree.self_modulate.a = _player_faded[tree]
        _player_faded.erase(tree)
    _player_covering.erase(tree)

func _restore_player_trees() -> void:
    for tree in _player_faded.keys():
        if is_instance_valid(tree):
            _restore_player_tree(tree)
    _player_faded.clear()
    _player_covering.clear()
    _player_fade_clock = 0.0

# Preview discrete lighting phases only; not a clock or a per-frame light.
func cycle_lighting() -> String:
    if shadow_library.is_empty():
        return ""
    var next := (StaticShadows.PHASES.find(lighting_phase) + 1) % StaticShadows.PHASES.size()
    lighting_phase = StaticShadows.PHASES[next]
    ambient_light.color = shadow_library[lighting_phase]["ambient"]
    for layer in shadow_layers:
        if is_instance_valid(layer):
            layer.set_phase(lighting_phase)
    return lighting_phase.capitalize()

func _sync_ambient_visibility() -> void:
    if is_instance_valid(ambient_light):
        ambient_light.visible = is_visible_in_tree()

func _sync_tree_visibility(chunk: Node2D, tree: Sprite2D) -> void:
    if is_instance_valid(tree):
        tree.visible = chunk.is_visible_in_tree()
        if not tree.visible:
            _restore_player_tree(tree)

func _attach_floor_visual(chunk: Node2D, sprite: Sprite2D, local_anchor: Vector2) -> void:
    sprite.position = depth_parent.to_local(chunk.to_global(local_anchor))
    sprite.z_index = player.z_index
    depth_parent.add_child(sprite)
    _register_sorted_visual(chunk, sprite)

# One connection pair per chunk, not per sprite. Bound sprite arguments
# do not make repeated connections to the same method safe in Godot.
func _register_sorted_visual(chunk: Node2D, sprite: Sprite2D) -> void:
    if not sorted_visuals_by_chunk.has(chunk):
        sorted_visuals_by_chunk[chunk] = []
        chunk.visibility_changed.connect(_sync_chunk_visuals.bind(chunk))
        chunk.tree_exiting.connect(_release_chunk_visuals.bind(chunk))
    var visuals: Array = sorted_visuals_by_chunk[chunk]
    if sprite not in visuals:
        visuals.append(sprite)
        tree_visuals.append(sprite)
        if sprite.has_meta("silhouette_occluder"):
            occlusion.register_sprite(sprite)
    _sync_tree_visibility(chunk, sprite)

func _sync_chunk_visuals(chunk: Node2D) -> void:
    for sprite in sorted_visuals_by_chunk.get(chunk, []):
        _sync_tree_visibility(chunk, sprite)

func _release_chunk_visuals(chunk: Node2D) -> void:
    var visuals: Array = sorted_visuals_by_chunk.get(chunk, [])
    sorted_visuals_by_chunk.erase(chunk)
    for sprite in visuals:
        _release_tree_visual(sprite)

func _release_tree_visual(tree: Sprite2D) -> void:
    _restore_player_tree(tree)
    occlusion.unregister_sprite(tree)
    if is_instance_valid(tree) and not tree.is_queued_for_deletion():
        tree.queue_free()
    tree_visuals.erase(tree)

func _exit_tree() -> void:
    _restore_player_trees()
    occlusion.clear()
    for tree in tree_visuals:
        if is_instance_valid(tree) and not tree.is_queued_for_deletion():
            tree.queue_free()
    if is_instance_valid(depth_parent) and not depth_parent.is_queued_for_deletion():
        depth_parent.y_sort_enabled = original_y_sort

func _near_landmark(where: Vector2) -> bool:
    for landmark in LANDMARKS:
        if where.distance_to(landmark) < 240.0:
            return true
    return false
