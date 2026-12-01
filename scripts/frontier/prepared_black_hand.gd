extends RefCounted
const ROOT := "res://art/interiors/black_hand_m103/"
const Collision := preload("res://scripts/world_collision.gd")
const ROOMS := ["cellar_gate", "hideout", "oath_vault"]
static func available(room: String) -> bool:
    return room in ROOMS and FileAccess.file_exists(ROOT + "rooms.json") and ResourceLoader.exists(ROOT + room + "_shell.png")
static func install(parent: Node2D, room: String, player: Node2D) -> void:
    var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "rooms.json"))
    var shell := Sprite2D.new()
    shell.texture = load(ROOT + room + "_shell.png")
    shell.centered = false
    shell.position = Vector2(-510, -360)
    shell.z_index = -10
    parent.add_child(shell)
    if room != "cellar_gate":
        var rune := Sprite2D.new()
        rune.texture = load(ROOT + "rune_decal.png")
        rune.position = Vector2(-220, -62) if room == "hideout" else Vector2(0, 10)
        rune.scale = Vector2.ONE * minf(240.0 / rune.texture.get_width(), 150.0 / rune.texture.get_height())
        rune.z_index = -9
        parent.add_child(rune)
    if room == "cellar_gate" and not data[room].any(func(e): return e["asset"] == "stairs"):
        Collision.box(parent, "WestCellarWall", Rect2(-510, -230, 280, 520))
        Collision.box(parent, "EastCellarWall", Rect2(230, -230, 280, 520))
    for entry: Dictionary in data[room]:
        var p := Node2D.new()
        p.position = Vector2(entry["x"], entry["y"])
        p.z_index = player.z_index
        parent.add_child(p)
        var sprite := Sprite2D.new()
        sprite.texture = load(ROOT + str(entry["asset"]) + ".png")
        sprite.centered = false
        var w := float(entry["width"])
        sprite.scale = Vector2.ONE * w / sprite.texture.get_width()
        sprite.position = Vector2(-w / 2, -sprite.texture.get_height() * sprite.scale.y)
        p.add_child(sprite)
        var f := Vector2(entry["footprint"][0], entry["footprint"][1])
        if f.x > 0 and f.y > 0:
            Collision.box(p, "Footprint", Rect2(Vector2(-f.x/2,-f.y),f))
        if entry["asset"] == "wax_candles":
            var frames := SpriteFrames.new()
            frames.set_animation_speed(&"default", 6.0)
            for i in range(4):
                frames.add_frame(&"default", load(ROOT + "candle_%d.png" % i))
            var flame := AnimatedSprite2D.new()
            flame.sprite_frames = frames
            flame.scale = Vector2.ONE * 0.35
            flame.position = Vector2(0, sprite.position.y + 6)
            p.add_child(flame)
            flame.play(&"default")
