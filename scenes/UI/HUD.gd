extends PanelContainer

const INK := Color("#0c1625")
const PANEL := Color("#18283b")
const CARD := Color("#203448")
const EDGE := Color("#34495a")
const TEXT := Color("#f4f3e8")
const MUTED := Color("#afc2cc")
const MINT := Color("#8de9cb")
const GOLD := Color("#ffc477")
const DARK := Color("#102a27")
var amount: Label
var rate: Label
var shard: Label
var boost: Label

static func box(fill: Color, border := Color.TRANSPARENT, radius := 10, pad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1 if border.a > 0 else 0)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s

static func label(words: String, px := 16, tint := TEXT) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", tint)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func bold(l: Label) -> Label:
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 0.65
	l.add_theme_font_override("font", f)
	return l

static func note(words: String) -> Label:
	var l := label(words, 14, MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(words: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size.y = 46
	b.add_theme_font_size_override("font_size", 15)
	paint_button(b, primary)
	b.pressed.connect(func():
		AudioManager.play("button_click")
		action.call())
	return b

static func paint_button(b: Button, primary: bool) -> void:
	var fill := MINT if primary else CARD
	var fg := DARK if primary else TEXT
	b.add_theme_stylebox_override("normal", box(fill, EDGE if not primary else fill, 9, 8))
	b.add_theme_stylebox_override("hover", box(fill.lightened(0.1), EDGE, 9, 8))
	b.add_theme_stylebox_override("pressed", box(fill.darkened(0.15), MINT, 9, 8))
	b.add_theme_stylebox_override("disabled", box(Color("#293541"), Color.TRANSPARENT, 9, 8))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state, fg)
	b.add_theme_color_override("font_disabled_color", Color("#a6b0ba"))

static func expand(node: Control) -> void:
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func row(gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	return h

static func column(gap := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v

static func heading(host: Control, title: String) -> void:
	host.add_child(bold(label(title, 28)))

static func scroll_body(host: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.add_child(scroll)
	var content := column(8)
	expand(content)
	scroll.add_child(content)
	return content

static func panel(host: Control, tint := PANEL) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(tint, EDGE, 12, 12))
	host.add_child(p)
	var content := column(4)
	p.add_child(content)
	return content

static func progress() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 7
	bar.add_theme_stylebox_override("background", box(CARD, Color.TRANSPARENT, 4, 0))
	bar.add_theme_stylebox_override("fill", box(MINT, Color.TRANSPARENT, 4, 0))
	return bar

func _ready() -> void:
	add_theme_stylebox_override("panel", box(INK, Color.TRANSPARENT, 0, 0))
	var col:=column(1)
	add_child(col)
	var mast:=row()
	col.add_child(mast)
	var brand:=bold(label("SWEEP THE MOON",24))
	expand(brand)
	mast.add_child(brand)
	shard=bold(label("",14,GOLD))
	mast.add_child(shard)
	var line:=row(7)
	col.add_child(line)
	amount=bold(label("",14,MINT))
	line.add_child(amount)
	rate=label("",12,MUTED)
	expand(rate)
	line.add_child(rate)
	boost=bold(label("",12,GOLD))
	line.add_child(boost)
	GameManager.dust_changed.connect(refresh)
	refresh()

func refresh() -> void:
	var g:=GameManager
	amount.text="%s dust" % g.fmt(g.moon_dust)
	rate.text="·  %s/s   ·  %s/sweep" % [g.fmt(g.dust_per_second*g.boost_factor(),true),g.fmt(g.dust_per_tap*g.boost_factor(),true)]
	shard.text="◇  %s" % g.fmt(g.star_shards)
	shard.tooltip_text="%d Star Shards" % g.star_shards
	boost.visible=g.boost_active
	var remain:=ceili(g.boost_timer)
	boost.text="2×  %02d:%02d" % [floori(remain/60.0),remain%60]
