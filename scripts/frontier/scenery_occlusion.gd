extends RefCounted
## Region-local index of static, approved scenery that can obscure actors.
## This does not register dungeon walls, fog, shadows or ground decals.
const Marker := preload("res://scripts/frontier/scenery_silhouette.gd")
const HOSTILE := Color(1.0, 0.23, 0.15, 0.82)
const NEUTRAL := Color(1.0, 0.73, 0.20, 0.78)
const FRIENDLY := Color(0.36, 0.92, 0.48, 0.78)
const SUMMON := Color(0.76, 0.44, 1.0, 0.78)
const LOOT := Color(1.0, 0.91, 0.46, 0.94)
const CELL := 256.0
var _cells: Dictionary = {}
var _membership: Dictionary = {}

func clear() -> void:
    _cells.clear()
    _membership.clear()

func register_sprite(sprite: Sprite2D) -> void:
    if not is_instance_valid(sprite) or sprite.texture == null or _membership.has(sprite):
        return
    var bounds: Rect2 = sprite.get_global_transform() * sprite.get_rect()
    var keys := _keys(bounds)
    _membership[sprite] = keys
    for key in keys:
        if not _cells.has(key):
            _cells[key] = []
        _cells[key].append(sprite)

func unregister_sprite(sprite: Sprite2D) -> void:
    if not is_instance_valid(sprite) or not _membership.has(sprite):
        return
    for key in _membership[sprite]:
        var bucket: Array = _cells[key]
        bucket.erase(sprite)
        if bucket.is_empty():
            _cells.erase(key)
    _membership.erase(sprite)

func _keys(bounds: Rect2) -> Array[Vector2i]:
    var result: Array[Vector2i] = []
    var first := Vector2i((bounds.position / CELL).floor())
    var last := Vector2i((bounds.end / CELL).floor())
    for y in range(first.y, last.y + 1):
        for x in range(first.x, last.x + 1):
            result.append(Vector2i(x, y))
    return result

func watch(source: Node2D, anchor: Node2D, viewer: Node2D, color: Color, allowed: Callable = Callable()) -> Sprite2D:
    if not is_instance_valid(source) or not is_instance_valid(anchor):
        return null
    var marker := Marker.new()
    marker.configure(self, source, anchor, viewer, color, allowed)
    source.add_child(marker)
    return marker

func obscures(marker: Sprite2D, anchor: Node2D) -> bool:
    if marker.texture == null:
        return false
    var rect := marker.get_rect()
    var world_bounds: Rect2 = marker.get_global_transform() * rect
    var candidates := _foreground_candidates(world_bounds, anchor, false)
    if candidates.is_empty():
        return false
    # Test real sprite coverage, not just large transparent canopy rectangles.
    # This bounded sample grid is evaluated at 10 Hz for nearby eligible targets.
    var opaque := 0
    var covered := 0
    for y in range(7):
        for x in range(7):
            var point := rect.position + rect.size * Vector2((x + 0.5) / 7.0, (y + 0.5) / 7.0)
            if not marker.is_pixel_opaque(point):
                continue
            opaque += 1
            var world := marker.to_global(point)
            for candidate in candidates:
                if candidate.is_pixel_opaque(candidate.to_local(world)):
                    covered += 1
                    break
    # Ignore a tiny leaf crossing a corner; retain the whole readable silhouette
    # when a meaningful part of the actor or item is concealed.
    return opaque > 0 and covered >= 1 and float(covered) / float(opaque) >= 0.30

# Use the same depth and spatial lookup for both visibility modes. The player
# must keep detecting trees after they fade, or their alpha would oscillate.
func _foreground_candidates(world_bounds: Rect2, anchor: Node2D, include_faded: bool) -> Array[Sprite2D]:
    var candidates: Array[Sprite2D] = []
    var seen: Dictionary = {}
    for key in _keys(world_bounds):
        for candidate in _cells.get(key, []):
            if not is_instance_valid(candidate) or seen.has(candidate):
                continue
            seen[candidate] = true
            if not candidate.is_visible_in_tree() or candidate.is_queued_for_deletion():
                continue
            if not include_faded and candidate.modulate.a * candidate.self_modulate.a < 0.5:
                continue
            # Supported scenery and actors are on the same sorted layer.
            # A tree with a foot anchor behind the actor must not reveal it.
            if candidate.z_index < anchor.z_index:
                continue
            if candidate.z_index == anchor.z_index and candidate.global_position.y <= anchor.global_position.y:
                continue
            var cover: Rect2 = candidate.get_global_transform() * candidate.get_rect()
            if cover.intersects(world_bounds):
                candidates.append(candidate)
    return candidates

func player_covering_sprites(anchor: Node2D, body_bounds: Rect2) -> Array[Sprite2D]:
    var result: Array[Sprite2D] = []
    if not body_bounds.has_area():
        return result
    for candidate in _foreground_candidates(body_bounds, anchor, true):
        # Stable torso/head probe independent of the current artwork frame.
        # Ignore sparse leaf edges but fade every overlapping foreground tree.
        var hits := 0
        for y in range(5):
            for x in range(3):
                var world := body_bounds.position + body_bounds.size * Vector2((x + 0.5) / 3.0, (y + 0.5) / 5.0)
                if candidate.is_pixel_opaque(candidate.to_local(world)):
                    hits += 1
        if hits >= 2:
            result.append(candidate)
    return result
