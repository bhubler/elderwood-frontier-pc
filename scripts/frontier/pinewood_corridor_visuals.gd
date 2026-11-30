extends "res://scripts/frontier/pinewood_woodland.gd"
## Original Pinewood: reuse approved tree, collision, shadow, and floor rendering
## against its existing authored trunks rather than the East Pinewood layout.
const CORRIDOR_ROUTES := [ForestLayout.PINEWOOD_ROAD, ForestLayout.PINEWOOD_CLEARING]
const WOLF_STARTS := [Vector2(-357, 127), Vector2(170, -250), Vector2(-325, 330), Vector2(300, -470)]
const PORTALS := [Vector2(0, 835), Vector2(0, -640), Vector2(0, -826), Vector2(184, -794), Vector2(-226, 269)]
var authored_trees: Array[Vector2] = []
var outer_trees: Array[Vector2] = []
var installed := false
var painted_ground_ready := false
var previous_ambient := Color.WHITE
var owns_ambient := false
var pending_sorted: Array[Sprite2D] = []

func _ready() -> void:
    _load_overhaul_trees()
    if overhaul_trees.is_empty():
        return
    depth_parent = player.get_parent() as Node2D
    if not is_instance_valid(depth_parent):
        return
    original_y_sort = depth_parent.y_sort_enabled
    visibility_changed.connect(_sync_depth_sort)
    _sync_depth_sort()
    if painted_ground_ready:
        floor_library = FloorDressing.load_library()
        if not floor_library.is_empty():
            floor_library["origin"] = Vector2(-1530, -679)
    shadow_library = StaticShadows.load_library(overhaul_trees)
    if not shadow_library.is_empty():
        # This map shares the village canvas. Reuse its tint instead of adding
        # a second CanvasModulate to the same world.
        ambient_light = depth_parent.get_node_or_null("VillageLighting/DuskTint") as CanvasModulate
        if ambient_light == null:
            ambient_light = CanvasModulate.new()
            owns_ambient = true
            add_child(ambient_light)
        previous_ambient = ambient_light.color
        visibility_changed.connect(_sync_corridor_ambient)
        _sync_corridor_ambient()
    var rng := RandomNumberGenerator.new()
    rng.seed = 77139
    for at in authored_trees:
        if _reserved_trunk(at):
            continue
        var index := _select_tree(at, rng, false)
        var chunk := _chunk_at(at)
        _place_overhaul_tree(chunk, at - chunk.position, index, CORRIDOR_ROUTES, at)
    for at in outer_trees:
        var index := _select_tree(at, rng, true)
        var chunk := _chunk_at(at)
        _place_overhaul_tree(chunk, at - chunk.position, index, CORRIDOR_ROUTES, at, false)
    if not floor_library.is_empty():
        for key in chunks:
            var chunk: Node2D = chunks[key]
            var dressing := FloorDressing.new()
            dressing.region_bounds = Rect2(-860, -585, 1720, 1430)
            dressing.region_routes = CORRIDOR_ROUTES
            dressing.protected_points = PORTALS + WOLF_STARTS
            dressing.protected_rects = []
            dressing.landmark_clearance = 105.0
            # The beginner combat corridor keeps its original navigable space.
            dressing.allow_solids = false
            chunk.add_child(dressing)
            dressing.populate(chunk, key, chunk.get_meta("floor_tree_bases", []), floor_library, _attach_floor_visual)
    installed = true
    visibility_changed.connect(_sync_corridor_sorted)
    # The corridor is constructed while its world parent is adding children.
    # Finish sibling attachment outside that traversal, then refresh visibility.
    _mount_sorted_visuals.call_deferred()

func _reserved_trunk(at: Vector2) -> bool:
    for point in WOLF_STARTS:
        if at.distance_to(point) < 35.0:
            return true
    for point in PORTALS:
        if at.distance_to(point) < 55.0:
            return true
    return false

