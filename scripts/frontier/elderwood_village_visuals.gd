extends RefCounted
## Village-only visual installation. Reuses the approved local artwork libraries.
const Woodland := preload("res://scripts/frontier/pinewood_woodland.gd")
const Shadows := preload("res://scripts/frontier/pinewood_static_shadows.gd")
const Collision := preload("res://scripts/world_collision.gd")
const Layout := preload("res://scripts/forest_layout.gd")
const ROOT := "res://art/overhaul/environment/settlements/elderwood_village/"
const FEET := Vector2(0, 16)

static func routes() -> Array:
    # Keep the through roads intact; the cottages now have front approaches.
    var roads: Array = Layout.ROADS.duplicate(true)
    roads[2] = [Vector2(-95, 35), Vector2(-290, 130), Vector2(-275, 310), Vector2(-455, 310), Vector2(-505, 269)]
    roads[4] = [Vector2(80, 65), Vector2(230, 200), Vector2(230, 365), Vector2(340, 365), Vector2(385, 324)]
    return roads + Layout.TRAILS + [
        [Vector2(-100, 40), Vector2(-220, -35), Vector2(-350, -140), Vector2(-390, -147)],
        [Vector2(170, 20), Vector2(260, 35), Vector2(300, 35)],
        [Vector2(-24, 528), Vector2(-180, 528), Vector2(-250, 480)]
    ]

## Ground anchored building art. Scale is measured from the visible artwork,
## not transparent margins. The sort point uses the same feet offset as trees.
static func refine_building(world: Node2D, sprite: Sprite2D, front: Vector2, multiplier: float, min_width: float, max_width: float) -> void:
    var image := sprite.texture.get_image()
    var visible_rect := Rect2(Vector2.ZERO, sprite.texture.get_size())
    if image != null and not image.is_empty() and not image.is_compressed():
        var used := image.get_used_rect()
        if used.has_area():
            visible_rect = Rect2(used)
    var original_width := visible_rect.size.x * sprite.scale.x
    var target_width := clampf(original_width * multiplier, min_width, max_width)
    var factor := target_width / visible_rect.size.x
    var art_front := Vector2(visible_rect.get_center().x, visible_rect.end.y) - sprite.texture.get_size() * 0.5
    # Flip about the texture center, compensating for uneven transparent margins.
    if sprite.flip_h:
        art_front.x = -art_front.x
    sprite.scale = Vector2.ONE * factor
    sprite.position = front - FEET
    sprite.offset = -art_front + FEET / factor
    sprite.z_index = (world.get_node("Player") as Node2D).z_index
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    world.y_sort_enabled = true
    # Solid wall footprint only. Roof, chimney and step overhangs do not block.
    var height := visible_rect.size.y * factor
    var half_width := target_width * 0.40
    var depth := clampf(height * 0.32, 38.0, 86.0)
    var bottom := front - Vector2(0, 8)
    var footprint := PackedVector2Array([
        bottom + Vector2(-half_width, -12),
        bottom + Vector2(-half_width, -depth * 0.68),
        bottom + Vector2(-half_width * 0.56, -depth),
        bottom + Vector2(half_width * 0.55, -depth),
        bottom + Vector2(half_width, -depth * 0.68),
        bottom + Vector2(half_width, -12),
        bottom + Vector2(half_width * 0.68, 0),
        bottom + Vector2(-half_width * 0.68, 0)
    ])
    if sprite.flip_h:
        for i in range(footprint.size()):
            footprint[i] = Vector2(front.x * 2.0 - footprint[i].x, footprint[i].y)
        footprint.reverse()
    sprite.set_meta("solid_footprint", footprint)

static func refine_inn(world: Node2D, sprite: Sprite2D) -> void:
    # The inn already has a generous scale and hand-authored collision.
    # Preserve the door and courtyard, expanding the artwork about the door.
    var door := Vector2(-390, -190)
    var old_center := sprite.position
    var factor := 1.05
    var art_center := door + (old_center - door) * factor
    sprite.scale *= factor
    var front := Vector2(-390, -147)
    sprite.position = front - FEET
    sprite.offset = (art_center - sprite.position) / sprite.scale
    sprite.z_index = (world.get_node("Player") as Node2D).z_index
    world.y_sort_enabled = true

static func add_grounded_art(world: Node2D, node_name: String, texture: Texture2D, top_left: Vector2, anchor: Vector2) -> bool:
    if texture == null:
        return false
    var sprite := Sprite2D.new()
    sprite.name = node_name
    sprite.texture = texture
    sprite.position = anchor - FEET
    sprite.offset = top_left + texture.get_size() * 0.5 - sprite.position
    sprite.z_index = (world.get_node("Player") as Node2D).z_index
    world.y_sort_enabled = true
    world.add_child(sprite)
    return true

