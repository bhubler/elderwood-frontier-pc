extends Sprite2D
## A render-only copy of the current source frame. Never creates collision,
## targeting, a pickup, or a second animated actor.
const INK := preload("res://scripts/frontier/scenery_silhouette.gdshader")
const INTERVAL := 0.10
const RANGE := 320.0
static var _palette_materials: Dictionary = {}
var _field: RefCounted
var _source: Node2D
var _anchor: Node2D
var _viewer: Node2D
var _allowed: Callable
var _clock := 0.0

func configure(field: RefCounted, source: Node2D, anchor: Node2D, viewer: Node2D, color: Color, allowed: Callable) -> void:
    _field = field
    _source = source
    _anchor = anchor
    _viewer = viewer
    _allowed = allowed
    name = "OcclusionSilhouette"
    z_as_relative = false
    z_index = 80
    use_parent_material = false
    if not _palette_materials.has(color):
        var ink := ShaderMaterial.new()
        ink.shader = INK
        ink.set_shader_parameter("silhouette_color", color)
        _palette_materials[color] = ink
    material = _palette_materials[color]
    hide()

func set_field(field: RefCounted) -> void:
    _field = field
    _clock = 0.0
    hide()
    set_process(field != null)

func _process(delta: float) -> void:
    if _field == null:
        hide()
        return
    if not is_instance_valid(_source) or not is_instance_valid(_anchor) or not is_instance_valid(_viewer):
        hide()
        return
    if not _source.is_visible_in_tree() or _anchor.is_queued_for_deletion() or _viewer.global_position.distance_squared_to(_anchor.global_position) > RANGE * RANGE:
        hide()
        _clock = 0.0
        return
    if _allowed.is_valid() and not bool(_allowed.call()):
        hide()
        _clock = 0.0
        return
    _clock -= delta
    if not visible and _clock > 0.0:
        return
    _sync_source()
    if _clock <= 0.0:
        _clock = INTERVAL
        visible = _field.obscures(self, _anchor)

func _sync_source() -> void:
    if _source is Sprite2D:
        var source := _source as Sprite2D
        texture = source.texture
        centered = source.centered
        offset = source.offset
        flip_h = source.flip_h
        flip_v = source.flip_v
        hframes = source.hframes
        vframes = source.vframes
        frame = source.frame
        region_enabled = source.region_enabled
        region_rect = source.region_rect
        region_filter_clip_enabled = source.region_filter_clip_enabled
    elif _source is AnimatedSprite2D:
        var source := _source as AnimatedSprite2D
        texture = source.sprite_frames.get_frame_texture(source.animation, source.frame) if source.sprite_frames != null else null
        centered = source.centered
        offset = source.offset
        flip_h = source.flip_h
        flip_v = source.flip_v
    else:
        texture = null
    texture_filter = _source.texture_filter
