extends RefCounted
## Exterior views of the approved M8.3 city. Reuse its actual ground atlas,
## perimeter placement coordinates and textures; no terrain generation.
const City := preload("res://scripts/frontier/stonehaven_civic_city.gd")
const Collision := preload("res://scripts/world_collision.gd")
const FEET := Vector2(0, 16)
const SOUTH_ORIGIN := Vector2(-1500, -3174)

static func _data() -> Dictionary:
    var data := City._load_refined_perimeter()
    if not data.has("textures"):
        push_warning("Stonehaven exterior: install the approved M8.3 perimeter pack.")
        return {}
    var ground := City._wall_texture(City.ROOT + "Ground.png")
    if ground == null or ground.get_size() != Vector2(3000, 2550):
        push_warning("Stonehaven exterior: missing approved city ground.")
        return {}
    data["ground"] = ground
    return data

static func _ground(parent: Node2D, texture: Texture2D, source: Rect2, origin: Vector2) -> void:
    var sprite := Sprite2D.new()
    sprite.name = "StonehavenPavedVista"
    sprite.texture = texture
    sprite.region_enabled = true
    sprite.region_rect = source
    sprite.region_filter_clip_enabled = true
    sprite.centered = false
    sprite.position = origin + source.position
    sprite.z_index = 3
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    parent.add_child(sprite, true)

static func _wall(parent: Node2D, data: Dictionary, item: Dictionary, origin: Vector2, actor_z: int) -> void:
    var tex: Texture2D = data["textures"][item["asset"]]
    var foot := origin + Vector2(float(item["x"]), float(item["y"]))
    var sort_origin := origin + Vector2(float(item["x"]), float(item.get("sort_y", item["y"]))) - FEET
    var factor := Vector2(float(item["width"]), float(item["height"])) / tex.get_size()
    var sprite := Sprite2D.new()
    sprite.name = "Exterior_" + str(item["asset"])
    sprite.texture = tex
    sprite.scale = factor
    sprite.position = sort_origin
    sprite.offset = Vector2(0, -tex.get_height() * 0.5) + (foot - sort_origin) / factor
    sprite.flip_h = bool(item.get("flip", false))
    sprite.z_index = actor_z
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    parent.add_child(sprite, true)

static func install_south(parent: Node2D, actor_z: int) -> bool:
    var data := _data()
    if data.is_empty():
        return false
    parent.y_sort_enabled = true
    # From the south edge of the actual city, not a newly tiled approximation.
    _ground(parent, data["ground"], Rect2(0, 1854, 3000, 696), SOUTH_ORIGIN)
    _ground(parent, data["approach"], Rect2(0, 0, 300, 180), Vector2(-150, -624))
    for item in data["objects"]:
        if float(item["y"]) >= 2486.0 and str(item["asset"]) in ["Curtain_EW_Heavy", "South_Gate_Heavy", "Corner_Bastion"]:
            _wall(parent, data, item, SOUTH_ORIGIN, actor_z)
    # Keep the same 130-unit opening as the interior wall. The old approach
    # collision is replaced only once the full approved art has loaded.
    for rect in data["solids"]:
        if float(rect[1]) == 2486.0:
            Collision.box(parent, "SouthExteriorRampart", Rect2(SOUTH_ORIGIN + Vector2(rect[0], rect[1]), Vector2(rect[2] - rect[0], rect[3] - rect[1])))
    print("Stonehaven exterior: south avenue and M8.3 fortifications installed.")
    return true

static func install_side(parent: Node2D, entrance: Vector2, east: bool, actor_z: int) -> bool:
    var data := _data()
    if data.is_empty():
        return false
    parent.y_sort_enabled = true
    # The forest/yard interaction stays outside the masonry, on its road.
    var wall_x := entrance.x - 90.0 if east else entrance.x + 90.0
    var edge_x := 3000.0 if east else 0.0
    var origin := Vector2(wall_x - edge_x, entrance.y - 1030.0)
    var source := Rect2(2360 if east else 0, 0, 640, 2550)
    _ground(parent, data["ground"], source, origin)
    # Extend the actual east/west avenue to the interaction point outside the wall.
    var apron := Rect2(2910 if east else 0, 925, 90, 210)
    var apron_origin := Vector2(wall_x - 2910.0 if east else wall_x - 90.0, origin.y)
    _ground(parent, data["ground"], apron, apron_origin)
    for item in data["objects"]:
        var x := float(item["x"])
        if absf(x - (2971.0 if east else 29.0)) > 1.0:
            continue
        if str(item["asset"]) in ["Curtain_NS_Heavy", "Side_Gate_Span", "Corner_Bastion"]:
            _wall(parent, data, item, origin, actor_z)
    for rect in data["solids"]:
        if (east and float(rect[0]) < 2934.0) or (not east and float(rect[2]) > 66.0):
            continue
        var top := float(rect[1])
        var bottom := float(rect[3])
        if bottom > top:
            Collision.box(parent, "SideExteriorRampart", Rect2(origin + Vector2(float(rect[0]), top), Vector2(float(rect[2]) - float(rect[0]), bottom - top)))
    print("Stonehaven exterior: matching %s gate installed." % ("east" if east else "west"))
    return true
