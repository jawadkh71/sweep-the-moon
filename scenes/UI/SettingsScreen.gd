extends VBoxContainer

signal mission_reset
const U := preload("res://scenes/UI/HUD.gd")
var toggles := {}
var reset_box := ConfirmationDialog.new()
var phrase := LineEdit.new()

func _ready() -> void:
	U.heading(self, "Settings")
	var body := U.scroll_body(self)
	for key in ["music", "sound", "notifications"]:
		var tile := U.panel(body)
		var line := U.row()
		tile.add_child(line)
		var title := U.bold(U.label(str(key).capitalize(), 17))
		U.expand(title)
		line.add_child(title)
		var b := U.button("", _toggle.bind(key))
		b.custom_minimum_size.x = 76
		line.add_child(b)
		toggles[key] = b
	var credits := U.panel(body)
	credits.add_child(U.bold(U.label("Sweep the Moon", 18, U.GOLD)))
	credits.add_child(U.note("Design & development · Lunar Operations\nBuilt with Godot Engine · Version 1.1.0"))
	body.add_child(U.button("Reset Save", _open_reset))
	add_child(reset_box)
	reset_box.title = "Reset this mission?"
	reset_box.ok_button_text = "Reset Save"
	var prompt := U.column()
	reset_box.add_child(prompt)
	prompt.add_child(U.note("All dust, tokens, upgrades and skins on this device will be erased. Type RESET to confirm."))
	phrase.placeholder_text = "RESET"
	phrase.custom_minimum_size.y = 46
	prompt.add_child(phrase)
	phrase.text_changed.connect(func(t): reset_box.get_ok_button().disabled = t != "RESET")
	reset_box.confirmed.connect(func():
		if SaveManager.reset_save(phrase.text):
			NotificationManager.cancel()
			AudioManager.sync_settings()
			mission_reset.emit())
	GameManager.dust_changed.connect(refresh)
	refresh()

func _open_reset() -> void:
	phrase.clear()
	reset_box.get_ok_button().disabled = true
	reset_box.popup_centered(Vector2i(328, 190))
	phrase.grab_focus()

func _toggle(key: String) -> void:
	var value := not bool(GameManager.settings[key])
	if key == "notifications":
		NotificationManager.set_enabled(value)
	else:
		GameManager.settings[key] = value
		AudioManager.sync_settings()
		GameManager.save_requested.emit()
	refresh()

func refresh() -> void:
	for key in toggles:
		toggles[key].text = "On" if GameManager.settings[key] else "Off"
