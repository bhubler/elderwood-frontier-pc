extends Node2D
## Campaign-only Black Hand environment. No lab player, input handlers, or save writes.
## Native art coordinates are translated to campaign space; the player's actual Feet
## node is 16px below its root. All textures load only when this region is mounted.
const ROOT := "res://art/interiors/black_hand_m118/"
const ORIGIN := Vector2(2100, 1730)
const FEET_OFFSET := Vector2(0, 16)
const BOUNDS := Rect2(-2000, -1400, 4200, 2200)
const CELL := 6
const SPAWN := Vector2(2100, 2425.05)
const EXIT := Vector2(2100, 2445)
const VAULT := Vector2(2100, 1450)
const VAULT_RETURN := Vector2(2100, 1520)
const OATH := Vector2(1766.3, 1578.3)
const LOCKED_DOOR := Vector2(2147, 470)

var actor: Node2D
var actors: Array = []
var polygons: Array[PackedVector2Array] = []
var walkable: Array[PackedVector2Array] = []
var depth_props: Array[Node2D] = []
var fades: Array[Dictionary] = []
var masks: Dictionary = {}
var frame_cache: Dictionary = {}
var atmosphere_lights: Array[Sprite2D] = []
var glows: Array[Sprite2D] = []
var runes: Array[Sprite2D] = []
var rune_center := Vector2.ZERO
var water_material: ShaderMaterial
var moss: Sprite2D
var cauldron: Sprite2D
var elapsed := 0.0
var last_foot := Vector2.INF

static func available() -> bool:
    return FileAccess.file_exists(ROOT + "layout.json") and FileAccess.file_exists(ROOT + "occlusion.json") and ResourceLoader.exists(ROOT + "room.png")

static func at(p: Vector2) -> Vector2:
    return p - ORIGIN - FEET_OFFSET

static func point(a: Array) -> Vector2:
    return Vector2(float(a[0]), float(a[1]))

static func _polygon_points(coordinates: Array) -> PackedVector2Array:
    var poly := PackedVector2Array()
    for p: Array in coordinates:
        poly.append(point(p))
    return poly

func configure(player: Node2D) -> void:
    actor = player
    name = "SanctuaryM118"
    position = -ORIGIN
    texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _data(path: String) -> Variant:
    return JSON.parse_string(FileAccess.get_file_as_string(ROOT + path))

func _sprite(path: String, where: Vector2, layer: int, host: Node2D) -> Sprite2D:
    var s := Sprite2D.new()
    s.texture = load(ROOT + path) as Texture2D
    s.centered = false
    s.position = where
    s.z_index = layer
    host.add_child(s)
    return s

func _frames(prefix: String, count: int, fps: float) -> SpriteFrames:
    if frame_cache.has(prefix):
        return frame_cache[prefix] as SpriteFrames
    var frames := SpriteFrames.new()
    frames.set_animation_speed(&"default", fps)
    for i in range(count):
        frames.add_frame(&"default", load(ROOT + prefix + ("%02d.png" % i)) as Texture2D)
    frame_cache[prefix] = frames
    return frames

func _flow(host: Node2D, where: Vector2, prefix: String, count: int, fps: float) -> void:
    var flow := AnimatedSprite2D.new()
    flow.centered = false
    flow.position = where
    flow.sprite_frames = _frames(prefix, count, fps)
    host.add_child(flow)
    flow.play(&"default")

func _fade(s: Sprite2D, key: String) -> void:
    var m: Dictionary = masks[key]
    fades.append({"sprite": s, "width": int(m.width), "height": int(m.height), "bits": Marshalls.base64_to_raw(str(m.data)), "target": 1.0})

