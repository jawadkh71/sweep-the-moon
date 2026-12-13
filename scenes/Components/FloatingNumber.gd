extends Label

var motion: Tween

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 23)
	add_theme_color_override("font_outline_color", Color("#162235"))
	add_theme_constant_override("outline_size", 5)
	hide()

func show_amount(at: Vector2, amount: float, gold: bool) -> void:
	if motion:
		motion.kill()
	text = "+" + GameManager.fmt(amount, true)
	reset_size()
	position = at - Vector2(size.x * 0.5, 22)
	modulate = Color("#ffda91") if gold else Color("#fffbed")
	show()
	motion = create_tween().set_parallel(true)
	motion.tween_property(self, "position:y", position.y - 62, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	motion.tween_property(self, "modulate:a", 0.0, 0.7).set_delay(0.3)
	motion.chain().tween_callback(hide)
