extends CharacterBody2D

const InteractionArt := preload("res://scripts/interaction_art.gd")
const ART := {
    &"Mara": preload("res://art/characters/original/mara.png"),
    &"Elden": preload("res://art/characters/original/elden.png"),
    &"Pip": preload("res://art/characters/original/pip.png"),
    &"Rowan": preload("res://art/characters/original/rowan.png"),
    &"Darin": preload("res://art/characters/original/dark_elf.png"),
    &"Lysa": preload("res://art/characters/stonehaven/townswoman.png"),
}
const TALK_RADIUS := 94.0
const LYSA_FRAMES := preload("res://art/characters/stonehaven/townswoman.tres")
var idle_frame := 0
var idle_elapsed := 0.0
var idle_textures: Array[Texture2D] = []

var artwork_height: float
var solid_patron := false
var player: CharacterBody2D
var route: PackedVector2Array
var walk_speed := 45.0
var pause_time := 0.0
var talking := false
var quest_available := false:
    set(value):
        quest_available = value
        queue_redraw()

var quest_ready := false:
    set(value):
        quest_ready = value
        queue_redraw()

var artwork: Sprite2D
var next_stop := 0
var animation_phase := 0.0

func _ready() -> void:
    motion_mode = MOTION_MODE_FLOATING
    collision_layer = 1 if solid_patron else 0
    var feet := CollisionShape2D.new()
    var shape := CircleShape2D.new()
    shape.radius = 9.0
    feet.shape = shape
    feet.position.y = 15.0
    add_child(feet)

    var texture: Texture2D = ART.get(name)
    if texture == null:
        return
    if name == &"Lysa":
        # This source is a 4x3 sheet, not a standalone character texture.
        # Crop each authored idle frame to a common opaque bounding rectangle.
        var bounds := Rect2i()
        for i in range(LYSA_FRAMES.get_frame_count(&"idle")):
            var frame := LYSA_FRAMES.get_frame_texture(&"idle", i) as AtlasTexture
            var used := frame.atlas.get_image().get_region(Rect2i(frame.region)).get_used_rect()
            if used.has_area():
                bounds = used if not bounds.has_area() else bounds.merge(used)
        if bounds.has_area():
            for i in range(LYSA_FRAMES.get_frame_count(&"idle")):
                var frame := LYSA_FRAMES.get_frame_texture(&"idle", i) as AtlasTexture
                var cropped := AtlasTexture.new()
                cropped.atlas = frame.atlas
                cropped.region = Rect2(Vector2(Rect2i(frame.region).position + bounds.position), Vector2(bounds.size))
                cropped.filter_clip = true
                idle_textures.append(cropped)
            texture = idle_textures[0]
        else:
            texture = LYSA_FRAMES.get_frame_texture(&"idle", 0)
    var sprite := Sprite2D.new()
    sprite.name = "Artwork"
    sprite.texture = texture
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    var height := artwork_height
    sprite.scale = Vector2.ONE * (height / texture.get_height())
    sprite.position = Vector2(0, 15.0 - height / 2.0)
    add_child(sprite)
    artwork = sprite

func _physics_process(delta: float) -> void:
    velocity = Vector2.ZERO
    var player_near := is_instance_valid(player) and position.distance_to(player.position) < TALK_RADIUS
    if player_near and artwork != null:
        _face_horizontally(player.position.x - position.x)
    if not talking and not player_near and not route.is_empty():
        _walk_route(delta)

    if artwork != null:
        if not idle_textures.is_empty():
            idle_elapsed += delta
            var frame_duration := 1.0 / LYSA_FRAMES.get_animation_speed(&"idle")
            if idle_elapsed >= frame_duration:
                idle_elapsed = fmod(idle_elapsed, frame_duration)
                idle_frame = (idle_frame + 1) % idle_textures.size()
                artwork.texture = idle_textures[idle_frame]
            return
        var walking := velocity.length_squared() > 1.0 and get_real_velocity().length_squared() > 1.0
        var animation_speed := 14.0 if walking else 2.8
        var lift := 2.6 if walking else 0.8
        animation_phase = fmod(animation_phase + delta * animation_speed, TAU)
        artwork.position.y = 15.0 - artwork_height / 2.0 - lift * (0.5 + 0.5 * sin(animation_phase))

func _walk_route(delta: float) -> void:
    if pause_time > 0.0:
        pause_time -= delta
        return

    var to_stop := route[next_stop] - position
    if to_stop.length() < 3.0:
        next_stop = (next_stop + 1) % route.size()
        pause_time = 3.5 if next_stop == 0 else 1.4
        return
    velocity = to_stop.limit_length(walk_speed * delta) / delta
    _face_horizontally(velocity.x)
    move_and_slide()

func _face_horizontally(horizontal: float) -> void:
    if artwork != null and absf(horizontal) > 2.0:
        artwork.flip_h = horizontal < 0.0


func _draw() -> void:
    draw_ellipse_shadow()
    if quest_available or quest_ready:
        var icon := InteractionArt.quest_icon(quest_ready)
        if icon != null:
            var center := Vector2(0, 15.0 - artwork_height - 19.0)
            draw_texture_rect(icon, Rect2(center - Vector2(16, 16), Vector2(32, 32)), false)
    if ART.has(name):
        return
    draw_circle(Vector2(0, -19), 11.0, Color("#c99a71"))
    draw_colored_polygon(PackedVector2Array([Vector2(-11,-9),Vector2(11,-9),Vector2(14,13),Vector2(-14,13)]), Color("#805b46"))
    draw_arc(Vector2(0,-22),12.0,PI,TAU,16,Color("#302b27"),4.0)
func draw_ellipse_shadow() -> void:
    draw_circle(Vector2(0,15),12.0,Color(0,0,0,0.35))
