extends Node2D

const InteractionArt := preload("res://scripts/interaction_art.gd")

const ElderwoodType := preload("res://scripts/elderwood_type.gd")
## Elderwood Frontier: a modest wilderness settlement with room to grow.
## The inn is an authored sprite; the other buildings are temporary placeholders.
const WELL_ART_PATH := "res://art/village_well.png"
const WELL_POSITION := Vector2(0, 35)
const WayfindingArt := preload("res://scripts/wayfinding_art.gd")
const PINEWOOD_ENTRANCE := Vector2(4, -670)
const ForestLayout := preload("res://scripts/forest_layout.gd")
const WorldCollision := preload("res://scripts/world_collision.gd")
const WildernessTerrain := preload("res://scripts/wilderness_terrain.gd")
const WildernessVegetation := preload("res://scripts/wilderness_vegetation.gd")
const VillageVisuals := preload("res://scripts/frontier/elderwood_village_visuals.gd")
const PaintedGround := preload("res://scripts/frontier/prepared_painted_ground.gd")
const VillageLandscape := preload("res://scripts/frontier/elderwood_village_landscape.gd")
const TILE_W: float = 96.0
const TILE_H: float = 48.0
const EXTENT: int = 24

var well_art: Texture2D
var using_bundle_trees := false
var using_overhaul_trees := false
var using_overhaul_furniture := false
var trees: Array[Vector2] = []
var buildings: Array[Dictionary] = [
	{"pos": Vector2(380, -230), "name": "TOWN HALL", "roof": Color("#514c47"), "kind": "hall"},
	{"pos": Vector2(-520, 225), "name": "COTTAGE", "roof": Color("#625448"), "kind": "house"},
	{"pos": Vector2(-250, 436), "name": "COTTAGE", "roof": Color("#5a5141"), "kind": "house"},
	{"pos": Vector2(410, 280), "name": "COTTAGE", "roof": Color("#514c56"), "kind": "house"}
]


func _ready() -> void:
	InteractionArt.add_entrance_glow(self, PINEWOOD_ENTRANCE)
	InteractionArt.add_entrance_glow(self, Vector2(-390, -190))
	well_art = _load_well_art()
	var rng := RandomNumberGenerator.new()
	rng.seed = 17361
	for i in range(155):
		var tx: int = rng.randi_range(-EXTENT + 2, EXTENT - 2)
		var ty: int = rng.randi_range(-EXTENT + 2, EXTENT - 2)
		var p: Vector2 = iso(tx, ty)
		if abs(p.x) < 730.0 and abs(p.y) < 520.0:
			continue
		if p.distance_to(PINEWOOD_ENTRANCE) < 185.0:
			continue
		if ForestLayout.near_route(p, ForestLayout.ROADS, ForestLayout.TRAIL_CLEARANCE) \
		or ForestLayout.near_route(p, ForestLayout.TRAILS, ForestLayout.TRAIL_CLEARANCE) \
		or not ForestLayout.has_trunk_clearance(p, trees):
			continue
		trees.append(p)
	_load_wayfarer_art()
	_load_village_building_art()
	_load_wilderness_terrain()
	_load_wilderness_vegetation()
	using_overhaul_furniture = VillageVisuals.install_furniture(self)
	_make_collision()
	_install_grounded_landmarks()
	VillageLandscape.install(self, trees)
	queue_redraw()

func _install_grounded_landmarks() -> void:
	for item in [
		["VillageSignArtwork", Vector2(58, -290), WayfindingArt.ELDERWOOD_SIGN],
		["VillageGateArtwork", PINEWOOD_ENTRANCE, WayfindingArt.PINEWOOD_GATE]
	]:
		var at: Vector2 = item[1]
		var tex := WayfindingArt._texture(item[2])
		if tex != null:
			VillageVisuals.add_grounded_art(self, item[0], tex,
				at - Vector2(tex.get_width() * 0.5, tex.get_height()), at)
	if well_art != null:
		VillageVisuals.add_grounded_art(self, "VillageWellArtwork", well_art,
			WELL_POSITION + Vector2(-40, -68), WELL_POSITION + Vector2(0, 27))

func _load_well_art() -> Texture2D:
	# Editor runs can happen before Godot imports a newly pulled PNG.
	if OS.has_feature("editor") and FileAccess.file_exists(WELL_ART_PATH):
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(WELL_ART_PATH)) == OK:
			return ImageTexture.create_from_image(image)
	if ResourceLoader.exists(WELL_ART_PATH):
		return load(WELL_ART_PATH) as Texture2D
	return null

