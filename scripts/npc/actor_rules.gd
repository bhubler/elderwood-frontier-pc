extends RefCounted
## Shared physical actor presentation. World geometry remains on layer 1;
## bodies use layer 2 so existing wall-only projectile rays stay unchanged.
const APPEARANCE := preload("res://scripts/npc/wardrobe.gdshader")
const ACTOR_LAYER := 2
const WALK_MASK := 3
static var _ink: ShaderMaterial

static func ink() -> ShaderMaterial:
    if _ink == null:
        _ink = ShaderMaterial.new()
        _ink.shader = APPEARANCE
        _ink.set_shader_parameter("solid_ink", true)
    return _ink

static func footprint(body: CharacterBody2D, radius: float, center := Vector2.ZERO) -> void:
    body.collision_layer = ACTOR_LAYER
    body.collision_mask = WALK_MASK
    body.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
    var shape := CircleShape2D.new()
    shape.radius = radius
    var collider := CollisionShape2D.new()
    collider.name = "GroundFootprint"
    collider.shape = shape
    collider.position = center
    body.add_child(collider)

static func release(body: CharacterBody2D) -> void:
    body.set_deferred("collision_layer", 0)
    body.set_deferred("collision_mask", 0)
