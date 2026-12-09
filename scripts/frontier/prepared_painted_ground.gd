extends Node2D
## Prebaked original-art ground layer; leaves the existing terrain/cache untouched.
const ROOT := "res://art/overhaul/environment/terrain/east_pinewood/"
var asset_root := ROOT
var clip_to_bounds := false
var grass: Texture2D
var atlases: Array[Texture2D] = []
var chunks: Array[Dictionary] = []
var bounds := Rect2()
var chunk_size := 512
var resolution := 256

func configure(routes: Array, root_path: String = ROOT, clip_ground: bool = false) -> bool:
    asset_root = root_path
    clip_to_bounds = clip_ground
    var manifest_path := asset_root + "ground.json"
    if not FileAccess.file_exists(manifest_path):
        return false
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
    if not parsed is Dictionary or int(parsed.get("schema", 0)) != 1:
        return false
    var baked_routes: Variant = parsed.get("routes", [])
    if not baked_routes is Array or baked_routes.size() != routes.size():
        return false
    for i in range(routes.size()):
        if baked_routes[i].size() != routes[i].size():
            return false
        for j in range(routes[i].size()):
            var p: Array = baked_routes[i][j]
            if p.size() != 2 or Vector2(float(p[0]), float(p[1])) != routes[i][j]:
                push_warning("East Pinewood ground bake does not match the current road layout.")
                return false
    var area: Array = parsed.get("bounds", [])
    if area.size() != 4:
        return false
    bounds = Rect2(float(area[0]), float(area[1]), float(area[2]), float(area[3]))
    chunk_size = int(parsed.get("chunk", 0))
    resolution = int(parsed.get("resolution", 0))
    if chunk_size <= 0 or resolution <= 0 or not bounds.has_area():
        return false
    # Explicit opt-in for byte-identical regional textures. Keep local manifests compatible.
    var grass_resource := str(parsed.get("shared_grass", ""))
    if grass_resource == ROOT + "grass.png" and ResourceLoader.exists(grass_resource):
        grass = load(grass_resource) as Texture2D
    else:
        grass = _load_texture(str(parsed.get("grass", "")))
    if grass == null:
        return false
    for filename in parsed.get("atlases", []):
        var atlas := _load_texture(str(filename))
        if atlas == null:
            return false
        atlases.append(atlas)
    for entry in parsed.get("chunks", []):
        var world: Array = entry.get("world", [])
        var uv: Array = entry.get("atlas", [])
        var page := int(entry.get("page", -1))
        if world.size() != 2 or uv.size() != 2 or page < 0 or page >= atlases.size():
            return false
        var source := Rect2(float(uv[0]), float(uv[1]), resolution, resolution)
        if not Rect2(Vector2.ZERO, atlases[page].get_size()).encloses(source):
            return false
        chunks.append({"world": Rect2(float(world[0]), float(world[1]), chunk_size, chunk_size), "source": source, "page": page})
    if chunks.is_empty():
        return false
    name = "PreparedPaintedGround"
    z_index = 2
    texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    return true

func _load_texture(filename: String) -> Texture2D:
    if filename.is_empty() or filename.get_file() != filename:
        return null
    var path := asset_root + filename
    if not ResourceLoader.exists(path):
        return null
    return load(path) as Texture2D

func _draw() -> void:
    if grass == null:
        return
    draw_texture_rect(grass, bounds, true)
    for entry in chunks:
        var page: int = entry["page"]
        # Keep world and atlas axes aligned. Fifth argument is transpose, sixth is clip_uv.
        var world: Rect2 = entry["world"]
        var source: Rect2 = entry["source"]
        if clip_to_bounds:
            var clipped := world.intersection(bounds)
            if not clipped.has_area():
                continue
            var ratio := source.size / world.size
            source = Rect2(source.position + (clipped.position - world.position) * ratio, clipped.size * ratio)
            world = clipped
        draw_texture_rect_region(atlases[page], world, source, Color.WHITE, false, true)
