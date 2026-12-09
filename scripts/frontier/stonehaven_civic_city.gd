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
    data["perimeter"] = _load_refined_perimeter()
    if not data["perimeter"].has("textures"):
        var failure: String = str(data["perimeter"].get("load_error", "M8.3 not installed"))
        data["perimeter"] = _load_perimeter(textures)
        data["perimeter"]["refinement_error"] = failure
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
        art.set_meta("silhouette_occluder", true)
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

# The layout is fixed to the validated M8.2 generator output. Keep the
# layout in code so a missing optional JSON or PNG import cannot erase walls.
const PERIMETER_ROOT := ROOT + "perimeter/"

static func _wall_texture(path: String) -> Texture2D:
    if ResourceLoader.exists(path):
        var tex := load(path) as Texture2D
        if tex != null:
            return tex
    # Support local PNGs copied in before the editor has imported them.
    if FileAccess.file_exists(path):
        var image := Image.load_from_file(path)
        if image != null and not image.is_empty():
            return ImageTexture.create_from_image(image)
    return null

static func _perimeter_place(objects: Array, asset: String, x: float, y: float, width: float, height: float, flip := false) -> void:
    objects.append({"asset": asset, "x": x, "y": y, "width": width, "height": height, "flip": flip})

static func _perimeter_ew(objects: Array, a: float, b: float, y: float) -> void:
    var count := ceili((b - a) / 350.0)
    var length := (b - a) / count
    for i in range(count):
        _perimeter_place(objects, "Curtain_EW", a + (i + 0.5) * length, y, length + 2.0, 92.0)

static func _perimeter_ns(objects: Array, x: float, a: float, b: float, flip: bool) -> void:
    var count := ceili((b - a) / 122.0)
    var length := (b - a) / count
    for i in range(count):
        _perimeter_place(objects, "Curtain_NS", x, a + (i + 1) * length, 58.0, length + 80.0, flip)
        if i == 0:
            objects[-1]["sort_y"] = a - 1.0 if a == 44.0 else a + 27.0

static func _load_perimeter(city_textures: Dictionary) -> Dictionary:
    var wall := _wall_texture(PERIMETER_ROOT + "Curtain_EW.png")
    if wall == null:
        wall = _wall_texture("res://art/stonehaven/curtain_wall.png")
    var gate := _wall_texture(PERIMETER_ROOT + "South_Gate.png")
    if gate == null:
        gate = _wall_texture("res://art/stonehaven/gatehouse.png")
    var side := _wall_texture(PERIMETER_ROOT + "Curtain_NS.png")
    if side == null:
        side = city_textures.get("Enclosure_wall_NS_76") as Texture2D
    if side == null:
        side = _wall_texture(ROOT + "sprites/Enclosure_wall_NS_76.png")
    var tower := _wall_texture(PERIMETER_ROOT + "Rampart_Tower.png")
    if tower == null and gate != null and gate.get_width() >= 145 and gate.get_height() >= 338:
        var crop := AtlasTexture.new()
        crop.atlas = gate
        crop.region = Rect2(0, 0, 145, 338)
        crop.filter_clip = true
        tower = crop
    var missing: PackedStringArray = []
    if wall == null:
        missing.append("curtain_wall.png")
    if gate == null:
        missing.append("gatehouse.png")
    if side == null:
        missing.append("Enclosure_wall_NS_76.png")
    if tower == null:
        missing.append("Rampart_Tower.png or compatible gatehouse")
    if not missing.is_empty():
        var reason := "Missing wall artwork: " + ", ".join(missing)
        push_warning(reason)
        return {"load_error": reason}
    var objects: Array = []
    var solids: Array = [[0, 0, 3000, 44], [0, 2486, 1435, 2520], [1565, 2486, 3000, 2520]]
    _perimeter_ew(objects, 29.0, 2971.0, 44.0)
    _perimeter_ew(objects, 29.0, 1329.5, 2520.0)
    _perimeter_ew(objects, 1670.5, 2971.0, 2520.0)
    _perimeter_place(objects, "South_Gate", 1500.0, 2520.0, 355.0, 355.0 * 338.0 / 560.0)
    for x in [29.0, 2971.0]:
        var flip: bool = x > 1500.0
        for section in [Vector2(44, 925), Vector2(1135, 2520)]:
            _perimeter_ns(objects, x, section.x, section.y, flip)
            solids.append([x - 29.0, section.x, x + 29.0, section.y])
        for y in [44.0, 925.0, 1163.0, 2520.0]:
            _perimeter_place(objects, "Rampart_Tower", x, y, 92.0, 186.0, flip)
            solids.append([maxf(0.0, x - 37.0), y - 28.0, minf(3000.0, x + 37.0), y])
    return {"objects": objects, "solids": solids, "textures": {
        "Curtain_EW": wall, "Curtain_NS": side, "Rampart_Tower": tower, "South_Gate": gate
    }}

