extends Node2D
## Offline-baked Stonehaven surface. The original terrain retains navigation,
## collision and exterior backing. This layer belongs to the cached city terrain.
const GroundManifest := preload("res://scripts/frontier/prepared_ground_manifest.gd")
const ROOT := "res://art/overhaul/environment/terrain/stonehaven/"
var surface: Texture2D
var bounds := Rect2()

func configure(routes: Array) -> bool:
    var manifest := ROOT + "surface.json"
    if not FileAccess.file_exists(manifest):
        return false
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest))
    if not data is Dictionary or int(data.get("schema", 0)) != 1:
        return false
    if not GroundManifest.routes_match(data.get("routes", []), routes, "Stonehaven surface does not match the city road layout."):
        return false
    var area: Variant = data.get("bounds", [])
    if not area is Array or area.size() != 4:
        return false
    bounds = Rect2(float(area[0]), float(area[1]), float(area[2]), float(area[3]))
    if bounds != Rect2(-900, -550, 1800, 1100):
        return false
    var filename := str(data.get("texture", ""))
    if filename != "stonehaven_surface.png" or not ResourceLoader.exists(ROOT + filename):
        return false
    surface = load(ROOT + filename) as Texture2D
    if surface == null or surface.get_size() != bounds.size:
        return false
    name = "PreparedStonehavenSurface"
    z_index = 2
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    return true

func _draw() -> void:
    if surface != null:
        draw_texture_rect(surface, bounds, false)
