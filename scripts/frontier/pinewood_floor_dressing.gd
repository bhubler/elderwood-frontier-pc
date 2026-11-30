extends Node2D
## Lightweight, deterministic floor dressing for the existing woodland chunks.
## Source artwork is packed offline; no texture creation or image reads during play.
const Layout := preload("res://scripts/frontier/overworld_layout.gd")
const ForestLayout := preload("res://scripts/forest_layout.gd")
const WorldCollision := preload("res://scripts/world_collision.gd")
const Ruins := preload("res://scripts/frontier/awakening_ruins.gd")
const ROOT := "res://art/overhaul/environment/vegetation/forest_floor/"
const CHUNK := 880
const ROAD_CLEARANCE := 80.0
const LANDMARKS := [Layout.FOREST_WEST, Layout.CARAVAN, Layout.WATCH, Layout.CRYPT, Layout.CABIN, Layout.SHRINE, Ruins.ENTRANCE]
const WIDTHS := {
    "grass": Vector2(20, 38), "tall_grass": Vector2(38, 60),
    "fern": Vector2(42, 75), "plant": Vector2(30, 55),
    "shrub": Vector2(65, 105), "litter": Vector2(32, 58),
    "mushroom": Vector2(20, 37), "stone": Vector2(36, 65),
    "rock": Vector2(95, 145), "root": Vector2(45, 78),
    "branch": Vector2(45, 78), "stump": Vector2(52, 82),
    "log": Vector2(100, 150),
}
const SOLID := ["rock", "stump", "log"]
const SORTED := ["fern", "tall_grass", "shrub", "rock", "stump", "log"]
var atlas: Texture2D
var marks: Array[Dictionary] = []
var occupied: Array[Vector3] = []
var tree_bases: Array = []
var library: Dictionary = {}
var routes: Array = []
var rng := RandomNumberGenerator.new()
var owner_chunk: Node2D
var attach_sorted: Callable
# Optional profile for the smaller original Pinewood corridor.
var region_bounds := Layout.FOREST.grow(-100)
var region_routes: Array = Layout.FOREST_ROADS
var protected_points: Array = LANDMARKS
var protected_rects: Array[Rect2] = [Rect2(Layout.CARAVAN + Vector2(-400, 20), Vector2(850, 440))]
var landmark_clearance := 240.0
var allow_solids := true

static func load_library() -> Dictionary:
    var path := ROOT + "floor.json"
    if not FileAccess.file_exists(path) or not ResourceLoader.exists(ROOT + "floor_atlas.png"):
        return {}
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not data is Dictionary or int(data.get("schema", 0)) != 1:
        return {}
    var texture := load(ROOT + "floor_atlas.png") as Texture2D
    if texture == null:
        return {}
    var groups: Dictionary = {}
    for entry in data.get("assets", []):
        var coords: Array = entry.get("rect", [])
        var kind := str(entry.get("kind", ""))
        if coords.size() != 4 or not WIDTHS.has(kind):
            return {}
        var region := Rect2(float(coords[0]), float(coords[1]), float(coords[2]), float(coords[3]))
        if not region.has_area() or not Rect2(Vector2.ZERO, texture.get_size()).encloses(region):
            return {}
        if not groups.has(kind):
            groups[kind] = []
        groups[kind].append({"region": region, "name": str(entry.get("name", ""))})
    for kind in WIDTHS:
        if not groups.has(kind):
            return {}
    var period: Array = data.get("grass_period", [])
    var origin: Array = data.get("grass_origin", [])
    var grid := int(data.get("soil_grid", 0))
    var mask: Array = data.get("soil_mask", [])
    if period.size() != 2 or origin.size() != 2 or grid <= 0 or mask.size() != grid * grid:
        return {}
    if float(period[0]) <= 0 or float(period[1]) <= 0:
        return {}
    return {"atlas": texture, "groups": groups, "period": Vector2(period[0], period[1]),
        "origin": Vector2(origin[0], origin[1]), "grid": grid, "mask": mask}

func populate(chunk: Node2D, key: Vector2i, bases: Array, assets: Dictionary, sorted_callback: Callable) -> void:
    owner_chunk = chunk
    tree_bases = bases
    library = assets
    atlas = library["atlas"]
    attach_sorted = sorted_callback
    name = "ForestFloor"
    z_index = -2
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    rng.seed = hash(key) + 481927
    routes = ForestLayout.routes_near_bounds(region_routes,
        Rect2(chunk.position, Vector2.ONE * CHUNK), 300.0)
    # A bounded independent random stream leaves the approved tree RNG untouched.
    # Vary density per grove, with some naturally quiet tree bases.
    for base in tree_bases:
        if rng.randf() < 0.22:
            continue
        var center: Vector2 = base["center"]
        var radius: float = base["radius"]
        var species: String = base["file"]
        _near("litter", center, radius, species)
        _near("grass", center, radius, species)
        if rng.randf() < 0.72:
            _near("fern", center, radius, species)
        if rng.randf() < 0.55:
            _near("plant", center, radius, species)
        if rng.randf() < 0.42:
            _near("mushroom", center, radius, species)
        if rng.randf() < 0.36:
            _near("tall_grass", center, radius, species)
        if rng.randf() < 0.24:
            _near("shrub", center, radius, species)
        if radius >= 40.0 and rng.randf() < 0.26:
            _near("root", center, radius, species)
        if rng.randf() < 0.16:
            _near("branch", center, radius, species)
    # Soil-aware pebbles, with no artificial ground recoloring.
    for i in range(3):
        _scatter("stone", 16)
    # At most two solid props in a chunk, away from roads, landmarks, and
    # chunk edges (so unbuilt neighboring tree colliders cannot overlap).
    if allow_solids:
        if rng.randf() < 0.68:
            _scatter(["rock", "log", "stump"][rng.randi_range(0, 2)], 20)
        if rng.randf() < 0.22:
            _scatter("rock", 16)
    queue_redraw()

