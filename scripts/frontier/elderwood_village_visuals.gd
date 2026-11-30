extends RefCounted
## Village-only visual installation. Reuses the approved local artwork libraries.
const Woodland := preload("res://scripts/frontier/pinewood_woodland.gd")
const Shadows := preload("res://scripts/frontier/pinewood_static_shadows.gd")
const Collision := preload("res://scripts/world_collision.gd")
const Layout := preload("res://scripts/forest_layout.gd")
const ROOT := "res://art/overhaul/environment/settlements/elderwood_village/"
const FEET := Vector2(0, 16)

static func routes() -> Array:
    return Layout.ROADS + Layout.TRAILS + [
        [Vector2(-100, 40), Vector2(-220, -35), Vector2(-350, -140), Vector2(-390, -147)],
        [Vector2(170, 20), Vector2(260, 35), Vector2(300, 35)],
        [Vector2(-20, 480), Vector2(-80, 450), Vector2(-80, 430)]
    ]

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
