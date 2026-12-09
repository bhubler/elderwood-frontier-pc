extends SceneTree
## Run with Godot --headless --path . --script res://tests/scenery_occlusion_test.gd
const Occlusion := preload("res://scripts/frontier/scenery_occlusion.gd")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var world := Node2D.new()
    root.add_child(world)
    var field := Occlusion.new()
    var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
    image.fill(Color.WHITE)
    var tex := ImageTexture.create_from_image(image)
    var actor := Node2D.new()
    actor.z_index = 10
    world.add_child(actor)
    var sprite := Sprite2D.new()
    sprite.texture = tex
    actor.add_child(sprite)
    var tree := Sprite2D.new()
    tree.texture = tex
    tree.position = Vector2(0, 8)
    tree.z_index = 10
    world.add_child(tree)
    field.register_sprite(tree)
    var ok := field.obscures(sprite, actor)
    if not ok:
        push_error("Expected foreground coverage")
    var probe := Rect2(-15, -25, 30, 50)
    if not field.player_covering_sprites(actor, probe).has(tree):
        push_error("Expected player tree fade coverage")
        ok = false
    tree.self_modulate.a = 0.18
    if not field.player_covering_sprites(actor, probe).has(tree):
        push_error("Faded tree must remain in the player query")
        ok = false
    if field.obscures(sprite, actor):
        push_error("Faded tree should not produce an enemy silhouette")
        ok = false
    tree.self_modulate.a = 1.0
    tree.hide()
    if not field.player_covering_sprites(actor, probe).is_empty():
        push_error("Hidden tree must not cover the player")
        ok = false
    if field.obscures(sprite, actor):
        push_error("Hidden scenery must not cover")
        ok = false
    tree.show()
    tree.z_index = 9
    if field.obscures(sprite, actor):
        push_error("Background scenery must not cover")
        ok = false
    tree.z_index = 10
    field.unregister_sprite(tree)
    tree.position.y = -8
    field.register_sprite(tree)
    if field.obscures(sprite, actor):
        push_error("Same-layer scenery behind actor must not cover")
        ok = false
    field.unregister_sprite(tree)
    tree.position.y = 8
    var transparent := Image.create(64, 64, false, Image.FORMAT_RGBA8)
    transparent.fill(Color(1, 1, 1, 0))
    tree.texture = ImageTexture.create_from_image(transparent)
    field.register_sprite(tree)
    if field.obscures(sprite, actor):
        push_error("Transparent scenery pixels must not cover")
        ok = false
    field.clear()
    tree.texture = tex
    field.register_sprite(tree)
    field.unregister_sprite(tree)
    if field.obscures(sprite, actor):
        push_error("Released scenery must not cover")
        ok = false
    if ok:
        print("Scenery occlusion geometry/alpha checks passed.")
    world.queue_free()
    quit(0 if ok else 1)
