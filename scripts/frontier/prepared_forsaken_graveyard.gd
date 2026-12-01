extends RefCounted
## M9 prepared Forsaken Graveyard: the generator bakes the ground and low
## plants offline, then exports individual sortable art and collision records.
const ROOT := "res://art/overhaul/environment/settlements/forsaken_graveyard/"
const BOUNDS := Rect2(-900, -640, 1500, 1160)
const GROUND_BOUNDS := Rect2(-1500, -1240, 2700, 2360)
const Collision := preload("res://scripts/world_collision.gd")
const FEET := Vector2(0, 16)

static func _texture(path: String) -> Texture2D:
    if ResourceLoader.exists(path):
        var tex := load(path) as Texture2D
        if tex != null:
            return tex
    if FileAccess.file_exists(path):
        var image := Image.load_from_file(path)
        if image != null and not image.is_empty():
            return ImageTexture.create_from_image(image)
    return null

static func _rect(values: Array) -> Rect2:
    return Rect2(float(values[0]), float(values[1]), float(values[2]), float(values[3]))

static func load_data() -> Dictionary:
    var path := ROOT + "cemetery.json"
    if not FileAccess.file_exists(path):
        return {}
    var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not manifest is Dictionary or int(manifest.get("schema", 0)) != 1:
        push_warning("Forsaken Graveyard: invalid prepared manifest.")
        return {}
    if manifest.get("bounds", []).size() != 4 or manifest.get("ground_bounds", []).size() != 4:
        return {}
    if _rect(manifest["bounds"]) != BOUNDS or _rect(manifest["ground_bounds"]) != GROUND_BOUNDS:
        return {}
    var ground := _texture(ROOT + "Ground.png")
    if ground == null or ground.get_size() != GROUND_BOUNDS.size:
        push_warning("Forsaken Graveyard: missing or invalid prepared Ground.png.")
        return {}
    var textures: Dictionary = {}
    var objects: Array = manifest.get("objects", [])
    var solids: Array = manifest.get("solids", [])
    if objects.is_empty() or solids.is_empty():
        return {}
    for entry in objects:
        var key := str(entry.get("asset", ""))
        if key.is_empty() or key.get_file() != key or not manifest["assets"].has(key) or float(entry.get("width", 0)) <= 0.0:
            return {}
        var anchor: Array = manifest["assets"][key].get("anchor", [])
        if anchor.size() != 2:
            return {}
        if not textures.has(key):
            var tex := _texture(ROOT + "sprites/" + key + ".png")
            if tex == null:
                push_warning("Forsaken Graveyard: missing sprite " + key)
                return {}
            textures[key] = tex
    for entry in solids:
        if not entry is Array or entry.size() != 4 or not _rect(entry).has_area():
            return {}
    manifest["textures"] = textures
    manifest["ground_texture"] = ground
    return manifest

static func install(parent: Node2D, data: Dictionary, actor_z: int) -> void:
    var ground := Sprite2D.new()
    ground.name = "PreparedCemeteryGround"
    ground.texture = data["ground_texture"]
    ground.centered = false
    ground.position = GROUND_BOUNDS.position
    ground.z_index = -9
    ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    parent.add_child(ground)
    parent.y_sort_enabled = true
    for entry in data["objects"]:
        var key: String = entry["asset"]
        var tex: Texture2D = data["textures"][key]
        var at := Vector2(float(entry["x"]), float(entry["y"]))
        var scale_factor := float(entry["width"]) / tex.get_width()
        var anchor_data: Array = data["assets"][key]["anchor"]
        var anchor := Vector2(float(anchor_data[0]), float(anchor_data[1]))
        var sprite := Sprite2D.new()
        sprite.name = "Cemetery_" + key
        sprite.texture = tex
        sprite.scale = Vector2.ONE * scale_factor
        sprite.flip_h = bool(entry.get("flip", false))
        if sprite.flip_h:
            anchor.x = tex.get_width() - anchor.x
        sprite.position = at - FEET
        sprite.offset = tex.get_size() * 0.5 - anchor + FEET / scale_factor
        sprite.z_index = actor_z
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        parent.add_child(sprite, true)
    for rect in data["solids"]:
        Collision.box(parent, "CemeteryFootprint", _rect(rect))
    print("Forsaken Graveyard M9 loaded: %d sprites and %d collision footprints." % [data["objects"].size(), data["solids"].size()])

static func safe_position(data: Dictionary, at: Vector2) -> Vector2:
    var candidate := at.clamp(BOUNDS.position + Vector2(20, 28), BOUNDS.end - Vector2(20, 20))
    if _clear(data, candidate):
        return candidate
    for radius in range(20, 181, 20):
        for i in range(16):
            var offset := Vector2.RIGHT.rotated(TAU * i / 16.0) * radius
            var sample := candidate + offset
            if BOUNDS.grow(-28).has_point(sample) and _clear(data, sample):
                return sample
    return Vector2(0, 145)

static func _clear(data: Dictionary, at: Vector2) -> bool:
    for rect in data["solids"]:
        if _rect(rect).grow(12.0).has_point(at + FEET):
            return false
    return true
