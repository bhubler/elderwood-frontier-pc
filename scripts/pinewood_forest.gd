extends Node2D

const InteractionArt := preload("res://scripts/interaction_art.gd")

signal player_fell
signal wolf_defeated(variant: int)

const WayfindingArt := preload("res://scripts/wayfinding_art.gd")
const WorldCollision := preload("res://scripts/world_collision.gd")
const Wolf := preload("res://scripts/pinewood_wolf.gd")
const Fireball := preload("res://scripts/pinewood_fireball.gd")
const Layout := preload("res://scripts/forest_layout.gd")
const WildernessTerrain := preload("res://scripts/wilderness_terrain.gd")
const WildernessVegetation := preload("res://scripts/wilderness_vegetation.gd")
const PaintedGround := preload("res://scripts/frontier/prepared_painted_ground.gd")
const CorridorVisuals := preload("res://scripts/frontier/pinewood_corridor_visuals.gd")
const Occlusion := preload("res://scripts/frontier/scenery_occlusion.gd")
const StonehavenExterior := preload("res://scripts/frontier/stonehaven_exterior.gd")
const STONEHAVEN_GATEHOUSE := preload("res://art/stonehaven/gatehouse.png")
const STONEHAVEN_WALL := preload("res://art/stonehaven/curtain_wall.png")
const MONSTER_ART := "res://art/pinewood/briar_wolves.png"
const SOUTH_ENTRY := Vector2(0, 704)
const SOUTH_EXIT := Vector2(0, 795)
const SOUTH_GATE := Vector2(0, 835)
const STONEHAVEN_DISTRICT_SIGN := Vector2(300, -794)
const MAX_HEALTH := 100
const MAX_MANA := 100.0
const FIREBALL_COST := 2.0
const FIREBALL_DAMAGE := 4
const CAST_WINDUP_TIME := 0.18
const AIM_RANGE := 460.0
const AIM_CONE := 0.80
const TRACKING_SPEED := 4.5
const ROAD := Layout.PINEWOOD_ROAD
const CLEARING := Layout.PINEWOOD_CLEARING

var player: CharacterBody2D
var wolves: Array[Wolf] = []
var _wolf_textures: Array[Texture2D] = []
var defeated_wolves: Array[int] = []
var trees: Array[Vector2] = []
var boundary_trees: Array[Vector2] = []
var refined_gate := false
var using_bundle_terrain := false
var using_bundle_trees := false
var corridor_visuals: CorridorVisuals
var south_gate_art: Sprite2D
var health := MAX_HEALTH
var mana := MAX_MANA
var cast_cooldown := 0.0
var cast_windup := 0.0
var cast_direction := Vector2.UP
var cast_target: Wolf
var preview_target: Wolf
var fireballs: Array[Fireball] = []
var active := false
var combat_paused := false
var swing_cooldown := 0.0
const STRIKE_WINDUP := 0.10
var windup := 0.0
var pending_damage := 0
var swing_effect := 0.0
var swing_direction := Vector2.UP
var armor := 0
var swing_overlay: Node2D
var cast_effect: AnimatedSprite2D