static func install_furniture(world: Node2D) -> bool:
    if not FileAccess.file_exists(ROOT + "props.json"):
        return false
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "props.json"))
    if not data is Dictionary or int(data.get("schema", 0)) != 1:
        return false
    var entries: Array = []
    var lamps := 0
    for item in data.get("props", []):
        var filename := str(item.get("file", ""))
        var at: Array = item.get("position", [])
        var width := float(item.get("width", 0))
        var kind := str(item.get("kind", ""))
        if filename.is_empty() or filename.get_file() != filename or at.size() != 2 or width <= 0.0 or width > 100.0:
            return false
        if not ResourceLoader.exists(ROOT + filename):
            return false
        if kind == "lamp" and ResourceLoader.exists(ROOT + "Village_Bronze_Lantern.png"):
            filename = "Village_Bronze_Lantern.png"
            width = 44.0
        var texture := load(ROOT + filename) as Texture2D
        if texture == null:
            return false
        if kind == "lamp":
            lamps += 1
        entries.append({"texture": texture, "position": Vector2(float(at[0]), float(at[1])), "width": width, "kind": kind})
    if lamps != 3:
        return false
    var player := world.get_node("Player") as Node2D
    world.y_sort_enabled = true
    for item in entries:
        var texture: Texture2D = item["texture"]
        var at: Vector2 = item["position"]
        var width: float = item["width"]
        var factor := width / texture.get_width()
        var sprite := Sprite2D.new()
        sprite.name = "Village_" + str(item["kind"])
        sprite.texture = texture
        sprite.scale = Vector2.ONE * factor
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        sprite.position = at - FEET
        sprite.offset = Vector2(0, -texture.get_height() * 0.5) + FEET / factor
        if item["kind"] == "lamp" and texture.resource_path.ends_with("Village_Bronze_Lantern.png"):
            sprite.offset.x -= texture.get_width() * 0.17
        sprite.z_index = player.z_index
        world.add_child(sprite, true)
        # Retain original lamp collision; furniture has a small grounded core.
        if item["kind"] != "lamp":
            var core := Vector2(width * 0.70, 18.0)
            Collision.box(world, "VillageFurniture", Rect2(at - Vector2(core.x * 0.5, core.y), core))
    return true

static func install_trees(world: Node2D, trunks: Array[Vector2]) -> bool:
    # Use the same validated manifest and measured trunk footprints as Pinewood.
    var library := Woodland.new()
    library._load_overhaul_trees()
    if library.overhaul_trees.is_empty():
        library.free()
        return false
    var player := world.get_node("Player") as Node2D
    world.y_sort_enabled = true
    var choices: Array[int] = []
    for i in range(library.overhaul_trees.size()):
        var entry: Dictionary = library.overhaul_trees[i]
        var footprint: Vector4 = Woodland.TREE_FOOTPRINTS.get(entry["file"], Vector4(0, -10, 12, 10))
        if float(entry["height"]) <= 265.0 and footprint.z <= 24.0 and absf(footprint.x) <= 12.0:
            choices.append(i)
    if choices.is_empty():
        library.free()
        return false
    var rng := RandomNumberGenerator.new()
    rng.seed = 17361
    var shadow_data := Shadows.load_library(library.overhaul_trees)
    var shadow_layer: Shadows
    if not shadow_data.is_empty():
        shadow_layer = Shadows.new()
        shadow_layer.configure(shadow_data, "evening")
        world.add_child(shadow_layer)
    var approved_routes := routes()
    for at in trunks:
        if Layout.near_route(at, approved_routes, 79.0):
            continue
        var entry: Dictionary = library.overhaul_trees[choices[rng.randi_range(0, choices.size() - 1)]]
        var texture: Texture2D = entry["texture"]
        var factor: float = float(entry["height"]) / texture.get_height()
        var footprint: Vector4 = Woodland.TREE_FOOTPRINTS.get(entry["file"], Vector4(0, -10, 12, 10))
        var center := Vector2(footprint.x, footprint.y)
        var shift := center - FEET
        var tree := Sprite2D.new()
        tree.name = "VillageTree"
        tree.texture = texture
        tree.scale = Vector2.ONE * factor
        tree.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        tree.position = at + shift
        tree.offset = Vector2(0, -texture.get_height() * 0.5) - shift / factor
        tree.z_index = player.z_index
        world.add_child(tree, true)
        library._add_tree_footprint(world, at + center, Vector2(footprint.z, footprint.w))
        if shadow_layer != null:
            shadow_layer.add_tree(str(entry["file"]), at + Vector2(0, center.y))
    library.free()
    return true