func _select_tree(at: Vector2, rng: RandomNumberGenerator, boundary: bool) -> int:
    var limit := 159.0
    var spacing := INF
    var close_to_play := ForestLayout.near_route(at, CORRIDOR_ROUTES, 135.0)
    for point in WOLF_STARTS + PORTALS:
        if at.distance_to(point) < 115.0:
            close_to_play = true
    if boundary:
        limit = 345.0 if absf(at.x) > 420.0 else 159.0
    else:
        for other in authored_trees:
            if other != at:
                spacing = minf(spacing, at.distance_to(other))
        if not close_to_play and spacing >= 68.0:
            limit = 265.0
    var choices: Array[int] = []
    var mature: Array[int] = []
    var juvenile: Array[int] = []
    for i in range(overhaul_trees.size()):
        var entry: Dictionary = overhaul_trees[i]
        var footprint: Vector4 = TREE_FOOTPRINTS.get(entry["file"], Vector4(0, -10, 12, 10))
        var height: float = entry["height"]
        if height > limit:
            continue
        if not boundary:
            # Keep a walkable gap between neighboring trunk cores, including
            # the player's 10-unit feet collider and irregular root offsets.
            if footprint.z > 26.0 or (height > 159.0 and (absf(footprint.x) > 12.0 or spacing < 2.0 * footprint.z + 20.0)):
                continue
        choices.append(i)
        if height >= 250.0:
            mature.append(i)
        elif height >= 150.0:
            juvenile.append(i)
    if not mature.is_empty() and rng.randf() < 0.75:
        return mature[rng.randi_range(0, mature.size() - 1)]
    if not juvenile.is_empty() and rng.randf() < 0.85:
        return juvenile[rng.randi_range(0, juvenile.size() - 1)]
    if choices.is_empty():
        return 0
    return choices[rng.randi_range(0, choices.size() - 1)]

func _chunk_at(at: Vector2) -> Node2D:
    var key := Vector2i((at / CHUNK_SIZE).floor())
    if chunks.has(key):
        return chunks[key]
    var chunk := Node2D.new()
    chunk.position = Vector2(key) * CHUNK_SIZE
    chunk.set_meta("floor_tree_bases", [])
    add_child(chunk)
    chunks[key] = chunk
    if not shadow_library.is_empty():
        var layer := StaticShadows.new()
        layer.configure(shadow_library, lighting_phase)
        chunk.add_child(layer)
        shadow_layers.append(layer)
    return chunk

# Stage the sprites under their owning chunk first. Their final transform
# is preserved when moving to the player's Y-sort parent after _ready.
func _attach_floor_visual(chunk: Node2D, sprite: Sprite2D, local_anchor: Vector2) -> void:
    sprite.position = local_anchor
    sprite.z_index = player.z_index
    sprite.hide()
    chunk.add_child(sprite)
    pending_sorted.append(sprite)

func _mount_sorted_visuals() -> void:
    if not is_instance_valid(depth_parent) or is_queued_for_deletion():
        return
    for sprite in pending_sorted:
        if not is_instance_valid(sprite):
            continue
        var chunk := sprite.get_parent() as Node2D
        if not is_instance_valid(chunk):
            continue
        sprite.reparent(depth_parent, true)
        tree_visuals.append(sprite)
        chunk.visibility_changed.connect(_sync_tree_visibility.bind(chunk, sprite))
        chunk.tree_exiting.connect(_release_tree_visual.bind(sprite))
        _sync_tree_visibility(chunk, sprite)
    pending_sorted.clear()
    _sync_corridor_sorted()
    print("Original Pinewood: mounted %d sorted woodland visuals." % tree_visuals.size())

func _sync_corridor_sorted() -> void:
    var shown := is_visible_in_tree()
    for sprite in tree_visuals:
        if is_instance_valid(sprite):
            sprite.visible = shown

func _sync_corridor_ambient() -> void:
    if not is_instance_valid(ambient_light):
        return
    if owns_ambient:
        ambient_light.visible = is_visible_in_tree()
    if is_visible_in_tree():
        ambient_light.color = shadow_library[lighting_phase]["ambient"]
    elif not owns_ambient:
        ambient_light.color = previous_ambient

func _exit_tree() -> void:
    if not owns_ambient and is_instance_valid(ambient_light):
        ambient_light.color = previous_ambient
    super._exit_tree()