func _ready() -> void:
	refined_gate = StonehavenExterior.install_south(self, player.z_index)
	InteractionArt.add_entrance_glow(self, SOUTH_GATE)
	InteractionArt.add_entrance_glow(self, Vector2(0, -640))
	if not refined_gate:
		InteractionArt.add_entrance_glow(self, Vector2(0, -826))
	WorldCollision.polygon(self, "ForestEdge", PackedVector2Array([
		Vector2(-900, -920), Vector2(900, -920), Vector2(900, 870), Vector2(-900, 870)
	]), CollisionPolygon2D.BUILD_SEGMENTS)
	for offset in [-85, 85]:
		WorldCollision.circle(self, "TrailGatePost", SOUTH_GATE + Vector2(offset, 0), 14.0)
	if not refined_gate:
		WorldCollision.box(self, "StonehavenWestWall", Rect2(-900, -666, 800, 42))
		WorldCollision.box(self, "StonehavenEastWall", Rect2(100, -666, 800, 42))
	swing_overlay = Node2D.new()
	swing_overlay.name = "SwingOverlay"
	swing_overlay.z_index = 11
	swing_overlay.draw.connect(_draw_swing)
	add_child(swing_overlay)
	cast_effect = AnimatedSprite2D.new()
	cast_effect.sprite_frames = Fireball.FRAMES
	cast_effect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cast_effect.hide()
	swing_overlay.add_child(cast_effect)
	_place_trees()
	_place_boundary_trees()
	if refined_gate:
		# The city-facing side is paved; woodland must not protrude through it.
		for i in range(boundary_trees.size() - 1, -1, -1):
			if boundary_trees[i].y < -624.0 and absf(boundary_trees[i].x) < 1500.0:
				boundary_trees.remove_at(i)
	_load_wilderness_art()
	var lettering := Node2D.new()
	lettering.z_index = 3
	lettering.draw.connect(func() -> void:
		WayfindingArt.draw_landmark(lettering, Vector2(-226, 269), WayfindingArt.STONEHAVEN_SIGN)
		if not refined_gate:
			WayfindingArt.draw_landmark(lettering, Vector2(184, -794), WayfindingArt.STONEHAVEN_SIGN)
	)
	add_child(lettering)
	var gate_texture := WayfindingArt._texture(WayfindingArt.ELDERWOOD_GATE)
	if gate_texture != null:
		south_gate_art = Sprite2D.new()
		south_gate_art.texture = gate_texture
		south_gate_art.centered = false
		south_gate_art.position = SOUTH_GATE - Vector2(gate_texture.get_width() * 0.5, gate_texture.get_height())
		south_gate_art.z_index = player.z_index + 1
		add_child(south_gate_art)
	if refined_gate:
		var sign_texture := WayfindingArt._texture(WayfindingArt.STONEHAVEN_SIGN)
		if sign_texture != null:
			var sign_art := Sprite2D.new()
			sign_art.texture = sign_texture
			var sign_scale := 106.0 / sign_texture.get_width()
			sign_art.scale = Vector2.ONE * sign_scale
			sign_art.position = Vector2(272, -575) - Vector2(0, 16)
			sign_art.offset = Vector2(0, -sign_texture.get_height() * 0.5) + Vector2(0, 16) / sign_scale
			sign_art.z_index = player.z_index
			add_child(sign_art)
	_spawn_wolf(Vector2(-357, 127), 0)
	_spawn_wolf(Vector2(170, -250), 1)
	_spawn_wolf(Vector2(-325, 330), 2)
	_spawn_wolf(Vector2(300, -470), 3)

func _place_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41072
	var candidates: Array[Vector2] = []
	var clear_of_trails: Array[Vector2] = []
	var overhanging_trails: Array[Vector2] = []
	for i in range(390):
		var p := Vector2(rng.randf_range(-875.0, 875.0), rng.randf_range(-585.0, 852.0))
		if Layout.near_route(p, [ROAD], 91.0) or Layout.near_route(p, [CLEARING], 74.0):
			continue
		if p.distance_to(Vector2(170, -250)) < 93.0 or not Layout.has_trunk_clearance(p, candidates):
			continue
		candidates.append(p)
		# Tall canopy artwork rises above the trunk and can cover the road behind it.
		var canopy := p + Vector2(0, -105)
		if Layout.near_route(canopy, [ROAD], 126.0) or Layout.near_route(canopy, [CLEARING], 105.0):
			overhanging_trails.append(p)
		else:
			clear_of_trails.append(p)
	var ranked := clear_of_trails + overhanging_trails
	trees.assign(ranked.slice(0, roundi(candidates.size() * 0.5)))
	trees.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)

func _place_boundary_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 70221
	for side in [-1, 1]:
		# Bury the curtain-wall ends in the outer woods.
		for x in [1120, 1232, 1320]:
			for y in [-730, -605]:
				boundary_trees.append(Vector2(side * (x + rng.randf_range(-22.0, 22.0)), y + rng.randf_range(-24.0, 24.0)))
		for y in range(-1030, 1050, 77):
			boundary_trees.append(Vector2(side * rng.randf_range(900.0, 974.0), y + rng.randf_range(-24.0, 24.0)))
		for x in range(175, 890, 81):
			boundary_trees.append(Vector2(side * x, rng.randf_range(-1060.0, -944.0)))
			boundary_trees.append(Vector2(side * x, rng.randf_range(881.0, 982.0)))