func _make_collision() -> void:
	var obstacles := Node2D.new()
	obstacles.name = "WorldCollision"
	add_child(obstacles)

	var perimeter := PackedVector2Array([
		Vector2(-2380, -1280), Vector2(2380, -1280),
		Vector2(2380, 1280), Vector2(-2380, 1280)
	])
	var terrain := get_node_or_null("WildernessTerrain") as WildernessTerrain
	if terrain != null and terrain.tile_set != null:
		perimeter = terrain.village_playable_outline()
	WorldCollision.polygon(obstacles, "VillageBoundary", perimeter, CollisionPolygon2D.BUILD_SEGMENTS)
	if has_node("WayfarerInnArtwork"):
		var inn_outline := PackedVector2Array([
			Vector2(-640, -235), Vector2(-430, -341), Vector2(-151, -239),
			Vector2(-151, -208), Vector2(-367, -157), Vector2(-459, -147),
			Vector2(-640, -199)
		])
		var door := Vector2(-390, -190)
		for i in range(inn_outline.size()):
			inn_outline[i] = door + (inn_outline[i] - door) * 1.05
		WorldCollision.polygon(obstacles, "WayfarerInn", inn_outline)
	for building in buildings:
		var pos: Vector2 = building["pos"]
		var art_name := "TownHallArtwork" if building["kind"] == "hall" else ("CottageOneArtwork" if pos.x < -300.0 else ("CottageTwoArtwork" if pos.x < 100.0 else "CottageThreeArtwork"))
		var art := get_node_or_null(art_name) as Sprite2D
		if art != null and art.has_meta("solid_footprint"):
			WorldCollision.polygon(obstacles, art_name, art.get_meta("solid_footprint"))
			continue
		# Follow the shoulders of the building so approaching from the rear stops
		# above the walls, while players can still round the upper corners.
		WorldCollision.polygon(obstacles, str(building["name"]).to_pascal_case(), PackedVector2Array([
			pos + Vector2(-92, 44), pos + Vector2(-92, -67),
			pos + Vector2(-48, -111), pos + Vector2(38, -119),
			pos + Vector2(92, -74), pos + Vector2(92, 44)
		]))
	var stall_bounds := Rect2(202, -27, 156, 56)
	var goods := get_node_or_null("GeneralGoodsArtwork") as Sprite2D
	if goods != null and goods.has_meta("solid_footprint"):
		WorldCollision.polygon(obstacles, "GeneralGoods", goods.get_meta("solid_footprint"))
	else:
		WorldCollision.box(obstacles, "GeneralGoods", stall_bounds)
	WorldCollision.circle(obstacles, "Well", WELL_POSITION, 32.0)
	for p in [Vector2(-180, -80), Vector2(190, -110), Vector2(-210, 230)]:
		WorldCollision.circle(obstacles, "LanternPost", p, 4.0)
	WorldCollision.circle(obstacles, "VillageSign", Vector2(58, -290), 9.0)
	for offset in [-85, 85]:
		WorldCollision.circle(obstacles, "TrailGatePost",
			PINEWOOD_ENTRANCE + Vector2(offset, 0), 14.0)
	if not using_overhaul_trees:
		for tree_pos in trees:
			WorldCollision.circle(obstacles, "TreeTrunk", tree_pos, 8.0)

func _load_wilderness_terrain() -> void:
	if not ResourceLoader.exists(WildernessTerrain.TILESET_PATH):
		return
	var terrain := WildernessTerrain.new()
	terrain.name = "WildernessTerrain"
	terrain.z_index = -10
	terrain.ground_bounds = Rect2(-2230, -1240, 4460, 2480)
	var revised_routes := VillageVisuals.routes()
	terrain.roads = revised_routes.slice(0, 5) + revised_routes.slice(8)
	add_child(terrain)
	var painted := PaintedGround.new()
	if painted.configure(VillageVisuals.routes(), "res://art/overhaul/environment/terrain/elderwood_village/", true):
		terrain.add_child(painted)
	else:
		painted.free()

func _load_wilderness_vegetation() -> void:
	using_overhaul_trees = VillageVisuals.install_trees(self, trees)
	if using_overhaul_trees:
		using_bundle_trees = true
		return
	if not DirAccess.dir_exists_absolute(WildernessVegetation.PACK_ROOT):
		return
	var vegetation := WildernessVegetation.new()
	vegetation.name = "WildernessVegetation"
	vegetation.trunks = trees.duplicate()
	vegetation.authored_trunks = trees
	vegetation.keep_clear = [PINEWOOD_ENTRANCE]
	add_child(vegetation)
	using_bundle_trees = vegetation.trees_placed == trees.size()

