extends VBoxContainer

const U := preload("res://scenes/UI/HUD.gd")
var kind := "broom"
var broom: Button
var suit: Button
var shards: Button
var boost: Button
var ad_status: Label
var entries := {}

func _ready() -> void:
	U.heading(self, "Equipment shop")
	var body := U.scroll_body(self)
	var offer := U.panel(body)
	shards = U.button("Watch Ad for 50 Star Shards", func(): AdManager.request_reward("shards"))
	boost = U.button("Watch Ad for 2× income · 30 min", func(): AdManager.request_reward("boost"))
	offer.add_child(shards)
	offer.add_child(boost)
	ad_status = U.note("")
	offer.add_child(ad_status)
	var tabs := U.row()
	body.add_child(tabs)
	broom = U.button("Broom Skins", func(): select("broom"))
	suit = U.button("Suit Skins", func(): select("suit"))
	for tab in [broom, suit]:
		U.expand(tab)
		tabs.add_child(tab)
	for item in GameManager.shop_items:
		var tile := U.panel(body)
		var line := U.row()
		tile.add_child(line)
		var swatch := Panel.new()
		swatch.custom_minimum_size = Vector2(28, 28)
		swatch.size_flags_vertical = SIZE_SHRINK_CENTER
		swatch.add_theme_stylebox_override("panel", U.box(Color(item.color), U.EDGE, 8, 0))
		line.add_child(swatch)
		var description := U.column(0)
		U.expand(description)
		line.add_child(description)
		description.add_child(U.bold(U.label(item.name, 16)))
		var owned_price := U.label("Included" if item.cost == 0 else "%d shards" % int(item.cost), 12, U.MUTED)
		description.add_child(owned_price)
		var action := U.button("", GameManager.equip.bind(item.id))
		line.add_child(action)
		entries[item.id] = {"tile": tile.get_parent(), "action": action, "owned_price": owned_price}
	# TODO: Connect a Godot IAP plugin, store product IDs and verified receipt handling before enabling.
	var store := U.button("Star Shard pack · Store unavailable", func(): pass)
	store.disabled = true
	body.add_child(store)
	AdManager.availability_changed.connect(refresh)
	GameManager.appearance_changed.connect(refresh)
	GameManager.dust_changed.connect(refresh)
	select(kind)

func select(value: String) -> void:
	kind = value
	U.paint_button(broom, kind == "broom")
	U.paint_button(suit, kind == "suit")
	refresh()

func refresh() -> void:
	if not is_visible_in_tree():
		return
	shards.disabled = not AdManager.reward_ready()
	boost.disabled = shards.disabled or GameManager.boost_active
	ad_status.text = "Earn 5 shards every 100 sweeps." if AdManager.reward_ready() else "Ads unavailable. Earn 5 shards every 100 sweeps."
	for item in GameManager.shop_items:
		var tile: PanelContainer = entries[item.id].tile
		tile.visible = item.type == kind
		var action: Button = entries[item.id].action
		var active: bool = GameManager.active_skin[item.type] == item.id
		var owned: bool = item.id in GameManager.owned
		entries[item.id].owned_price.visible = owned
		var mode := 2 if active else (1 if owned else 0)
		action.text = ["◇ %d" % int(item.cost), "✓ Equip", "✓ Active"][mode]
		action.disabled = active or (not owned and GameManager.star_shards < int(item.cost))
		if tile.get_meta("active", -1) != int(active):
			tile.set_meta("active", int(active))
			tile.add_theme_stylebox_override("panel", U.box(U.PANEL, U.MINT if active else U.EDGE, 12, 10))