func _load_wilderness_art() -> void:
	if ResourceLoader.exists(WildernessTerrain.TILESET_PATH):
		var terrain := WildernessTerrain.new()
		terrain.name = "WildernessTerrain"
		terrain.z_index = -10
		terrain.roads = [ROAD]
		terrain.trails = [CLEARING]
		terrain.road_half_width = 52.0
		terrain.trail_half_width = 35.0
		terrain.cobble_center = Vector2(0, -790)
		terrain.cobble_radius = 132.0
		terrain.cobble_over_roads = true
		terrain.ground_bounds = Rect2(-1530, -1320, 3060, 2590)
		add_child(terrain)
		using_bundle_terrain = not terrain.get_used_cells().is_empty()
		if using_bundle_terrain:
			var painted := PaintedGround.new()
			if painted.configure([ROAD, CLEARING], "res://art/overhaul/environment/terrain/original_pinewood/", true):
				terrain.add_child(painted)
			else:
				painted.free()
	var terrain_node := get_node_or_null("WildernessTerrain")
	var custom := CorridorVisuals.new()
	custom.player = player
	custom.authored_trees.assign(trees)
	custom.outer_trees.assign(boundary_trees)
	custom.painted_ground_ready = terrain_node != null and terrain_node.has_node("PreparedPaintedGround")
	add_child(custom)
	if custom.installed:
		corridor_visuals = custom
		y_sort_enabled = true
		using_bundle_trees = true
		return
	custom.queue_free()
	for p in trees:
		WorldCollision.circle(self, "PineTrunk", p, 12.0)
	if DirAccess.dir_exists_absolute(WildernessVegetation.PACK_ROOT):
		var vegetation := WildernessVegetation.new()
		vegetation.name = "WildernessVegetation"
		vegetation.use_authored_layout = true
		vegetation.authored_trunks.assign(trees + boundary_trees)
		add_child(vegetation)
		using_bundle_trees = vegetation.trees_placed > 0

func cycle_lighting() -> String:
	if is_instance_valid(corridor_visuals):
		return corridor_visuals.cycle_lighting()
	return ""

func _spawn_wolf(at: Vector2, variant: int) -> void:
	if defeated_wolves.has(variant):
		return
	var wolf := Wolf.new()
	wolf.position = at
	wolf.player = player
	wolf.variant = variant
	wolf.art = _wolf_texture(variant)
	add_child(wolf)
	if is_instance_valid(corridor_visuals) and is_instance_valid(wolf.artwork):
		wolf.z_index = player.z_index
		corridor_visuals.occlusion.watch(wolf.artwork, wolf, player, Occlusion.HOSTILE, wolf.can_show_silhouette)
	wolves.append(wolf)

func _wolf_texture(variant: int) -> Texture2D:
	# One atlas read and at most two cropped textures per forest instance.
	if _wolf_textures.is_empty():
		_wolf_textures.resize(2)
		if ResourceLoader.exists(MONSTER_ART):
			var atlas := load(MONSTER_ART) as Texture2D
			if atlas != null:
				var image := atlas.get_image()
				if image != null:
					var half := atlas.get_width() / 2.0
					for i in range(2):
						var area := Rect2i(roundi(i * half), 0, floori(half), atlas.get_height())
						var sprite := image.get_region(area)
						var tight := sprite.get_used_rect()
						if tight.has_area():
							_wolf_textures[i] = ImageTexture.create_from_image(sprite.get_region(tight))
	return _wolf_textures[variant % 2]