func _load_wayfarer_art() -> void:
	# Add the supplied PNG at res://art/wayfarer_inn.png to enable artwork.
	var asset_path: String = "res://art/wayfarer_inn.png"
	if not ResourceLoader.exists(asset_path):
		return
	var tex: Texture2D = load(asset_path) as Texture2D
	if tex == null:
		return
	var inn := Sprite2D.new()
	inn.name = "WayfarerInnArtwork"
	inn.texture = tex
	inn.position = Vector2(-390, -290)
	inn.scale = Vector2(0.40, 0.40)
	VillageVisuals.refine_inn(self, inn)
	add_child(inn)

func _load_village_building_art() -> void:
	# Prefer the local village set, with matching shipped art on fresh checkouts.
	var assets: Array[Dictionary] = [
		{"file": "town_hall.png", "pos": Vector2(380, -280), "scale": 0.42, "node": "TownHallArtwork"},
		{"file": "cottage_1.png", "pos": Vector2(-520, 167), "scale": 0.39, "node": "CottageOneArtwork"},
		{"file": "cottage_2.png", "pos": Vector2(-250, 378), "scale": 0.39, "node": "CottageTwoArtwork"},
		{"file": "cottage_3.png", "pos": Vector2(410, 222), "scale": 0.39, "node": "CottageThreeArtwork"},
		{"file": "general_goods.png", "pos": Vector2(280, -49), "scale": 0.38, "node": "GeneralGoodsArtwork"}
	]
	for item in assets:
		var path: String = "res://art/village_buildings/" + str(item["file"])
		var texture := WayfindingArt._texture(path)
		var size_factor: float = item["scale"]
		if texture == null:
			var fallback := "residence"
			var width := 205.0
			match str(item["file"]):
				"town_hall.png":
					fallback = "civic"
					width = 235.0
				"general_goods.png":
					fallback = "goods_shop"
					width = 162.0
			texture = WayfindingArt._texture("res://art/landmarks/" + fallback + ".png")
			if texture == null:
				continue
			size_factor = width / texture.get_width()
		var sprite := Sprite2D.new()
		sprite.name = str(item["node"])
		sprite.texture = texture
		sprite.position = item["pos"]
		sprite.scale = Vector2.ONE * size_factor
		var front := Vector2.ZERO
		var factor := 1.68
		var minimum := 290.0
		var maximum := 350.0
		match str(item["node"]):
			"TownHallArtwork":
				front = Vector2(380, -186)
				factor = 1.30
				minimum = 270.0
				maximum = 330.0
			"CottageOneArtwork":
				front = Vector2(-520, 269)
			"CottageTwoArtwork":
				front = Vector2(-250, 480)
			"CottageThreeArtwork":
				front = Vector2(410, 324)
				sprite.flip_h = true
			"GeneralGoodsArtwork":
				front = Vector2(280, 11)
				factor = 1.45
				minimum = 200.0
				maximum = 235.0
		VillageVisuals.refine_building(self, sprite, front, factor, minimum, maximum)
		add_child(sprite)


func iso(tx: int, ty: int) -> Vector2:
	return Vector2((tx - ty) * TILE_W * 0.5, (tx + ty) * TILE_H * 0.5)

func _draw() -> void:
	if not has_node("WildernessTerrain"):
		_draw_ground()
		_draw_village_paths()
	if not using_bundle_trees:
		for tree_pos in trees:
			_draw_tree(tree_pos)
	for building in buildings:
		var art_node := ""
		match str(building["kind"]):
			"hall": art_node = "TownHallArtwork"
			"house":
				var pos: Vector2 = building["pos"]
				if pos.x < -300.0:
					art_node = "CottageOneArtwork"
				elif pos.x < 100.0:
					art_node = "CottageTwoArtwork"
				else:
					art_node = "CottageThreeArtwork"
		if not has_node(art_node):
			_draw_building(building)
	if not has_node("GeneralGoodsArtwork"):
		_draw_general_goods_stand(Vector2(280, -15))
	_draw_well(WELL_POSITION)
	if not using_overhaul_furniture:
		_draw_lantern(Vector2(-180, -80))
		_draw_lantern(Vector2(190, -110))
		_draw_lantern(Vector2(-210, 230))