func _ready() -> void:
    if not is_instance_valid(actor):
        push_error("SanctuaryM118 requires the campaign player.")
        return
    if actor is CharacterBody2D:
        actor.set_collision_mask_value(1, true)
    _sprite("room.png", Vector2.ZERO, -10, self)
    var exterior := Node2D.new()
    exterior.name = "ExteriorScenery"
    exterior.z_index = -10
    add_child(exterior)
    var storage: Dictionary = _data("storage_ground/manifest.json")
    for group in ["chunks", "props"]:
        for entry: Dictionary in storage[group]:
            var s := _sprite("storage_ground/" + str(entry.asset), point(entry.position), int(entry.get("layer", 0)), exterior)
            if entry.has("display_size"):
                s.scale = point(entry.display_size) / s.texture.get_size()
    water_material = ShaderMaterial.new()
    water_material.shader = load(ROOT + "waterworks/ripples.gdshader") as Shader
    for bank: Dictionary in _data("waterworks/manifest.json"):
        var surface := _sprite("waterworks/" + str(bank.surface), point(bank.position), -9, self)
        surface.material = water_material
        _sprite("waterworks/" + str(bank.rim), point(bank.position), -9, self)
    moss = _sprite("moss_light_spill.png", Vector2.ZERO, -9, self)
    var fog_shader := load(ROOT + "ground_fog.gdshader") as Shader
    var noise := load(ROOT + "mist_noise.png") as Texture2D
    for entry: Dictionary in _data("atmosphere_regions.json"):
        var layer := _sprite(str(entry.asset), point(entry.position), -8 if entry.kind == "fog" else (-7 if entry.kind == "light" else -6), self)
        if entry.kind == "fog":
            var mat := ShaderMaterial.new()
            mat.shader = fog_shader
            mat.set_shader_parameter("mist_noise", noise)
            mat.set_shader_parameter("world_origin", layer.position)
            mat.set_shader_parameter("region_size", layer.texture.get_size())
            layer.material = mat
        elif entry.kind == "light":
            atmosphere_lights.append(layer)
    var layout: Dictionary = _data("layout.json")
    masks = _data("occlusion.json")
    actors = layout.actors
    for coordinates: Array in layout.walkable:
        walkable.append(_polygon_points(coordinates))
    for coordinates: Array in layout.polygons:
        var poly := _polygon_points(coordinates)
        polygons.append(poly)
        var body := StaticBody2D.new()
        body.collision_layer = 1
        body.collision_mask = 0
        var shape := CollisionPolygon2D.new()
        shape.polygon = poly
        body.add_child(shape)
        add_child(body)
    for entry: Dictionary in layout.objects:
        var anchor := point(entry.anchor)
        var prop := Node2D.new()
        prop.position = anchor
        prop.z_index = -5 if entry.ground else actor.z_index
        add_child(prop)
        if not entry.ground:
            depth_props.append(prop)
        var asset := str(entry.asset)
        var s := _sprite(asset, point(entry.position) - anchor, 0, prop)
        if entry.get("fade", false):
            _fade(s, asset)
        if asset.contains("alchemy_cauldron_arch"):
            cauldron = _sprite("cauldron_glow.png", s.position, 0, prop)
            _flow(prop, s.position, "cauldron_bubble_", 12, 8.0)
        if ResourceLoader.exists(ROOT + "glow_" + asset):
            glows.append(_sprite("glow_" + asset, s.position, 0, prop))
        if asset.contains("arcane_station_master"):
            rune_center = s.position + s.texture.get_size() * Vector2(0.50, 0.32)
            for i in range(6):
                var rune := _sprite("research_orbit_rune.png", rune_center, 0, prop)
                rune.centered = true
                rune.scale = Vector2.ONE * 0.55
                runes.append(rune)
    for entry: Dictionary in _data("fade_walls.json"):
        var asset := str(entry.asset)
        var wall := _sprite(asset, point(entry.position), actor.z_index + 3, self)
        _fade(wall, asset)
        if asset == "skull_threshold.png":
            glows.append(_sprite("glow_skull_threshold.png", Vector2.ZERO, 0, wall))
        if entry.has("water_side"):
            _flow(wall, Vector2.ZERO, "scenic_water_%s_" % str(entry.water_side), 16, 12.0)
    masks.clear()
    _update_occlusion()