func _physics_process(delta: float) -> void:
	if not active:
		return
	if is_instance_valid(south_gate_art):
		south_gate_art.z_index = player.z_index + (1 if to_local(player.global_position).y + 16.0 < SOUTH_GATE.y else -1)
	swing_cooldown = maxf(0.0, swing_cooldown - delta)
	if swing_effect > 0.0:
		swing_effect = maxf(0.0, swing_effect - delta)
		swing_overlay.queue_redraw()
	if combat_paused or in_stonehaven():
		pending_damage = 0
		if cast_windup > 0.0:
			cast_windup = 0.0
			cast_effect.hide()
			player.cancel_cast_pose()
		_set_preview_target(null)
		return
	var cursor := get_local_mouse_position()
	_set_preview_target(_select_spell_target(cursor_aim(cursor), cursor))
	mana = minf(MAX_MANA, mana + delta * 0.70)
	cast_cooldown = maxf(0.0, cast_cooldown - delta)
	if cast_windup > 0.0:
		cast_windup -= delta
		_position_cast_effect()
		if cast_windup <= 0.0:
			_launch_fireball()
	_tick_fireballs(delta)
	if pending_damage > 0:
		windup -= delta
		if windup <= 0.0:
			_resolve_strike()
	for wolf in wolves:
		if wolf.tick(delta):
			health = maxi(0, health - maxi(1, 4 - armor))
			player.play_hurt()
			if health == 0:
				recover_at_trailhead()
				player_fell.emit()
				return

func attack(damage: int, facing: Vector2, auto_aim := true) -> void:
	if not active or combat_paused or in_stonehaven() or swing_cooldown > 0.0 or cast_windup > 0.0:
		return
	swing_cooldown = 0.38
	windup = STRIKE_WINDUP
	pending_damage = damage
	swing_direction = facing
	if auto_aim:
		var nearest := _nearby_wolf()
		if nearest != null:
			swing_direction = _player_feet().direction_to(nearest.position)
	player.play_strike(swing_direction, true)

func _player_feet() -> Vector2:
	return to_local(player.global_position) + Vector2(0, 16)

func _nearby_wolf(facing := Vector2.ZERO) -> Wolf:
	var feet := _player_feet()
	var nearest: Wolf
	var reach := 91.0
	for wolf in wolves:
		var distance := feet.distance_to(wolf.position)
		var direction := feet.direction_to(wolf.position)
		if distance < reach and (facing == Vector2.ZERO or direction == Vector2.ZERO or direction.dot(facing) > 0.35):
			if facing != Vector2.ZERO and not _wall_hit(feet, wolf.position).is_empty():
				continue
			nearest = wolf
			reach = distance
	return nearest

func _resolve_strike() -> void:
	var damage := pending_damage
	pending_damage = 0
	swing_effect = 0.16
	var nearest := _nearby_wolf(swing_direction)
	if nearest != null:
		_damage_wolf(nearest, damage)
	swing_overlay.queue_redraw()

func _damage_wolf(wolf: Wolf, damage: int) -> void:
	wolf.strike(damage)
	if wolf.health == 0:
		wolves.erase(wolf)
		wolf.queue_free()
		wolf_defeated.emit(wolf.variant)

func cast_fireball(facing: Vector2, cursor := Vector2.INF) -> bool:
	if not active or combat_paused or in_stonehaven() or cast_cooldown > 0.0 or pending_damage > 0:
		return false
	if mana < FIREBALL_COST:
		return false
	cast_direction = facing.normalized()
	cast_target = _select_spell_target(cast_direction, cursor if cursor != Vector2.INF else get_local_mouse_position())
	if is_instance_valid(cast_target):
		cast_direction = _player_feet().direction_to(cast_target.position)
	cast_windup = CAST_WINDUP_TIME
	cast_cooldown = 0.8
	player.play_cast(cast_direction, CAST_WINDUP_TIME)
	_position_cast_effect()
	cast_effect.show()
	cast_effect.play(&"windup")
	cast_effect.set_frame_and_progress(0, 0.0)
	return true

func cursor_aim(cursor: Vector2, melee := false) -> Vector2:
	var feet := _player_feet()
	if melee:
		for wolf in wolves:
			if feet.distance_to(wolf.position) < 91.0 and _cursor_over_wolf(cursor, wolf):
				cursor = wolf.position
				break
	var aim := feet.direction_to(cursor)
	return player.facing if aim == Vector2.ZERO else aim

