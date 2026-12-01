extends Node2D
## Prepared interior architecture: static shell, independently sorted props,
## local ground-plane collision and lightweight sprite loops.
const ROOT := "res://art/interiors/m10/"
const Collision := preload("res://scripts/world_collision.gd")
const InteractionArt := preload("res://scripts/interaction_art.gd")
var actor: CharacterBody2D
var feet: Node2D
var sortable: Array[Node2D] = []
var textures: Dictionary = {}

func _texture(asset: String) -> Texture2D:
    if textures.has(asset):
        return textures[asset] as Texture2D
    var path := ROOT + asset + ".png"
    var tex: Texture2D
    if ResourceLoader.exists(path):
        tex = load(path) as Texture2D
    elif FileAccess.file_exists(path):
        var im := Image.load_from_file(path)
        if im != null and not im.is_empty():
            tex = ImageTexture.create_from_image(im)
    if tex != null:
        textures[asset] = tex
    return tex

func _vector(values: Array) -> Vector2:
    return Vector2(float(values[0]), float(values[1]))

func _rect(values: Array) -> Rect2:
    return Rect2(float(values[0]), float(values[1]), float(values[2]), float(values[3]))

func prepare(room: Node2D, player: CharacterBody2D) -> bool:
    var path := ROOT + "inn.json"
    if not FileAccess.file_exists(path):
        push_warning("M10.1 artwork missing; retaining previous inn until local patch is installed.")
        return false
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not raw is Dictionary or int(raw.get("schema", 0)) != 1:
        push_error("M10.1: invalid interior manifest")
        return false
    var data: Dictionary = raw
    if _texture("inn_shell") == null:
        return false
    for entry: Dictionary in data["objects"]:
        if _texture(str(entry["asset"])) == null:
            push_error("M10.1: missing sprite " + str(entry["asset"]))
            return false
        for child: Dictionary in entry["children"]:
            if _texture(str(child["asset"])) == null:
                push_error("M10.1: missing detail " + str(child["asset"]))
                return false
    for i in range(4):
        if _texture("fire_%d" % i) == null:
            return false
    actor = player
    if is_instance_valid(actor):
        feet = actor.get_node_or_null("Feet") as Node2D
    room.add_child(self)
    y_sort_enabled = true
    var shell := Sprite2D.new()
    shell.name = "PreparedRoomShell"
    shell.texture = _texture("inn_shell")
    shell.centered = false
    shell.position = _rect(data["bounds"]).position
    shell.z_index = -1
    add_child(shell)
    var bounds := _rect(data["walk_bounds"])
    Collision.polygon(self, "RoomBoundary", PackedVector2Array([
        bounds.position, Vector2(bounds.end.x, bounds.position.y),
        bounds.end, Vector2(bounds.position.x, bounds.end.y)
    ]), CollisionPolygon2D.BUILD_SEGMENTS)
    InteractionArt.add_entrance_glow(self, _vector(data["exit"]))
    for entry: Dictionary in data["objects"]:
        var prop := Node2D.new()
        prop.name = str(entry["asset"])
        prop.position = Vector2(float(entry["x"]), float(entry["y"]))
        add_child(prop, true)
        _sprite(prop, str(entry["asset"]), Vector2.ZERO, float(entry["width"]))
        var footprint := _vector(entry["footprint"])
        if footprint.x > 0.0 and footprint.y > 0.0:
            Collision.box(prop, "Footprint", Rect2(Vector2(-footprint.x / 2.0, -footprint.y), footprint))
        for child: Dictionary in entry["children"]:
            var at := Vector2(float(child["x"]), float(child["y"]))
            if str(child["asset"]) == "fire_0":
                _fire(prop, at, float(child["width"]))
            else:
                _sprite(prop, str(child["asset"]), at, float(child["width"]))
        sortable.append(prop)
    _process(0.0)
    return true

func _sprite(parent: Node2D, asset: String, at: Vector2, width: float) -> Sprite2D:
    var sprite := Sprite2D.new()
    sprite.texture = _texture(asset)
    sprite.centered = false
    var factor := width / float(sprite.texture.get_width())
    sprite.scale = Vector2.ONE * factor
    sprite.position = at - Vector2(width / 2.0, sprite.texture.get_height() * factor)
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    parent.add_child(sprite)
    return sprite

func _fire(parent: Node2D, at: Vector2, width: float) -> void:
    var frames := SpriteFrames.new()
    frames.set_animation_speed(&"default", 8.0)
    for i in range(4):
        frames.add_frame(&"default", _texture("fire_%d" % i))
    var fire := AnimatedSprite2D.new()
    fire.sprite_frames = frames
    var first := frames.get_frame_texture(&"default", 0)
    var factor := width / float(first.get_width())
    fire.scale = Vector2.ONE * factor
    fire.position = at - Vector2(0, first.get_height() * factor / 2.0)
    parent.add_child(fire)
    fire.play(&"default")

func _process(_delta: float) -> void:
    if not is_instance_valid(actor):
        return
    var ground_y := actor.global_position.y + 16.0
    if is_instance_valid(feet):
        ground_y = feet.global_position.y
    for prop in sortable:
        var target := actor.z_index + (1 if prop.global_position.y > ground_y else -1)
        if prop.z_index != target:
            prop.z_index = target
