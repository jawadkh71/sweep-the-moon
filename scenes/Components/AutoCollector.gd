extends Control

const U := preload("res://scenes/UI/HUD.gd")
var item: Dictionary
var model := 0
var t := 0.0

func configure(data: Dictionary, index: int) -> void:
	item = data
	model = index
	t = 1.4 * index
	tooltip_text = item.name
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	refresh()

func _ready() -> void:
	GameManager.upgrade_purchased.connect(func(_id, _qty): refresh())
	GameManager.prestige_completed.connect(refresh)

func refresh() -> void:
	visible = not item.is_empty() and GameManager.level(item.id) > 0
	set_process(visible)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		GameManager.notice.emit("%s  ·  LV %d" % [item.name, GameManager.level(item.id)])
		accept_event()

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _draw() -> void:
	var phase := sin(t * 2.4)
	draw_set_transform(size * 0.5 + Vector2(phase * 4, absf(phase) * -2))
	var pal := [Color("#a2efd7"), Color("#ffc481"), Color("#a6c8ff"), Color("#dfacf4"), Color("#f59b92")]
	var color: Color = pal[model]
	for i in 3:
		var x := 14 + fposmod(i * 5.0 - t * 12, 14)
		draw_circle(Vector2(x, 7 - i * 2), 1.4, U.GOLD)
	match model:
		0:
			draw_line(Vector2(-7,-5),Vector2(-10,-17),color,4,true)
			draw_line(Vector2(-3,-6),Vector2(0,-17),color,4,true)
			draw_circle(Vector2.ZERO,10,U.INK)
			draw_circle(Vector2.ZERO,8,color)
		1:
			draw_rect(Rect2(-12,-8,20,15),color)
			draw_line(Vector2(4,0),Vector2(17,8),U.INK,5,true)
		2:
			draw_line(Vector2(-7,-4),Vector2(-6,-15),U.INK,2)
			draw_circle(Vector2(-6,-15),3,color)
			draw_rect(Rect2(-17,-6,32,13),color)
		3:
			draw_line(Vector2(-20,0),Vector2(20,0),U.INK,4)
			draw_rect(Rect2(-21,-5,13,9),color)
			draw_rect(Rect2(9,-5,13,9),color)
			draw_circle(Vector2.ZERO,7,U.TEXT)
		4:
			draw_colored_polygon(PackedVector2Array([Vector2(-15,-9),Vector2(15,-9),Vector2(4,8),Vector2(-4,8)]), color)
			draw_arc(Vector2(0,-10),12,0,TAU,24,U.TEXT,2,true)
	if model <= 2:
		for x in [-7, 7]:
			draw_circle(Vector2(x,8),4,U.INK)
		draw_circle(Vector2(4,-2),2,U.INK)