# Saved positions from the new layout are accepted only on the original walkable
# polygons and clear of solid geometry. Older layouts return to the entrance.
func safe_position(where: Vector2) -> Vector2:
    var foot := where + ORIGIN + FEET_OFFSET
    var inside := false
    for poly in walkable:
        if Geometry2D.is_point_in_polygon(foot, poly):
            inside = true
            break
    if not inside:
        return at(SPAWN)
    for poly in polygons:
        if Geometry2D.is_point_in_polygon(foot, poly):
            return at(SPAWN)
        for i in range(poly.size()):
            var closest := Geometry2D.get_closest_point_to_segment(foot, poly[i], poly[(i + 1) % poly.size()])
            if foot.distance_squared_to(closest) < 100.0:
                return at(SPAWN)
    return where

# Use small precomputed alpha grids rather than texture readbacks/per-pixel loops.
# The campaign can change race, equipment and animation, so use the actor's actual
# feet and a stable body envelope. The alpha test ignores transparent wall pixels.
func _update_occlusion() -> void:
    if not is_instance_valid(actor):
        return
    var feet := actor.get_node_or_null("Feet") as Node2D
    var foot := to_local(feet.global_position if feet != null else actor.global_position)
    if foot.distance_squared_to(last_foot) < 1.0:
        return
    last_foot = foot
    var envelope := Rect2(foot - Vector2(26, 102), Vector2(52, 102))
    for prop in depth_props:
        prop.z_index = actor.z_index + (1 if foot.y < prop.position.y else -1)
    for entry in fades:
        var s: Sprite2D = entry.sprite
        var origin := to_local(s.global_position)
        var overlap := envelope.intersection(Rect2(origin, s.texture.get_size()))
        var hit := false
        if overlap.has_area():
            var lo := Vector2i(((overlap.position - origin) / float(CELL)).floor())
            var hi := Vector2i(((overlap.end - origin) / float(CELL)).ceil())
            var w := int(entry.width)
            var h := int(entry.height)
            var bits: PackedByteArray = entry.bits
            for y in range(maxi(0, lo.y), mini(h, hi.y)):
                for x in range(maxi(0, lo.x), mini(w, hi.x)):
                    if bits[y * w + x] != 0:
                        hit = true
                        break
                if hit:
                    break
        entry.target = 0.24 if hit else 1.0

func _process(delta: float) -> void:
    if not is_instance_valid(actor):
        return
    elapsed += delta
    water_material.set_shader_parameter("phase", elapsed)
    moss.modulate.a = 0.85 + 0.15 * sin(elapsed * 0.85)
    if is_instance_valid(cauldron):
        cauldron.modulate.a = 0.68 + 0.32 * sin(elapsed * 2.1)
    for i in range(atmosphere_lights.size()):
        atmosphere_lights[i].modulate.a = 0.92 + 0.08 * sin(elapsed * 0.6 + i * 1.7)
    for i in range(glows.size()):
        glows[i].modulate.a = 0.65 + 0.25 * sin(elapsed * 1.5 + i * 0.8)
    for j in range(runes.size()):
        var phase := elapsed * 0.55 + TAU * float(j) / float(runes.size())
        runes[j].position = rune_center + Vector2(cos(phase) * 64.0, sin(phase) * 24.0)
        runes[j].rotation = sin(phase) * 0.28
        runes[j].modulate = Color(0.85 + 0.15 * sin(phase), 0.62 + 0.25 * cos(phase), 1.0, 0.65 + 0.25 * sin(phase))
    _update_occlusion()
    for entry in fades:
        var s: Sprite2D = entry.sprite
        var target := float(entry.target)
        if not is_equal_approx(s.modulate.a, target):
            s.modulate.a = move_toward(s.modulate.a, target, delta * 5.0)
