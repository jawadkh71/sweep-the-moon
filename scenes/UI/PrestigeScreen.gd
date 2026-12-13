extends VBoxContainer

signal launch_requested
const U := preload("res://scenes/UI/HUD.gd")
var stats: Label
var preview: Label
var target: Label
var route: Label
var bar: ProgressBar
var route_bar: ProgressBar
var depart: Button
var confirm := ConfirmationDialog.new()

func _ready() -> void:
	U.heading(self, "Prestige")
	var body := U.scroll_body(self)
	var summary := U.panel(body)
	summary.add_child(U.label("FLIGHT LOG", 12, U.GOLD))
	stats = U.note("")
	summary.add_child(stats)
	preview = U.bold(U.label("", 21, U.MINT))
	summary.add_child(preview)
	var flight := U.panel(body)
	route = U.bold(U.label("", 18))
	flight.add_child(route)
	route_bar = U.progress()
	flight.add_child(route_bar)
	flight.add_child(U.note("Moon  ·  Mars  ·  Jupiter  ·  Saturn  ·  Neptune  ·  Sun"))
	var goal := U.panel(body)
	target = U.note("")
	goal.add_child(target)
	bar = U.progress()
	goal.add_child(bar)
	goal.add_child(U.note("A departure resets dust and upgrades. Tokens, shards, skins and remaining boost time travel with you."))
	depart = U.button("Leave the Moon", _confirm, true)
	body.add_child(depart)
	add_child(confirm)
	confirm.title = "Depart this planet?"
	confirm.ok_button_text = "Launch"
	confirm.confirmed.connect(func():
		if GameManager.can_prestige():
			launch_requested.emit())
	GameManager.dust_changed.connect(refresh)
	refresh()

func _confirm() -> void:
	confirm.dialog_text = "Trade this run for %s permanent tokens? Dust and upgrades reset on arrival." % GameManager.fmt(GameManager.token_preview())
	confirm.popup_centered(Vector2i(328, 160))

func refresh() -> void:
	if not is_visible_in_tree():
		return
	var g := GameManager
	stats.text = "Prestige %d    ·    %s tokens banked\nPermanent income ×%s" % [g.prestige_count, g.fmt(g.prestige_tokens), String.num(g.token_multiplier(), 2) if g.token_multiplier() < 1000 else g.fmt(g.token_multiplier())]
	preview.text = "+%s tokens this run" % g.fmt(g.token_preview())
	var p := g.planet()
	var next := g.planet(1)
	route.text = "%s  →  %s" % [p.name, next.name] if p.id != next.id else "Sun  ·  All destinations unlocked"
	route_bar.max_value = g.planets.size() - 1
	route_bar.value = mini(g.prestige_count, g.planets.size() - 1)
	target.text = "Flight clearance granted by the restored array." if Expedition.done("dish") else "Restore the array, or collect %s / %s dust." % [g.fmt(g.dust_collected), g.fmt(g.balance.prestige_requirement)]
	bar.value = minf(100, 100 * g.dust_collected / float(g.balance.prestige_requirement))
	if Expedition.done("dish"): bar.value = 100
	depart.disabled = not g.can_prestige()
	depart.text = "Leave the " + p.name if p.id in ["moon", "sun"] else "Leave " + p.name