func _near(kind: String, center: Vector2, radius: float, species: String) -> void:
    for i in range(7):
        var angle := rng.randf_range(0, TAU)
        var distance := radius + rng.randf_range(22, 100)
        var pos := center + Vector2(cos(angle), sin(angle) * 0.82) * distance
        if _try_place(kind, pos, species):
            return

func _scatter(kind: String, attempts: int) -> void:
    for i in range(attempts):
        var margin := 165.0 if kind in SOLID else 35.0
        var pos := Vector2(rng.randf_range(margin, CHUNK - margin), rng.randf_range(margin, CHUNK - margin))
        if _try_place(kind, pos, ""):
            return

func _soil_at(world: Vector2) -> bool:
    var origin: Vector2 = library["origin"]
    var period: Vector2 = library["period"]
    var grid: int = library["grid"]
    var uv := (world - origin) / period
    var x := mini(grid - 1, floori(fposmod(uv.x, 1.0) * grid))
    var y := mini(grid - 1, floori(fposmod(uv.y, 1.0) * grid))
    return int(library["mask"][y * grid + x]) == 1

func _try_place(kind: String, pos: Vector2, species: String) -> bool:
    var range_width: Vector2 = WIDTHS[kind]
    var width := rng.randf_range(range_width.x, range_width.y)
    var choices: Array = library["groups"][kind]
    var item: Dictionary = choices[rng.randi_range(0, choices.size() - 1)]
    if kind == "litter":
        for candidate in choices:
            var name_lower := str(candidate["name"]).to_lower()
            if ("pine" in species and "pineneedles" in name_lower) or ("oak" in species and "oakleaves" in name_lower):
                item = candidate
                break
    var source: Rect2 = item["region"]
    var height := width * source.size.y / source.size.x
    var solid := kind in SOLID
    var margin := 165.0 if solid else maxf(width * 0.5 + 8.0, height + 8.0)
    if not Rect2(Vector2.ONE * margin, Vector2.ONE * (CHUNK - 2.0 * margin)).has_point(pos):
        return false
    var world := owner_chunk.position + pos
    if not region_bounds.has_point(world):
        return false
    var visual_radius := maxf(width * 0.5, height)
    if ForestLayout.near_route(world, routes, ROAD_CLEARANCE + visual_radius):
        return false
    for landmark in protected_points:
        if world.distance_to(landmark) < landmark_clearance + visual_radius:
            return false
    for protected in protected_rects:
        if protected.grow(visual_radius).has_point(world):
            return false
    var radius := width * (0.38 if solid else 0.20)
    for base in tree_bases:
        var tree_center: Vector2 = base["center"]
        var tree_radius: float = base["radius"]
        if pos.distance_to(tree_center) < radius + tree_radius + (28.0 if solid else 4.0):
            return false
    for previous in occupied:
        if pos.distance_to(Vector2(previous.x, previous.y)) < radius + previous.z + (28.0 if solid else 6.0):
            return false
    if kind == "stone":
        var hits := 0
        for offset in [Vector2.ZERO, Vector2(-width * 0.25, 0), Vector2(width * 0.25, 0)]:
            if _soil_at(world + offset):
                hits += 1
        if hits < 2:
            return false
    occupied.append(Vector3(pos.x, pos.y, radius + (24.0 if solid else 0.0)))
    if kind in SORTED:
        var sprite := Sprite2D.new()
        sprite.name = "Floor_" + kind
        var sub := AtlasTexture.new()
        sub.atlas = atlas
        sub.region = source
        sub.filter_clip = true
        sprite.texture = sub
        var factor := width / source.size.x
        sprite.scale = Vector2.ONE * factor
        # Ground anchor is the front edge of the visible prop.
        # Match the player feet offset used by the existing woodland Y-sort.
        sprite.offset = Vector2(0, -source.size.y * 0.5 + 16.0 / factor)
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        attach_sorted.call(owner_chunk, sprite, pos - Vector2(0, 16))
    else:
        marks.append({"rect": Rect2(pos - Vector2(width * 0.5, height), Vector2(width, height)), "source": source})
    if solid:
        # Conservative ground-plane solid core; foliage/root tips remain passable.
        var core := Vector2(width * 0.64, clampf(height * 0.40, 12.0, 42.0))
        WorldCollision.box(owner_chunk, "Floor_" + kind, Rect2(pos - Vector2(core.x * 0.5, core.y), core))
    return true

func _draw() -> void:
    if atlas == null:
        return
    for entry in marks:
        draw_texture_rect_region(atlas, entry["rect"], entry["source"], Color.WHITE, false, true)