# The refined pack uses independent, alpha-masked wall modules and a
# deterministic offline layout. Old perimeter remains usable if a file is absent.
const REFINED_ROOT := ROOT + "perimeter_v3/"

static func _load_refined_perimeter() -> Dictionary:
    var path := REFINED_ROOT + "perimeter.json"
    if not FileAccess.file_exists(path):
        return {"load_error": "M8.3 perimeter artwork not installed"}
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not data is Dictionary or int(data.get("schema", 0)) != 3 or not _matches_pair(data.get("size", []), BOUNDS.size):
        return {"load_error": "Invalid M8.3 perimeter manifest"}
    var objects: Variant = data.get("objects", [])
    var solids: Variant = data.get("solids", [])
    if not objects is Array or objects.size() != 68 or not solids is Array or solids.size() != 15:
        return {"load_error": "Incomplete M8.3 perimeter layout"}
    var textures: Dictionary = {}
    for item in objects:
        if not item is Dictionary:
            return {"load_error": "Invalid M8.3 placement"}
        var asset := str(item.get("asset", ""))
        if asset not in ["Curtain_EW_Heavy", "Curtain_NS_Heavy", "Corner_Bastion", "South_Gate_Heavy", "Side_Gate_Span"]:
            return {"load_error": "Invalid M8.3 wall asset: " + asset}
        if float(item.get("width", 0)) <= 0.0 or float(item.get("height", 0)) <= 0.0:
            return {"load_error": "Invalid M8.3 wall dimensions"}
        if not textures.has(asset):
            var tex := _wall_texture(REFINED_ROOT + asset + ".png")
            if tex == null:
                return {"load_error": "Missing M8.3 texture: " + asset}
            textures[asset] = tex
    for rect in solids:
        if not rect is Array or rect.size() != 4 or not rect_of(rect).has_area():
            return {"load_error": "Invalid M8.3 collision section"}
    # The exterior is dirt; the optional road texture must never prevent wall loading.
    var dirt := _wall_texture(REFINED_ROOT + "Dirt_Approach.png")
    if dirt != null and dirt.get_size() == Vector2(128, 400):
        data["dirt_approach"] = dirt
    data["textures"] = textures
    return data

static func install_perimeter(parent: Node2D, city: Dictionary, actor_z: int) -> bool:
    var data: Dictionary = city.get("perimeter", {})
    if not data.has("textures"):
        return false
    if data.has("dirt_approach"):
        # Extend the existing woodland dirt outside the city, never its paving.
        var south := Sprite2D.new()
        south.name = "SouthGateDirtApproach"
        south.texture = data["dirt_approach"]
        south.scale = Vector2(2, 2)
        south.position = world_point([1500, 2950])
        south.z_index = -8
        south.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        parent.add_child(south)
        var east := Sprite2D.new()
        east.name = "EastGateDirtApproach"
        east.texture = data["dirt_approach"]
        east.scale = Vector2(2, 2)
        east.rotation = -PI / 2.0
        east.position = world_point([3400, 1030])
        east.z_index = -8
        east.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        parent.add_child(east)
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
