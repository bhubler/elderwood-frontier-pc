extends Node2D
## Offline baked tree shadows. One retained draw list per woodland chunk.
const ROOT := "res://art/overhaul/environment/lighting/pinewood/"
const PHASES := ["day", "evening", "night"]
var library: Dictionary = {}
var phase := "day"
var stamps: Array[Dictionary] = []

static func load_library(trees: Array[Dictionary]) -> Dictionary:
    var path := ROOT + "shadows.json"
    if not FileAccess.file_exists(path):
        return {}
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not parsed is Dictionary or int(parsed.get("schema", 0)) != 1:
        return {}
    var result: Dictionary = {}
    for mode in PHASES:
        var data: Dictionary = parsed.get("phases", {}).get(mode, {})
        var filename := str(data.get("atlas", ""))
        if filename.is_empty() or filename.get_file() != filename or not ResourceLoader.exists(ROOT + filename):
            return {}
        var texture := load(ROOT + filename) as Texture2D
        var rgb: Array = data.get("ambient", [])
        if texture == null or rgb.size() != 3:
            return {}
        var rects: Dictionary = {}
        for tree in trees:
            var file := str(tree["file"])
            var item: Dictionary = data.get("trees", {}).get(file, {})
            var src: Array = item.get("rect", [])
            var dst: Array = item.get("world", [])
            if src.size() != 4 or dst.size() != 4:
                return {}
            var source := Rect2(float(src[0]), float(src[1]), float(src[2]), float(src[3]))
            var world := Rect2(float(dst[0]), float(dst[1]), float(dst[2]), float(dst[3]))
            if not source.has_area() or not world.has_area() or not Rect2(Vector2.ZERO, texture.get_size()).encloses(source):
                return {}
            rects[file] = {"source": source, "world": world}
        result[mode] = {"texture": texture, "rects": rects,
            "ambient": Color(float(rgb[0]), float(rgb[1]), float(rgb[2]))}
    return result

func configure(data: Dictionary, initial_phase: String) -> void:
    library = data
    phase = initial_phase
    name = "StaticTreeShadows"
    z_index = -4
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func add_tree(filename: String, anchor: Vector2) -> void:
    stamps.append({"file": filename, "anchor": anchor})
    queue_redraw()

func set_phase(value: String) -> void:
    if phase != value:
        phase = value
        queue_redraw()

func _draw() -> void:
    if not library.has(phase):
        return
    var data: Dictionary = library[phase]
    var texture: Texture2D = data["texture"]
    for stamp in stamps:
        var item: Dictionary = data["rects"][stamp["file"]]
        var target: Rect2 = item["world"]
        var anchor: Vector2 = stamp["anchor"]
        target.position += anchor
        draw_texture_rect_region(texture, target, item["source"], Color.WHITE, false, true)
