extends RefCounted
## Prepared noble manor, installed only when its original art pack is present.
const ROOT := "res://art/interiors/manor_m102/"
const Collision := preload("res://scripts/world_collision.gd")
const BOUNDS := Rect2(-473, -220, 946, 485)
const LORD := Vector2(305, 72)
const SERVICE := Vector2(305, 51)

static func available() -> bool:
    if not FileAccess.file_exists(ROOT + "manor.json"):
        return false
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "manor.json"))
    if not raw is Dictionary or not raw.has("wall_experiment"):
        return false
    var keys: Array = ["shell", "lord_noble"]
    for entry in raw["objects"]:
        keys.append(str(entry["asset"]))
    for i in range(8):
        keys.append("hearth_anim_%d" % i)
    keys.append(str(raw["wall_experiment"]["asset"]))
    keys.append(str(raw["wall_experiment"]["shadow_asset"]))
    for key in keys:
        if not ResourceLoader.exists(ROOT + str(key) + ".png"):
            return false
    return true

static func art(parent: Node2D, key: String, width: float) -> Sprite2D:
    var sprite := Sprite2D.new()
    sprite.texture = load(ROOT + key + ".png") as Texture2D
    sprite.centered = false
    sprite.scale = Vector2.ONE * width / float(sprite.texture.get_width())
    sprite.position = Vector2(-width / 2.0, -sprite.texture.get_height() * sprite.scale.y)
    parent.add_child(sprite)
    return sprite

static func install(parent: Node2D, actor_z: int) -> void:
    var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "manor.json"))
    var shell := Sprite2D.new()
    shell.texture = load(ROOT + "shell.png") as Texture2D
    shell.centered = false
    shell.position = Vector2(-510, -360)
    shell.z_index = -10
    parent.add_child(shell)
    Collision.polygon(parent, "ManorBoundary", PackedVector2Array([BOUNDS.position, Vector2(BOUNDS.end.x, BOUNDS.position.y), BOUNDS.end, Vector2(BOUNDS.position.x, BOUNDS.end.y)]), CollisionPolygon2D.BUILD_SEGMENTS)
    for entry: Dictionary in data["objects"]:
        var key := str(entry["asset"])
        if key == "cabinet_east":
            continue
        var p := Node2D.new()
        p.position = Vector2(entry["x"], entry["y"])
        p.z_index = actor_z
        parent.add_child(p)
        if key == "hearth_noble":
            var frames := SpriteFrames.new()
            frames.set_animation_speed(&"default", 8.0)
            for i in range(8):
                frames.add_frame(&"default", load(ROOT + "hearth_anim_%d.png" % i) as Texture2D)
            var fire := AnimatedSprite2D.new()
            fire.sprite_frames = frames
            fire.centered = false
            fire.scale = Vector2.ONE * float(entry["width"]) / float(frames.get_frame_texture(&"default", 0).get_width())
            fire.position = Vector2(-float(entry["width"]) / 2.0, -frames.get_frame_texture(&"default", 0).get_height() * fire.scale.y)
            p.add_child(fire)
            fire.play(&"default")
        else:
            art(p, key, float(entry["width"]))
        var f := Vector2(entry["footprint"][0], entry["footprint"][1])
        if f.x > 0 and f.y > 0:
            Collision.box(p, "Footprint", Rect2(Vector2(-f.x / 2.0, -f.y), f))
    var e: Dictionary = data["wall_experiment"]
    var cabinet := Node2D.new()
    cabinet.position = Vector2(e["x"], e["y"])
    cabinet.z_index = actor_z
    parent.add_child(cabinet)
    art(cabinet, str(e["asset"]), float(e["width"]))
    var outline := PackedVector2Array()
    for v: Array in e["footprint_polygon"]:
        outline.append(Vector2(v[0], v[1]))
    Collision.polygon(cabinet, "WallFootprint", outline)
    var shadow := Sprite2D.new()
    shadow.texture = load(ROOT + str(e["shadow_asset"]) + ".png") as Texture2D
    shadow.centered = false
    shadow.position = cabinet.position + Vector2(e["shadow_offset"][0], e["shadow_offset"][1])
    shadow.scale = Vector2(e["shadow_size"][0], e["shadow_size"][1]) / shadow.texture.get_size()
    shadow.z_index = -9
    parent.add_child(shadow)

static func lord_frames() -> SpriteFrames:
    var texture := load(ROOT + "lord_noble.png") as Texture2D
    var frames := SpriteFrames.new()
    frames.add_animation(&"idle")
    frames.set_animation_speed(&"idle", 3.0)
    frames.add_frame(&"idle", texture)
    frames.add_animation(&"interact")
    frames.set_animation_loop(&"interact", false)
    frames.add_frame(&"interact", texture)
    return frames
