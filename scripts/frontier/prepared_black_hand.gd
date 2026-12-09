extends RefCounted
const ROOT := "res://art/interiors/black_hand_m103/"
const Collision := preload("res://scripts/world_collision.gd")
const ROOMS := ["cellar_gate", "hideout", "oath_vault"]
static func available(room: String) -> bool:
    return room in ROOMS and FileAccess.file_exists(ROOT + "rooms.json") and ResourceLoader.exists(ROOT + room + "_shell.png")
static func connected() -> bool:
    return ResourceLoader.exists(ROOT + "oath_seal.png")

static func dimensional_walls() -> bool:
    return ResourceLoader.exists(ROOT + "wall_west_module.png")

static func deep_architecture() -> bool:
    return FileAccess.file_exists(ROOT + "depth_geometry.json") and ResourceLoader.exists(ROOT + "depth_hall_north.png")

static func oath_position() -> Vector2:
    if deep_architecture():
        return Vector2(-340, -100)
    return Vector2(-340, -118) if dimensional_walls() else (Vector2(-225, -118) if connected() else Vector2(-220, -62))

static func install(parent: Node2D, room: String, player: Node2D) -> void:
    var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "rooms.json"))
    # Prepared architecture uses the shared world collision layer.
    if player is CharacterBody2D:
        player.set_collision_mask_value(1, true)
    var shell := Sprite2D.new()
    shell.texture = load(ROOT + room + "_shell.png")
    shell.centered = false
    shell.position = Vector2(-510, -360)
    shell.z_index = -10
    parent.add_child(shell)
    if room == "hideout" and deep_architecture():
        var geometry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "depth_geometry.json"))
        for rect: Array in geometry["walls"]:
            Collision.box(parent, "DepthWall", Rect2(rect[0], rect[1], rect[2], rect[3]))
    elif room == "hideout" and connected():
        # Main chamber, narrow south passage and attached guardroom.
        for rect in [Rect2(-510,-360,30,650), Rect2(480,-360,30,650), Rect2(-510,-360,1020,130), Rect2(-510,270,430,24), Rect2(80,270,430,24), Rect2(-510,294,430,66), Rect2(80,294,430,66), Rect2(-510,360,330,300), Rect2(180,360,330,300), Rect2(-180,638,360,22)]:
            Collision.box(parent, "HideoutWall", rect)
    if room != "cellar_gate":
        var rune := Sprite2D.new()
        rune.texture = load(ROOT + ("oath_seal.png" if room == "hideout" and connected() else "rune_decal.png"))
        rune.position = oath_position() if room == "hideout" else Vector2(0, 10)
        rune.scale = Vector2.ONE * minf(205.0 / rune.texture.get_width(), 125.0 / rune.texture.get_height())
        rune.z_index = -9
        parent.add_child(rune)
    if room == "cellar_gate" and not data[room].any(func(e): return e["asset"] == "stairs"):
        Collision.box(parent, "WestCellarWall", Rect2(-510, -230, 280, 520))
        Collision.box(parent, "EastCellarWall", Rect2(230, -230, 280, 520))
    var candle_frames: SpriteFrames
    for entry: Dictionary in data[room]:
        var p := Node2D.new()
        p.position = Vector2(entry["x"], entry["y"])
        p.z_index = player.z_index
        p.set_meta("black_hand_depth_prop", true)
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
            if candle_frames == null:
                candle_frames = SpriteFrames.new()
                candle_frames.set_animation_speed(&"default", 6.0)
                for i in range(4):
                    candle_frames.add_frame(&"default", load(ROOT + "candle_%d.png" % i))
            var flame := AnimatedSprite2D.new()
            flame.sprite_frames = candle_frames
            flame.scale = Vector2.ONE * 0.23
            flame.position = Vector2(0, sprite.position.y + 2)
            p.add_child(flame)
            flame.play(&"default")

# Compare the player's physical feet, not the center of the actor image.
static func update_depth(parent: Node2D, player: Node2D) -> void:
    var feet := player.get_node_or_null("Feet") as Node2D
    var foot_y := feet.global_position.y if feet != null else player.global_position.y
    for child in parent.get_children():
        if child is Node2D and child.has_meta("black_hand_depth_prop"):
            child.z_index = player.z_index + (1 if foot_y < child.global_position.y else -1)
