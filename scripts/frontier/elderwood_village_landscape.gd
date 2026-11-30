extends RefCounted
## Authored landscape pockets, prepared offline from original Elderwood assets.
## No per-frame processing. Optional local pack, with all art checked before use.
const ROOT := "res://art/overhaul/environment/settlements/elderwood_village/landscape/"
const Collision := preload("res://scripts/world_collision.gd")
const FEET := Vector2(0, 16)

static func install(world: Node2D, trunks: Array[Vector2]) -> void:
    var path := ROOT + "landscape.json"
    if not FileAccess.file_exists(path):
        return
    var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not manifest is Dictionary or int(manifest.get("schema", 0)) != 1:
        return
    var prepared: Array[Dictionary] = []
    var textures: Dictionary = {}
    for item in manifest.get("props", []):
        var file := str(item.get("file", ""))
        var at: Array = item.get("position", [])
        var width := float(item.get("width", 0))
        var depth := float(item.get("depth", 0))
        if file.is_empty() or file.get_file() != file or at.size() != 2 or width <= 0 or width > 100 or depth <= 0 or depth > 25:
            return
        if not textures.has(file):
            if not ResourceLoader.exists(ROOT + file):
                return
            var tex := load(ROOT + file) as Texture2D
            if tex == null:
                return
            textures[file] = tex
        prepared.append({"texture": textures[file], "position": Vector2(float(at[0]), float(at[1])),
            "width": width, "depth": depth, "solid": bool(item.get("solid", false)),
            "kind": str(item.get("kind", "plant"))})
    var player := world.get_node_or_null("Player") as Node2D
    if player == null:
        return
    var protected_bounds: Array[Rect2] = []
    for child in world.get_children():
        if child.has_meta("solid_footprint"):
            var polygon: PackedVector2Array = child.get_meta("solid_footprint")
            if polygon.is_empty():
                continue
            var bounds := Rect2(polygon[0], Vector2.ZERO)
            for p in polygon:
                bounds = bounds.expand(p)
            protected_bounds.append(bounds.grow(22.0))
    var count := 0
    for entry in prepared:
        var at: Vector2 = entry["position"]
        var width: float = entry["width"]
        var depth: float = entry["depth"]
        var core := Rect2(at - Vector2(width * 0.45, depth), Vector2(width * 0.9, depth))
        var blocked := false
        for bounds in protected_bounds:
            if bounds.intersects(core):
                blocked = true
                break
        if blocked:
            continue
        for trunk in trunks:
            if core.grow(42.0).has_point(trunk):
                blocked = true
                break
        if blocked:
            continue
        var texture: Texture2D = entry["texture"]
        var factor := width / texture.get_width()
        var sprite := Sprite2D.new()
        sprite.name = "Garden_" + str(entry["kind"])
        sprite.texture = texture
        sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        sprite.scale = Vector2.ONE * factor
        sprite.position = at - FEET
        sprite.offset = Vector2(0, -texture.get_height() * 0.5) + FEET / factor
        sprite.z_index = player.z_index
        world.add_child(sprite, true)
        if entry["solid"]:
            Collision.box(world, "GardenFootprint", core)
        count += 1
    print("Elderwood garden decorations installed: %d/%d" % [count, prepared.size()])