func _cursor_over_wolf(cursor: Vector2, wolf: Wolf) -> bool:
	return Rect2(wolf.position + Vector2(-37, -59), Vector2(74, 68)).has_point(cursor)

func _select_spell_target(facing: Vector2, cursor: Vector2) -> Wolf:
	var feet := _player_feet()
	var best: Wolf
	var best_score := -INF
	for wolf in wolves:
		var offset := wolf.position - feet
		var distance := offset.length()
		if distance > AIM_RANGE:
			continue
		var hovered := _cursor_over_wolf(cursor, wolf)
		var alignment := offset.normalized().dot(facing)
		if not hovered and alignment < AIM_CONE:
			continue
		var score := (2.0 if hovered else alignment) - distance / AIM_RANGE * 0.35
		if score > best_score and _wall_hit(feet, wolf.position).is_empty():
			best = wolf
			best_score = score
	return best

func _set_preview_target(wolf: Wolf) -> void:
	if preview_target == wolf:
		return
	if is_instance_valid(preview_target):
		preview_target.targeted = false
		preview_target.queue_redraw()
	preview_target = wolf
	if is_instance_valid(preview_target):
		preview_target.targeted = true
		preview_target.queue_redraw()

func _wall_hit(start: Vector2, finish: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(to_global(start), to_global(finish), 1, [player.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query)

func _position_cast_effect() -> void:
	cast_effect.position = to_local(player.global_position) + Vector2(0, -12) + cast_direction * 18.0

func _launch_fireball() -> void:
	cast_effect.hide()
	mana -= FIREBALL_COST
	var ball := Fireball.new()
	ball.position = _player_feet()
	ball.direction = cast_direction
	if is_instance_valid(cast_target) and cast_target.health > 0:
		ball.target = cast_target
		ball.direction = ball.position.direction_to(cast_target.position)
	ball.z_index = 11
	add_child(ball)
	fireballs.append(ball)

func _tick_fireballs(delta: float) -> void:
	for i in range(fireballs.size() - 1, -1, -1):
		var ball := fireballs[i]
		if ball.burst > 0.0:
			ball.burst -= delta
			if ball.burst <= 0.0:
				ball.queue_free()
				fireballs.remove_at(i)
			continue
		ball.remaining -= delta
		var start := ball.position
		if is_instance_valid(ball.target) and ball.target.health > 0:
			ball.direction = Vector2.from_angle(rotate_toward(
				ball.direction.angle(), start.angle_to_point(ball.target.position), TRACKING_SPEED * delta
			))
			ball.point_along_flight()
		var finish := start + ball.direction * Fireball.SPEED * delta
		var obstacle := _wall_hit(start, finish)
		if not obstacle.is_empty():
			finish = to_local(obstacle["position"])
		var target: Wolf
		var nearest_distance := INF
		for wolf in wolves:
			var hit_at := Geometry2D.get_closest_point_to_segment(wolf.position, start, finish)
			if wolf.position.distance_squared_to(hit_at) <= 22.0 * 22.0:
				var distance := start.distance_squared_to(hit_at)
				if distance < nearest_distance and (obstacle.is_empty() or hit_at != finish):
					nearest_distance = distance
					target = wolf
					ball.position = hit_at
		if target != null:
			_damage_wolf(target, FIREBALL_DAMAGE)
			ball.detonate()
		else:
			ball.position = finish
			if not obstacle.is_empty() or ball.remaining <= 0.0:
				ball.detonate()

func clear_fireballs() -> void:
	cast_effect.hide()
	player.cancel_cast_pose()
	cast_windup = 0.0
	cast_cooldown = 0.0
	cast_target = null
	_set_preview_target(null)
	for ball in fireballs:
		ball.queue_free()
	fireballs.clear()

func recover_at_trailhead() -> void:
	health = MAX_HEALTH
	mana = MAX_MANA
	clear_fireballs()
	swing_cooldown = 0.0
	pending_damage = 0
	swing_effect = 0.0
	swing_overlay.queue_redraw()
	for wolf in wolves:
		wolf.reset_position()
	player.global_position = to_global(SOUTH_ENTRY)
	player.get_node("Camera2D").reset_smoothing()

func in_stonehaven() -> bool:
	return to_local(player.global_position).y < -679.0

func _draw() -> void:
	if not using_bundle_terrain:
		_draw_placeholder_ground()
	if not using_bundle_trees:
		for p in trees:
			_draw_pine(p)
	if not refined_gate:
		_draw_gate()
	if not using_bundle_trees:
		for p in boundary_trees:
			_draw_pine(p)

func _draw_placeholder_ground() -> void:
	draw_rect(Rect2(-1530, -1320, 3060, 2590), Color("#243b33"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 712
	for i in range(2800):
		var p := Vector2(rng.randf_range(-990.0, 990.0), rng.randf_range(-585.0, 920.0))
		var tint := Color("#385043") if i % 3 == 0 else Color("#30473b")
		draw_circle(p, rng.randf_range(2.0, 27.0), tint)
		if i % 6 == 0:
			draw_line(p, p + Vector2(3, -7), Color("#65805b"), 1.0)
	_draw_track(CLEARING, 76.0)
	_draw_track(ROAD, 112.0)
	for i in range(240):
		var at := rng.randi_range(0, ROAD.size() - 2)
		var start: Vector2 = ROAD[at]
		var end: Vector2 = ROAD[at + 1]
		var p := start.lerp(end, rng.randf()) + (end - start).normalized().orthogonal() * rng.randf_range(-46.0, 46.0)
		draw_circle(p, rng.randf_range(1.3, 4.2), Color("#94856b") if i % 2 == 0 else Color("#55493b"))

func _draw_swing() -> void:
	var center := to_local(player.global_position) + Vector2(0, -2)
	if swing_effect > 0.0 and not player.is_showing_sword_strike():
		var angle := swing_direction.angle()
		var opacity := swing_effect / 0.16
		var armed: bool = not player.equipped_weapon.is_empty()
		var sweep := lerpf(0.8, -0.75, opacity)
		var blade := Vector2.from_angle(angle + sweep)
		var tint := Color(1.0, 0.84, 0.52, opacity)
		var radius := 55.0 if armed else 37.0
		swing_overlay.draw_arc(center, radius, angle + sweep - 0.62, angle + sweep, 14, tint, 4.0, true)
		if armed:
			swing_overlay.draw_line(center + blade * 18.0, center + blade * radius,
				Color(0.85, 0.91, 0.95, opacity), 4.0, true)

func _draw_track(points: Array, width: float) -> void:
	var route := PackedVector2Array(points)
	draw_polyline(route, Color("#514939"), width, true)
	draw_polyline(route, Color("#6d5b43"), width * 0.86, true)
	draw_polyline(route, Color("#7d694e"), width * 0.63, true)

func _draw_pine(p: Vector2) -> void:
	var grove := WayfindingArt._texture("res://art/landmarks/pine_grove.png")
	if grove != null:
		var width := 105.0
		var height := width * grove.get_height() / grove.get_width()
		draw_texture_rect(grove, Rect2(p - Vector2(width * 0.5, height), Vector2(width, height)), false)

func _draw_gate() -> void:
	if not using_bundle_terrain:
		draw_rect(Rect2(-900, -920, 1800, 254), Color("#454c4e"))
		for row in range(10):
			for column in range(40):
				var p := Vector2(-900 + column * 46 - (row % 2) * 23, -920 + row * 29)
				draw_rect(Rect2(p, Vector2(43, 26)), Color("#565957") if (row + column) % 3 == 0 else Color("#4d514f"))
	# Set the stone foundations on the collision line, then layer the towers
	# over the inner ends of the curtain walls. The arch itself is transparent.
	for x in [-1251, -900, -549, 197, 548, 899]:
		draw_texture_rect(STONEHAVEN_WALL, Rect2(x, -716, 352, 92), false)
	draw_texture_rect(STONEHAVEN_GATEHOUSE, Rect2(-280, -962, 560, 338), false)
