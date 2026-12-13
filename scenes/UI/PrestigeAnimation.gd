extends Control

signal landed
const U := preload("res://scenes/UI/HUD.gd")
var time := 0.0
var destination: Dictionary
var stars := PackedVector2Array()
var caption: Label
var nameplate: Label
var live := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	var rng := RandomNumberGenerator.new()
	rng.seed = 29402
	for i in 76:
		stars.append(Vector2(rng.randf(), rng.randf()))
	caption = U.label("ARRIVING AT", 15, U.GOLD)
	nameplate = U.bold(U.label("", 48))
	for l in [caption, nameplate]:
		add_child(l)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.set_anchors_and_offsets_preset(PRESET_CENTER)
	visible = false

func launch() -> void:
	if live or not GameManager.can_prestige():
		return
	destination = GameManager.planet(1)
	time = 0
	live = true
	visible = true
	nameplate.text = str(destination.name).to_upper()
	place_labels()
	queue_redraw()

func place_labels() -> void:
	for l in [caption, nameplate]:
		l.anchor_left = 0
		l.anchor_right = 1
		l.offset_left = 0
		l.offset_right = 0
	caption.offset_top = -40
	nameplate.offset_top = -15
	var opacity := smoothstep(1.45, 2.05, time)
	caption.modulate.a = opacity
	nameplate.modulate.a = opacity

func _process(delta: float) -> void:
	if not live:
		return
	time += delta
	place_labels()
	queue_redraw()
	if time >= 3.1:
		live = false
		visible = false
		GameManager.prestige()
		landed.emit()

func _draw() -> void:
	if not live:
		return
	draw_rect(Rect2(Vector2.ZERO, size), U.INK.lerp(Color(destination.background_color), smoothstep(1.15, 2.1, time)))
	for star in stars:
		var p := Vector2(star.x * size.x, fposmod(star.y + time * time * 0.35, 1.0) * size.y)
		draw_line(p, p + Vector2.DOWN * (3 + 20 * sin(minf(time, 2.5))), Color("#b7d2d6"), 1.0)
	var origin := Vector2(size.x / 2.0, lerpf(size.y + 70, -100, pow(clampf(time / 1.9, 0, 1), 1.7)))
	draw_set_transform(origin)
	draw_colored_polygon(PackedVector2Array([Vector2(-15,24), Vector2(0,72 + 8*sin(time*28)), Vector2(15,24)]), U.GOLD)
	draw_colored_polygon(PackedVector2Array([Vector2(-24,33),Vector2(-15,-7),Vector2(0,-45),Vector2(15,-7),Vector2(24,33),Vector2(0,21)]), U.TEXT)
	draw_circle(Vector2(0,-3), 8, U.PANEL)
	draw_circle(Vector2(0,-3), 5, U.MINT)
