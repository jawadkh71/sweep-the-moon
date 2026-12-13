extends PanelContainer

const U := preload("res://scenes/UI/HUD.gd")
var item: Dictionary
var bulk := false
var buy: Button
var level_text: Label
var detail: Label
var effect_text: Label
var affordable := false
var blink: Tween

func setup(data: Dictionary) -> void:
	item = data
	var content := U.column(4)
	add_child(content)
	var header := U.row()
	content.add_child(header)
	var symbols := {"manual": "↗", "collector": "⬡", "global": "✦"}
	var badge := U.bold(U.label(symbols[item.type], 20, U.GOLD))
	header.add_child(badge)
	var title := U.bold(U.label(item.name, 17))
	U.expand(title)
	header.add_child(title)
	level_text = U.label("", 12, U.MUTED)
	header.add_child(level_text)
	detail = U.note(item.description)
	content.add_child(detail)
	var footer := U.row()
	content.add_child(footer)
	effect_text = U.label("", 14, U.MINT)
	U.expand(effect_text)
	footer.add_child(effect_text)
	buy = U.button("", func(): GameManager.purchase(item.id, bulk))
	footer.add_child(buy)
	add_theme_stylebox_override("panel", U.box(U.PANEL, U.EDGE, 12, 10))
	refresh()

func refresh() -> void:
	var g := GameManager
	var lv := g.level(item.id)
	level_text.text = "LV %d / %d" % [lv, int(item.max_level)]
	match item.type:
		"manual": effect_text.text = "×%s  tap power" % str(item.effect.tap_multiplier)
		"global": effect_text.text = "×%s  all income" % str(item.effect.multiplier)
		"collector": effect_text.text = "+%s dust / sec" % g.fmt(item.effect.base_dps)
	var offer := g.quote(item, bulk)
	var can_buy: bool = offer.count > 0
	buy.disabled = not can_buy
	if lv >= int(item.max_level):
		buy.text = "Max level"
	elif not g.unlocked(item):
		buy.text = "🔒 Locked"
	else:
		buy.text = "%s  ·  %s" % ["Buy %d" % int(offer.count) if bulk and can_buy else "Buy", g.fmt(offer.cost)]
	detail.text = item.description if g.unlocked(item) else "Unlock at %s dust collected this run" % g.fmt(item.unlock_requirement)
	if can_buy != affordable:
		affordable = can_buy
		U.paint_button(buy, can_buy)
		if blink:
			blink.kill()
		self_modulate = Color.WHITE
		if can_buy and is_visible_in_tree():
			self_modulate = U.MINT
			blink = create_tween()
			blink.tween_property(self, "self_modulate", Color.WHITE, 0.55)
