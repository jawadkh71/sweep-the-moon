extends VBoxContainer

const U := preload("res://scenes/UI/HUD.gd")
const CARD := preload("res://scenes/UI/UpgradeCard.tscn")
var bulk := false
var cards := {}
var body: VBoxContainer
var one: Button
var maximum: Button

func _ready() -> void:
	var top := U.row()
	add_child(top)
	var title := U.bold(U.label("Upgrades", 28))
	U.expand(title)
	top.add_child(title)
	one = U.button("Buy 1", func(): set_mode(false))
	maximum = U.button("Buy Max", func(): set_mode(true))
	top.add_child(one)
	top.add_child(maximum)
	body = U.scroll_body(self)
	var sorted := GameManager.upgrades.duplicate()
	sorted.sort_custom(func(a, b): return a.base_cost < b.base_cost)
	for item in sorted:
		var card := CARD.instantiate()
		body.add_child(card)
		card.setup(item)
		cards[item.id] = card
	GameManager.dust_changed.connect(refresh)
	set_mode(false)

func set_mode(value: bool) -> void:
	bulk = value
	U.paint_button(one, not bulk)
	U.paint_button(maximum, bulk)
	for card in cards.values():
		card.bulk = bulk
		card.refresh()

func refresh() -> void:
	if is_visible_in_tree():
		for card in cards.values():
			card.refresh()

func reveal(id: String) -> void:
	var scroll := body.get_parent() as ScrollContainer
	scroll.ensure_control_visible(cards[id])
