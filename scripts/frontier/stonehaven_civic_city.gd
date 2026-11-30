extends RefCounted
## Runtime port of the approved Civic City v0.4 export, not a new layout.
const ROOT := "res://art/overhaul/environment/settlements/stonehaven_civic/"
const Collision := preload("res://scripts/world_collision.gd")
const BOUNDS := Rect2(-1500, -1275, 3000, 2550)
const OFFSET := Vector2(1500, 1275)
const FEET := Vector2(0, 16)

static func load_city() -> Dictionary:
    if not FileAccess.file_exists(ROOT + "city.json") or not ResourceLoader.exists(ROOT + "Ground.png"):
        return {}
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "city.json"))
    if not data is Dictionary or int(data.get("schema", 0)) != 1:
        return {}
    if data.get("size", []) != [3000, 2550] or data.get("offset", []) != [1500, 1275]:
        return {}
    var ground := load(ROOT + "Ground.png") as Texture2D
    if ground == null or ground.get_size() != BOUNDS.size:
        return {}
    var textures: Dictionary = {}
    for item in data.get("objects", []):
        var asset := str(item.get("asset", ""))
        if asset.is_empty() or asset.get_file() != asset:
            return {}
        if not textures.has(asset):
            var path := ROOT + "sprites/" + asset + ".png"
            if not ResourceLoader.exists(path):
                return {}
            var tex := load(path) as Texture2D
            if tex == null:
                return {}
            textures[asset] = tex
    if textures.is_empty() or data.get("objects", []).size() != 203:
        return {}
    data["ground_texture"] = ground
    data["textures"] = textures
    return data

static func world_point(at: Array) -> Vector2:
    return Vector2(float(at[0]), float(at[1])) - OFFSET

static func point(data: Dictionary, action: String, fallback: Vector2) -> Vector2:
    var positions: Dictionary = data.get("points", {})
    if positions.has(action):
        return world_point(positions[action])
    return fallback

static func npc(data: Dictionary, role: String) -> Vector2:
    return world_point(data["npcs"][role])

static func spawn(data: Dictionary) -> Vector2:
    return world_point(data["spawn"])

static func rect_of(at: Array) -> Rect2:
    var a := Vector2(float(at[0]), float(at[1])) - OFFSET
    var b := Vector2(float(at[2]), float(at[3])) - OFFSET
    return Rect2(a, b - a)

static func safe_resume(data: Dictionary, at: Vector2) -> Vector2:
    if not BOUNDS.grow(-30).has_point(at):
        return spawn(data)
    for item in data["objects"]:
        var rect: Variant = item.get("solid_rect")
        if rect is Array and rect_of(rect).grow(14.0).has_point(at):
            return spawn(data)
    return at

static func install(parent: Node2D, data: Dictionary, actor_z: int) -> void:
    # The city surface replaces only the paved precinct. Use the already
    # installed forest grass for the visible outskirts near the camera edges.
    var grass_path := "res://art/overhaul/environment/terrain/east_pinewood/grass.png"
    if ResourceLoader.exists(grass_path):
        var backing := Sprite2D.new()
        backing.texture = load(grass_path) as Texture2D
        backing.name = "CivicExteriorBacking"
        backing.centered = false
        backing.position = BOUNDS.position - Vector2(800, 800)
        backing.region_enabled = true
        backing.region_rect = Rect2(Vector2.ZERO, BOUNDS.size + Vector2(1600, 1600))
        backing.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
        backing.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        backing.z_index = -10
        parent.add_child(backing)
    var ground := Sprite2D.new()
    ground.name = "CivicCityGround"
    ground.texture = data["ground_texture"]
    ground.centered = false
    ground.position = BOUNDS.position
    ground.z_index = -9
    ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    parent.add_child(ground)
    # Sprite placement matches the approved generator exactly. Only the sort
    # origin moves; its opposite offset keeps the rendered pixels stationary.
    for item in data["objects"]:
        var tex: Texture2D = data["textures"][item["asset"]]
        var foot := Vector2(float(item["x"]), float(item["projected_foot_y"])) - OFFSET
        var factor := float(item["width"]) / tex.get_width()
        var art := Sprite2D.new()
        art.name = "Civic_" + str(item["asset"])
        art.texture = tex
        art.scale = Vector2.ONE * factor
        art.position = foot - FEET
        art.offset = Vector2(0, -tex.get_height() * 0.5) + FEET / factor
        art.z_index = actor_z
        art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        parent.add_child(art, true)
        var rect: Variant = item.get("solid_rect")
        if rect is Array:
            Collision.box(parent, "CivicFootprint", rect_of(rect))
