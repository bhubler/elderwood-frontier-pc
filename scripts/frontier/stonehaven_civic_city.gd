extends RefCounted
## Runtime port of the approved Civic City v0.4 export, not a new layout.
const ROOT := "res://art/overhaul/environment/settlements/stonehaven_civic/"
const Collision := preload("res://scripts/world_collision.gd")
const BOUNDS := Rect2(-1500, -1275, 3000, 2550)
const OFFSET := Vector2(1500, 1275)
const FEET := Vector2(0, 16)

# The generator exports JSON numbers, which Godot parses as floats. Do not
# compare the JSON arrays directly with integer-literal arrays.
static func _matches_pair(value: Variant, expected: Vector2) -> bool:
    if not value is Array or value.size() != 2:
        return false
    for coordinate in value:
        if not (coordinate is int or coordinate is float):
            return false
    return Vector2(float(value[0]), float(value[1])) == expected

static func _load_failure(reason: String) -> Dictionary:
    push_warning("Civic City v0.4 NOT loaded: " + reason)
    return {"load_error": reason}

static func load_city() -> Dictionary:
    var manifest_path := ROOT + "city.json"
    if not FileAccess.file_exists(manifest_path):
        return _load_failure("Missing " + manifest_path)
    var parser := JSON.new()
    if parser.parse(FileAccess.get_file_as_string(manifest_path)) != OK:
        return _load_failure("Invalid city.json: " + parser.get_error_message())
    var data: Variant = parser.data
    if not data is Dictionary or int(data.get("schema", 0)) != 1:
        return _load_failure("Unsupported manifest schema.")
    if not _matches_pair(data.get("size", []), BOUNDS.size) or not _matches_pair(data.get("offset", []), OFFSET):
        return _load_failure("Manifest dimensions or origin do not match 3000 x 2550.")
    if not ResourceLoader.exists(ROOT + "Ground.png"):
        return _load_failure("Ground.png is missing or has not been imported by Godot.")
    var ground := load(ROOT + "Ground.png") as Texture2D
    if ground == null:
        return _load_failure("Could not load Ground.png as a texture.")
    if ground.get_size() != BOUNDS.size:
        return _load_failure("Ground texture size is %s; expected %s." % [str(ground.get_size()), str(BOUNDS.size)])
    var objects: Variant = data.get("objects", [])
    if not objects is Array or objects.size() != 203:
        return _load_failure("Expected 203 approved city objects.")
    var textures: Dictionary = {}
    for item in objects:
        if not item is Dictionary:
            return _load_failure("Invalid object record.")
        var asset := str(item.get("asset", ""))
        if asset.is_empty() or asset.get_file() != asset:
            return _load_failure("Invalid sprite name: " + asset)
        if not textures.has(asset):
            var path := ROOT + "sprites/" + asset + ".png"
            if not ResourceLoader.exists(path):
                return _load_failure("Missing or unimported sprite: " + path)
            var tex := load(path) as Texture2D
            if tex == null:
                return _load_failure("Could not load sprite: " + path)
            textures[asset] = tex
    for action in ["main_gate", "east_pinewood", "graveyard", "cellar_gate", "quiet_finn", "city_lord", "church_mentor", "adventurers_guild"]:
        if not data.get("points", {}).has(action):
            return _load_failure("Missing interaction position: " + action)
    data["ground_texture"] = ground
    data["textures"] = textures
    data["perimeter"] = _load_perimeter()
    print("Civic City v0.4 LOADED: %d objects, %d sprite textures." % [objects.size(), textures.size()])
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
    for rect in data.get("perimeter", {}).get("solids", []):
        if rect_of(rect).grow(12.0).has_point(at + FEET):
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

# Optional prepared perimeter. The approved city stays intact if this pack is absent.
const PERIMETER_ROOT := ROOT + "perimeter/"

static func _load_perimeter() -> Dictionary:
    var path := PERIMETER_ROOT + "perimeter.json"
    if not FileAccess.file_exists(path):
        push_warning("Stonehaven perimeter artwork is not installed.")
        return {}
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not data is Dictionary or int(data.get("schema", 0)) != 1 or not _matches_pair(data.get("size", []), BOUNDS.size):
        push_warning("Stonehaven perimeter manifest is invalid.")
        return {}
    var objects: Variant = data.get("objects", [])
    var solids: Variant = data.get("solids", [])
    if not objects is Array or objects.size() != 66 or not solids is Array or solids.size() != 15:
        push_warning("Stonehaven perimeter manifest is incomplete.")
        return {}
    var textures: Dictionary = {}
    for item in objects:
        if not item is Dictionary:
            return {}
        var asset := str(item.get("asset", ""))
        if asset not in ["Curtain_EW", "Curtain_NS", "Rampart_Tower", "South_Gate"]:
            return {}
        if float(item.get("width", 0)) <= 0.0 or float(item.get("height", 0)) <= 0.0:
            return {}
        if not textures.has(asset):
            var filename := PERIMETER_ROOT + asset + ".png"
            if not ResourceLoader.exists(filename):
                push_warning("Missing perimeter texture: " + filename)
                return {}
            var texture := load(filename) as Texture2D
            if texture == null:
                return {}
            textures[asset] = texture
    for rect in solids:
        if not rect is Array or rect.size() != 4 or not rect_of(rect).has_area():
            return {}
    data["textures"] = textures
    return data

static func install_perimeter(parent: Node2D, city: Dictionary, actor_z: int) -> bool:
    var data: Dictionary = city.get("perimeter", {})
    if data.is_empty():
        return false
    for item in data["objects"]:
        var tex: Texture2D = data["textures"][item["asset"]]
        var foot := world_point([item["x"], item["y"]])
        var sort_y := float(item.get("sort_y", item["y"]))
        var sort_origin := world_point([item["x"], sort_y]) - FEET
        var factor := Vector2(float(item["width"]), float(item["height"])) / tex.get_size()
        var art := Sprite2D.new()
        art.name = "Rampart_" + str(item["asset"])
        art.texture = tex
        art.scale = factor
        art.position = sort_origin
        art.offset = Vector2(0, -tex.get_height() * 0.5) + (foot - sort_origin) / factor
        art.flip_h = bool(item.get("flip", false))
        art.z_index = actor_z
        art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        parent.add_child(art, true)
    for rect in data["solids"]:
        Collision.box(parent, "RampartSolid", rect_of(rect))
    print("Stonehaven perimeter installed: %d wall sprites, %d solid sections." % [data["objects"].size(), data["solids"].size()])
    return true

# Correct the old fixed-Z gate even when the optional perimeter pack is absent.
static func add_sorted_gate(parent: Node2D, path: String, foot: Vector2, width: float, actor_z: int) -> void:
    if not ResourceLoader.exists(path):
        return
    var tex := load(path) as Texture2D
    if tex == null:
        return
    var sprite := Sprite2D.new()
    sprite.name = "SortedGate"
    sprite.texture = tex
    var factor := width / tex.get_width()
    sprite.scale = Vector2.ONE * factor
    sprite.position = foot - FEET
    sprite.offset = Vector2(0, -tex.get_height() * 0.5) + FEET / factor
    sprite.z_index = actor_z
    parent.add_child(sprite, true)
