extends Node2D
# Isolated visual benchmark; no gameplay, saves, physics or terrain generation.
const HUMAN = preload("res://art/characters/original/human.png")
const SWORD = preload("res://art/characters/original/human_sword_swing.png")
const CAST = preload("res://art/characters/original/human_cast.tres")
const BOSS = preload("res://art/characters/stonehaven/black_hand_weaver.tres")
@export_enum("Human", "Bonecaller") var subject: int = 0
var actors := Node2D.new()
var frames: SpriteFrames
var status := Label.new()
var count := 1
var mode := 0
var animated := true
var elapsed := 0.0
var samples: Array[float] = []
var contact_count := 0
var clips: Array[StringName] = []
func _ready() -> void:
	add_child(actors)
	frames = BOSS if subject == 1 else _human_frames()
	clips = [&"idle", &"walk", &"attack", &"hit", &"defeat"] if subject == 1 else [&"idle", &"attack", &"cast"]
	var hud := CanvasLayer.new()
	add_child(hud)
	var panel := VBoxContainer.new()
	panel.position = Vector2(20, 16)
	hud.add_child(panel)
	var heading := Label.new()
	heading.text = ("BONECALLER" if subject == 1 else "HUMAN") + "  |  ANIMATION LAB"
	heading.add_theme_font_size_override("font_size", 24)
	panel.add_child(heading)
	var controls := Label.new()
	controls.text = "1–5: clip   |   Space: freeze/play   |   +/-: population (1/25/100/250)   |   R: reset measurements"
	panel.add_child(controls)
	panel.add_child(status)
	_rebuild()
func _human_frames() -> SpriteFrames:
	var f := SpriteFrames.new()
	f.remove_animation(&"default")
	f.add_animation(&"idle")
	f.add_frame(&"idle", _sword_frame(3))
	f.add_animation(&"attack")
	f.set_animation_loop(&"attack", false)
	f.set_animation_speed(&"attack", 12.0)
	for i in range(4):
		f.add_frame(&"attack", _sword_frame(i))
	f.add_animation(&"cast")
	f.set_animation_loop(&"cast", false)
	f.set_animation_speed(&"cast", CAST.get_animation_speed(&"cast"))
	for i in range(CAST.get_frame_count(&"cast")):
		f.add_frame(&"cast", CAST.get_frame_texture(&"cast", i), CAST.get_frame_duration(&"cast", i))
	return f
func _sword_frame(i: int) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = SWORD
	t.region = Rect2(i * 112, 0, 112, 112)
	t.filter_clip = true
	return t
func _rebuild() -> void:
	for child in actors.get_children():
		actors.remove_child(child)
		child.queue_free()
	for i in range(count):
		var s := AnimatedSprite2D.new()
		s.sprite_frames = frames
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var columns := 20 if count > 100 else (10 if count > 25 else 5)
		var spacing := Vector2(58, 45) if count > 100 else (Vector2(112, 50) if count > 25 else Vector2(190, 100))
		s.position = Vector2(100, 180) + Vector2(i % columns, floori(float(i) / columns)) * spacing
		if count == 1:
			s.position = Vector2(640, 400)
		var factor := 1.0 if subject == 1 else 68.0 / 88.0
		if count == 1:
			factor *= 3.0
		s.scale = Vector2.ONE * factor
		actors.add_child(s)
		s.animation_finished.connect(_finished.bind(s))
		s.frame_changed.connect(_contact.bind(s))
		_play(s, true)
	_reset()
func _play(s: AnimatedSprite2D, stagger: bool = false) -> void:
	var clip := clips[mode]
	s.offset.y = -39.0 if subject == 1 or clip == &"cast" else -45.0
	s.play(clip)
	if stagger and frames.get_animation_loop(clip):
		s.set_frame_and_progress(s.get_index() % frames.get_frame_count(clip), 0.0)
	else:
		s.set_frame_and_progress(0, 0.0)
	if not animated:
		s.pause()
func _finished(s: AnimatedSprite2D) -> void:
	# Repeat one-shot clips for visual stress testing only.
	if animated:
		_play(s)
func _contact(s: AnimatedSprite2D) -> void:
	if animated and s.animation == &"attack" and s.frame == 2:
		contact_count += 1
func _reset() -> void:
	elapsed = 0.0
	samples.clear()
	contact_count = 0
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if k >= KEY_1 and k <= KEY_5 and k - KEY_1 < clips.size():
		mode = k - KEY_1
		for s in actors.get_children():
			_play(s)
		_reset()
	elif k == KEY_SPACE:
		animated = not animated
		for s in actors.get_children():
			if animated:
				s.play()
			else:
				s.pause()
		_reset()
	elif k in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		var sizes := [1, 25, 100, 250]
		var step := -1 if k in [KEY_MINUS, KEY_KP_SUBTRACT] else 1
		count = sizes[clampi(sizes.find(count) + step, 0, sizes.size() - 1)]
		_rebuild()
	elif k == KEY_R:
		_reset()
func _process(delta: float) -> void:
	elapsed += delta
	if samples.size() < 1800:
		samples.append(delta * 1000.0)
	if elapsed >= 0.5:
		var sorted := samples.duplicate()
		sorted.sort()
		var p95: float = sorted[clampi(ceili(sorted.size() * 0.95) - 1, 0, sorted.size() - 1)]
		status.text = "Clip: %s | Count: %d | %s | FPS: %d | p95 frame: %.2f ms | Samples: %d | Contacts: %d" % [clips[mode], count, "Playing" if animated else "Frozen", Engine.get_frames_per_second(), p95, samples.size(), contact_count]
		elapsed = 0.0