func _draw_ground() -> void:
	# Painterly layered earth and grass. No visible diamond grid.
	draw_rect(Rect2(-3050, -1680, 6100, 3360), Color("#293e30"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41129
	for i in range(3700):
		var p := Vector2(rng.randf_range(-1900.0, 1900.0), rng.randf_range(-1100.0, 1100.0))
		var radius := rng.randf_range(3.0, 20.0)
		var tint := Color("#344b36") if i % 4 == 0 else Color("#3c5139")
		if i % 7 == 0:
			tint = Color("#4a4b34")
		draw_circle(p, radius, Color(tint, 0.32))
	for i in range(2800):
		var p := Vector2(rng.randf_range(-1750.0, 1750.0), rng.randf_range(-1000.0, 1000.0))
		var grass := Color("#65734a") if i % 3 == 0 else Color("#49633e")
		draw_line(p, p + Vector2(rng.randf_range(-3.0, 3.0), -rng.randf_range(3.0, 9.0)), Color(grass, 0.54), 1.0)
	for i in range(230):
		var p := Vector2(rng.randf_range(-1700.0, 1700.0), rng.randf_range(-1000.0, 1000.0))
		draw_circle(p, rng.randf_range(2.0, 6.0), Color("#676b59", 0.67))

func _draw_village_paths() -> void:
	# Earth tracks: irregular soft edges, packed dirt, embedded pebbles.
	var routes := VillageVisuals.routes()
	for i in range(routes.size()):
		var width := ForestLayout.TRAIL_HALF_WIDTH if i >= 5 else ForestLayout.ROAD_HALF_WIDTH
		_draw_dirt_track(PackedVector2Array(routes[i]), width)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7183
	for route in routes:
		for j in range(route.size() - 1):
			var start: Vector2 = route[j]
			var end: Vector2 = route[j + 1]
			var length: float = start.distance_to(end)
			var count: int = int(length / 3.0)
			for k in range(count):
				var t: float = rng.randf()
				var along: Vector2 = start.lerp(end, t)
				var sideways: Vector2 = (end - start).normalized().orthogonal()
				var p: Vector2 = along + sideways * rng.randf_range(-31.0, 31.0)
				var radius: float = rng.randf_range(0.7, 3.3)
				var c := Color("#a48c65") if k % 5 == 0 else Color("#493f30")
				draw_circle(p, radius, Color(c, 0.57))
	for i in range(260):
		var p := Vector2(rng.randf_range(-730.0, 730.0), rng.randf_range(-500.0, 500.0))
		var c := Color("#687451") if i % 3 == 0 else Color("#536d42")
		draw_line(p, p + Vector2(3.0, -rng.randf_range(4.0, 11.0)), Color(c, 0.75), 1.5)

func _draw_dirt_track(route: PackedVector2Array, half_width: float) -> void:
	var width := half_width * 2.0
	draw_polyline(route, Color("#4d4933"), width, true)
	draw_polyline(route, Color("#65573b"), width * 0.86, true)
	draw_polyline(route, Color("#82704d"), width * 0.60, true)
	draw_polyline(route, Color("#9b8055", 0.25), width * 0.28, true)

func _draw_well(p: Vector2) -> void:
	draw_ellipse_placeholder(p + Vector2(0, 10), 48.0, 22.0, Color(0, 0, 0, 0.25))
	# Center the stone base on the collision footprint with the crank rising above it.
	if well_art != null:
		if not has_node("VillageWellArtwork"):
			draw_texture(well_art, p + Vector2(-40, -68))
		return
	draw_circle(p, 32.0, Color("#524f46"))
	draw_circle(p, 23.0, Color("#8c8878"))
	draw_circle(p, 17.0, Color("#253b42"))
	draw_line(p + Vector2(-25, -8), p + Vector2(-25, -60), Color("#594532"), 7.0)
	draw_line(p + Vector2(25, -8), p + Vector2(25, -60), Color("#594532"), 7.0)
	draw_line(p + Vector2(-32, -60), p + Vector2(32, -60), Color("#44372d"), 9.0)
	draw_line(p + Vector2(0, -60), p + Vector2(0, -23), Color("#a58a62"), 2.0)

func draw_ellipse_placeholder(p: Vector2, rx: float, ry: float, tint: Color) -> void:
	draw_set_transform(p, 0.0, Vector2(1.0, ry / rx))
	draw_circle(Vector2.ZERO, rx, tint)
	draw_set_transform(Vector2.ZERO)

func _draw_general_goods_stand(p: Vector2) -> void:
	# A small open-air trader's stall, not a permanent shop.
	draw_rect(Rect2(p + Vector2(-78, -12), Vector2(156, 56)), Color("#49372a"))
	draw_rect(Rect2(p + Vector2(-83, -19), Vector2(166, 14)), Color("#917049"))
	for x in [-70.0, 70.0]:
		draw_line(p + Vector2(x, -15), p + Vector2(x, -96), Color("#57402c"), 9.0)
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-95, -97), p + Vector2(-55, -124),
		p + Vector2(65, -124), p + Vector2(95, -97)
	]), Color("#9b7751"))
	for x in [-50.0, 0.0, 50.0]:
		draw_line(p + Vector2(x, -120), p + Vector2(x + 10, -97), Color("#724e42"), 12.0)
	for x in [-45.0, -8.0, 29.0]:
		draw_circle(p + Vector2(x, -30), 13.0, Color("#a4793f"))
		draw_circle(p + Vector2(x + 7, -28), 8.0, Color("#71804a"))
	draw_rect(Rect2(p + Vector2(-64, 7), Vector2(30, 33)), Color("#796042"))
	draw_rect(Rect2(p + Vector2(42, 12), Vector2(30, 28)), Color("#796042"))
	draw_string(ElderwoodType.DISPLAY, p + Vector2(-65, 65), "GENERAL GOODS", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#ead4a3"))

func _draw_building(b: Dictionary) -> void:
	var p: Vector2 = b["pos"]
	var roof: Color = b["roof"]
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-125, 28), p + Vector2(0, 84),
		p + Vector2(125, 28), p + Vector2(0, -25)
	]), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(p + Vector2(-92, -67), Vector2(184, 111)), Color("#a98d6b"))
	draw_rect(Rect2(p + Vector2(-92, -67), Vector2(184, 111)), Color("#48382e"), false, 5.0)
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-115, -65), p + Vector2(0, -155),
		p + Vector2(115, -65), p + Vector2(0, -12)
	]), roof)
	draw_line(p + Vector2(-115, -65), p + Vector2(0, -155), Color("#342c2b"), 6.0)
	draw_line(p + Vector2(0, -155), p + Vector2(115, -65), Color("#342c2b"), 6.0)
	draw_rect(Rect2(p + Vector2(-19, -9), Vector2(38, 53)), Color("#483126"))
	draw_circle(p + Vector2(10, 18), 3.0, Color("#e3c37b"))
	for x in [-67, 48]:
		draw_rect(Rect2(p + Vector2(x, -34), Vector2(23, 26)), Color("#e6b76b"))
		draw_rect(Rect2(p + Vector2(x, -34), Vector2(23, 26)), Color("#4a3c30"), false, 3.0)
	draw_rect(Rect2(p + Vector2(-108, 55), Vector2(216, 26)), Color("#3c3028"))
	draw_string(ElderwoodType.DISPLAY, p + Vector2(-101, 73), str(b["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#f4dfb0"))

func _draw_tree(p: Vector2) -> void:
	var grove := WayfindingArt._texture("res://art/landmarks/pine_grove.png")
	if grove != null:
		var width := 68.0
		var height := width * grove.get_height() / grove.get_width()
		draw_texture_rect(grove, Rect2(p - Vector2(width * 0.5, height), Vector2(width, height)), false)

func _draw_lantern(p: Vector2) -> void:
	draw_line(p, p + Vector2(0, -70), Color("#3e332d"), 5.0)
	draw_circle(p + Vector2(0, -75), 19.0, Color(0.98, 0.68, 0.27, 0.16))
	draw_rect(Rect2(p + Vector2(-8, -84), Vector2(16, 18)), Color("#e5ac53"))
	draw_rect(Rect2(p + Vector2(-10, -86), Vector2(20, 22)), Color("#423b30"), false, 3.0)

func _draw_fountain(p: Vector2) -> void:
	draw_circle(p + Vector2(0, 8), 44.0, Color("#484f51"))
	draw_circle(p, 37.0, Color("#708e93"))
	draw_circle(p, 26.0, Color("#2f6b7c"))
	draw_circle(p, 8.0, Color("#c6b995"))
	draw_line(p + Vector2(0, -4), p + Vector2(0, -32), Color("#a5d8e6"), 3.0)
