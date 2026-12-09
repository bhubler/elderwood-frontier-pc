extends Node2D
## Isolated F6 playtest. Does not touch campaign state.
const ROOT := "res://art/interiors/manor_m102/"
const Collision := preload("res://scripts/world_collision.gd")
var actor: CharacterBody2D
var props: Array[Node2D] = []
var baseline_cabinet: Node2D
var experiment_cabinet: Node2D
var contact_shadow: Sprite2D
var comparison_label: Label
var experiment_enabled := true
func _ready() -> void:
    var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "manor.json"))
    y_sort_enabled = true
    var shell := Sprite2D.new()
    shell.texture = load(ROOT + "shell.png")
    shell.centered = false
    shell.position = Vector2(-510, -360)
    shell.z_index = -5
    add_child(shell)
    Collision.polygon(self, "Boundary", PackedVector2Array([Vector2(-473,-220), Vector2(473,-220), Vector2(473,265), Vector2(-473,265)]), CollisionPolygon2D.BUILD_SEGMENTS)
    for entry: Dictionary in data["objects"]:
        var p := Node2D.new()
        p.position = Vector2(entry["x"],entry["y"])
        add_child(p)
        if str(entry["asset"]) == "hearth_noble":
            _animated_hearth(p, float(entry["width"]))
        else:
            _art(p, str(entry["asset"]), float(entry["width"]))
        var f := Vector2(entry["footprint"][0],entry["footprint"][1])
        if f.x > 0 and f.y > 0:
            Collision.box(p,"Footprint",Rect2(Vector2(-f.x/2,-f.y),f))
        props.append(p)
        if str(entry["asset"]) == "cabinet_east":
            baseline_cabinet = p
    var e: Dictionary = data["wall_experiment"]
    experiment_cabinet = Node2D.new()
    experiment_cabinet.position = Vector2(e["x"], e["y"])
    add_child(experiment_cabinet)
    _art(experiment_cabinet, str(e["asset"]), float(e["width"]))
    var outline := PackedVector2Array()
    for v: Array in e["footprint_polygon"]:
        outline.append(Vector2(v[0], v[1]))
    Collision.polygon(experiment_cabinet, "WallFootprint", outline)
    contact_shadow = Sprite2D.new()
    contact_shadow.texture = load(ROOT + str(e["shadow_asset"]) + ".png")
    contact_shadow.centered = false
    contact_shadow.position = experiment_cabinet.position + Vector2(e["shadow_offset"][0], e["shadow_offset"][1])
    contact_shadow.scale = Vector2(e["shadow_size"][0], e["shadow_size"][1]) / contact_shadow.texture.get_size()
    contact_shadow.z_index = -4
    add_child(contact_shadow)
    props.append(experiment_cabinet)
    var lord := Node2D.new()
    lord.position = Vector2(data["lord"][0], data["lord"][1])
    add_child(lord)
    _art_height(lord, str(data["lord_asset"]), float(data["lord_height"]))
    Collision.circle(lord,"Feet",Vector2.ZERO,10.0)
    props.append(lord)
    actor = CharacterBody2D.new()
    actor.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
    actor.position = Vector2(-80,180)
    actor.z_index = 0
    add_child(actor)
    var feet := CollisionShape2D.new()
    var circle := CircleShape2D.new()
    circle.radius = 10
    feet.shape = circle
    actor.add_child(feet)
    _art_height(actor, "human", float(data["player_height"]))
    var camera := Camera2D.new()
    camera.position = Vector2(0,-35)
    camera.zoom = Vector2.ONE * 1.0
    add_child(camera)
    camera.make_current()
    var overlay := CanvasLayer.new()
    add_child(overlay)
    comparison_label = Label.new()
    comparison_label.position = Vector2(20, 12)
    comparison_label.add_theme_color_override("font_color", Color("#ead3a0"))
    comparison_label.add_theme_constant_override("outline_size", 5)
    overlay.add_child(comparison_label)
    _apply_comparison()
func _art_height(parent: Node2D, key: String, height: float) -> void:
    var tex := load(ROOT + key + ".png") as Texture2D
    _art(parent, key, height * float(tex.get_width()) / float(tex.get_height()))
func _animated_hearth(parent: Node2D, width: float) -> void:
    var frames := SpriteFrames.new()
    frames.set_animation_speed(&"default", 8.0)
    for i in range(8):
        frames.add_frame(&"default", load(ROOT + "hearth_anim_%d.png" % i) as Texture2D)
    var sprite := AnimatedSprite2D.new()
    sprite.sprite_frames = frames
    sprite.centered = false
    var tex := frames.get_frame_texture(&"default", 0)
    sprite.scale = Vector2.ONE * width / float(tex.get_width())
    sprite.position = Vector2(-width/2, -tex.get_height()*sprite.scale.y)
    parent.add_child(sprite)
    sprite.play(&"default")
func _art(parent: Node2D, key: String, width: float) -> void:
    var sprite := Sprite2D.new()
    sprite.texture = load(ROOT + key + ".png")
    sprite.centered = false
    sprite.scale = Vector2.ONE * width / sprite.texture.get_width()
    sprite.position = Vector2(-width/2,-sprite.texture.get_height()*sprite.scale.y)
    parent.add_child(sprite)
func _physics_process(_delta: float) -> void:
    if not is_instance_valid(actor):
        return
    var dir := Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
    actor.velocity = dir.normalized()*235.0
    actor.move_and_slide()

func _set_cabinet_active(cabinet: Node2D, enabled: bool) -> void:
    cabinet.visible = enabled
    for body in cabinet.get_children():
        if body is StaticBody2D:
            for shape in body.get_children():
                if shape is CollisionShape2D or shape is CollisionPolygon2D:
                    shape.set_deferred("disabled", not enabled)

func _apply_comparison() -> void:
    _set_cabinet_active(baseline_cabinet, not experiment_enabled)
    _set_cabinet_active(experiment_cabinet, experiment_enabled)
    contact_shadow.visible = experiment_enabled
    comparison_label.text = ("Wall-aligned cabinet" if experiment_enabled else "Approved baseline cabinet") + " | F7 compare | WASD move"

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
        # Avoid switching collision while standing inside the cabinet area.
        if actor.position.distance_to(experiment_cabinet.position) < 115.0:
            return
        experiment_enabled = not experiment_enabled
        _apply_comparison()
        get_viewport().set_input_as_handled()
