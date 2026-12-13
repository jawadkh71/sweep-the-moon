extends Control

const U:=preload("res://scenes/UI/HUD.gd")
const FIELD:=preload("res://scenes/Field/Traverse.gd")
const CHART:=preload("res://scenes/Field/Atlas.gd")
const CONSOLE:=preload("res://scenes/Field/StationConsole.gd")
const GUIDE:=preload("res://scenes/UI/Tutorial.tscn")
const HUD:=preload("res://scenes/UI/HUD.tscn")
const FLIGHT:=preload("res://scenes/UI/PrestigeAnimation.tscn")
const PAGES:={"Tools":preload("res://scenes/UI/UpgradeScreen.tscn"),"Rigs":preload("res://scenes/UI/RigBay.tscn"),"Suits":preload("res://scenes/UI/ShopScreen.tscn"),"Orbit":preload("res://scenes/UI/PrestigeScreen.tscn"),"Settings":preload("res://scenes/UI/SettingsScreen.tscn")}
var safe:=MarginContainer.new()
var stack:=U.column(6)
var stage:=Control.new()
var field:=FIELD.new()
var atlas:=CHART.new()
var console:=CONSOLE.new()
var guide=GUIDE.instantiate()
var flight=FLIGHT.instantiate()
var workshop:=U.column(6)
var page_host:=Control.new()
var pages:={}
var subnav:={}
var tabs:={}
var page:="Tools"
var active:="Field"
var actions:=U.row(6)
var scan:Button
var context:Button
var glide_btn:Button
var location_tag:Label
var metric:Label
var strip:=U.row(6)
var comms:=PanelContainer.new()
var comm_title:Label
var comm_body:Label
var comm_art:=Control.new()
var comm_choices:HBoxContainer
var toast:=Label.new()
var toast_tween:Tween
var haptic_until:=0

func _ready() -> void:
	var bg:=ColorRect.new()
	bg.color=U.INK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(safe)
	safe.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	safe.add_child(stack)
	stack.add_child(HUD.instantiate())
	stage.clip_contents=true
	stage.size_flags_vertical=SIZE_EXPAND_FILL
	stack.add_child(stage)
	for node in [field,atlas,workshop,console]:
		stage.add_child(node)
		node.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_create_workshop()
	_make_instruments()
	stack.add_child(guide)
	stack.add_child(actions)
	scan=U.button("Pulse scan",field.do_scan)
	glide_btn=U.button("Glide",field.glide)
	context=U.button("Set course",interact,true)
	for b in [scan,glide_btn,context]:
		actions.add_child(b)
		U.expand(b)
	stack.add_child(strip)
	for key in ["Field","Atlas","Workshop"]:
		var b:=U.button(key,set_view.bind(key))
		U.expand(b)
		strip.add_child(b)
		tabs[key]=b
	_make_comms()
	add_child(flight)
	flight.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	flight.landed.connect(func(): set_view("Field"))
	add_child(toast)
	toast.mouse_filter=MOUSE_FILTER_IGNORE
	toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	toast.add_theme_stylebox_override("normal",U.box(U.INK,U.MINT,8,8))
	toast.add_theme_font_size_override("font_size",15)
	toast.hide()
	Expedition.transmission.connect(show_comms)
	Expedition.changed.connect(refresh)
	GameManager.prestige_completed.connect(func(): field.rebuild(); set_view("Field"))
	GameManager.notice.connect(show_notice)
	field.context_changed.connect(refresh)
	console.dismissed.connect(func(): set_view("Field"))
	console.finished.connect(func(): set_view("Field"))
	atlas.course.connect(travel)
	resized.connect(apply_safe)
	apply_safe()
	set_view("Field")
	if SaveManager.warning!="": show_notice(SaveManager.warning)
	elif GameManager.offline_earned>=1: show_notice("Collectors recovered %s dust" % GameManager.fmt(GameManager.offline_earned))

func _create_workshop() -> void:
	var row:=U.row(4)
	workshop.add_child(row)
	for key in PAGES:
		var b:=U.button(key,select_page.bind(key))
		U.expand(b)
		row.add_child(b)
		subnav[key]=b
	page_host.size_flags_vertical=SIZE_EXPAND_FILL
	workshop.add_child(page_host)
	for key in PAGES:
		var p:Control=PAGES[key].instantiate()
		page_host.add_child(p)
		p.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		pages[key]=p
	pages.Orbit.launch_requested.connect(func(): set_view("Field"); field.halt(); field.set_process(false); flight.launch())
	pages.Settings.mission_reset.connect(func(): field.rebuild(); set_view("Field"); show_notice("New expedition started"))

func _make_instruments() -> void:
	var plate:=PanelContainer.new()
	plate.mouse_filter=MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel",U.box(Color(0.035,0.066,0.10,0.88),Color.TRANSPARENT,5,6))
	field.add_child(plate)
	plate.position=Vector2(9,8)
	location_tag=U.bold(U.label("",11,U.GOLD))
	plate.add_child(location_tag)
	metric=U.bold(U.label("",12,U.TEXT))
	metric.mouse_filter=MOUSE_FILTER_IGNORE
	metric.add_theme_color_override("font_outline_color",U.INK)
	metric.add_theme_constant_override("outline_size",5)
	field.add_child(metric)
	metric.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	metric.offset_left=10
	metric.offset_top=-28

func _make_comms() -> void:
	stage.add_child(comms)
	comms.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	comms.add_theme_stylebox_override("panel",U.box(Color("#132434"),U.EDGE,12,18))
	var body:=U.scroll_body(comms)
	var space:=Control.new()
	space.custom_minimum_size.y=12
	body.add_child(space)
	body.add_child(U.bold(U.label("MERIDIAN   /   RECEIVED TRANSMISSION",12,U.GOLD)))
	comm_title=U.bold(U.label("",29))
	comm_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(comm_title)
	comm_art.custom_minimum_size.y=156
	comm_art.clip_contents=true
	comm_art.mouse_filter=MOUSE_FILTER_IGNORE
	body.add_child(comm_art)
	comm_art.draw.connect(draw_report)
	comm_body=U.note("")
	comm_body.add_theme_font_size_override("font_size",17)
	comm_body.add_theme_color_override("font_color",U.TEXT)
	body.add_child(comm_body)
	comm_choices=U.row()
	body.add_child(comm_choices)
	comms.hide()

func draw_report() -> void:
	var w:=comm_art.size.x
	var h:=comm_art.size.y
	var bounds:=Rect2(Vector2.ZERO,comm_art.size)
	var art:=1
	var sector:=Expedition.sector_number()
	var title:=comm_title.text
	var caption:=""
	match title:
		"First contact","Network restored":
			art=4
			sector=mini(sector+1,5)
			caption="%d / 6 WORLDS IN CONTACT" % Expedition.contact_count()
		"Power restored":
			art=2
			caption="GANTRY  /  POWER ONLINE"
		"Optics restored":
			art=5
			caption="PRISM  /  SURVEY OPTICS"
		"Crawler online":
			art=3
			caption="CRAWLER  /  DRIVE ONLINE"
		"Cargo secured":
			art=3 if Expedition.run_data().cargo=="rover" else 5
			caption="RETURN TO MERIDIAN"
		_:
			art=0
			caption=Expedition.sector_name().to_upper()
	CHART.A.terrain(comm_art,bounds,sector,Color("#8596a0"))
	var p:=Vector2(w*0.67,h*0.67)
	for i in 3:
		comm_art.draw_arc(p,31+i*12,-2.7,-0.3,28,Color(0.73,1,0.94,0.63-i*0.13),1.4,true)
	CHART.A.sprite(comm_art,art,p+Vector2(0,13),minf(w*0.4,110.0))
	comm_art.draw_rect(Rect2(0,h-26,w,26),Color(0.025,0.06,0.09,0.88))
	comm_art.draw_string(ThemeDB.fallback_font,Vector2(9,h-8),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,12,U.TEXT)

func show_comms(title:String,body:String) -> void:
	active="Report"
	field.halt()
	field.visible=false
	console.hide()
	guide.hide()
	actions.hide()
	comms.show()
	comm_title.text=title
	comm_body.text=body
	comm_art.queue_redraw()
	for b in comm_choices.get_children():
		comm_choices.remove_child(b)
		b.queue_free()
	if title=="Power restored":
		for id in ["rover","glass"]:
			var b:=U.button("Track wreck" if id=="rover" else "Track hollow",travel.bind(id),id=="rover")
			U.expand(b)
			comm_choices.add_child(b)
	elif title in ["First contact","Network restored"]:
		comm_choices.add_child(U.button("Flight deck",func(): set_view("Workshop"); select_page("Orbit"),true))
		comm_choices.add_child(U.button("Return to field",set_view.bind("Field")))
	else:
		comm_choices.add_child(U.button("Return to field",set_view.bind("Field"),true))
	AudioManager.play("discovery")
	_vibrate(45)

func _vibrate(ms:int) -> void:
	if OS.get_name()=="Android" and GameManager.settings.sound and Time.get_ticks_msec()>haptic_until:
		Input.vibrate_handheld(ms)
		haptic_until=Time.get_ticks_msec()+350

func apply_safe() -> void:
	var inset:=Vector4(12,9,12,9)
	if OS.get_name() in ["Android","iOS"]:
		var area:=DisplayServer.get_display_safe_area()
		var px:=Vector2(DisplayServer.window_get_size())
		if px.x>0 and px.y>0:
			var ratio:=size/px
			inset+=Vector4(area.position.x*ratio.x,area.position.y*ratio.y,maxf(0,px.x-area.end.x)*ratio.x,maxf(0,px.y-area.end.y)*ratio.y)
			if AdManager.banner: inset.w+=maxf(52,52*DisplayServer.screen_get_dpi()/160.0*ratio.y)
	var side:=maxf(0,(size.x-760)/2)
	for pair in [["left",inset.x+side],["right",inset.z+side],["top",inset.y],["bottom",inset.w]]:
		safe.add_theme_constant_override("margin_"+str(pair[0]),ceili(pair[1]))
	toast.position=Vector2(inset.x+side+5,inset.y+56)
	toast.size=Vector2(maxf(150,size.x-2*(inset.x+side+5)),42)

func set_view(key:String) -> void:
	if flight.live: return
	if console.live:
		console.live=false
		GameManager.save_requested.emit()
	active=key
	field.halt()
	field.visible=(key=="Field")
	field.set_process(field.visible)
	atlas.visible=(key=="Atlas")
	workshop.visible=(key=="Workshop")
	console.visible=(key=="Console")
	guide.visible=field.visible
	actions.visible=field.visible
	comms.hide()
	for id in tabs: U.paint_button(tabs[id],id==key)
	if key=="Atlas": atlas.open_atlas()
	if key=="Workshop": select_page(page)
	else: AdManager.set_banner(false)
	apply_safe()
	refresh()

func select_page(key:String) -> void:
	page=key
	for id in pages:
		pages[id].visible=(key==id)
		U.paint_button(subnav[id],key==id)
	pages[key].refresh()
	AdManager.set_banner(active=="Workshop" and key=="Tools")
	apply_safe()

func travel(id:String) -> void:
	Expedition.track(id)
	set_view("Field")
	field.set_course(Expedition.site_pos(id))

func interact() -> void:
	var id:=field.nearest
	if Expedition.gate>=0:
		field.set_course(Expedition.RELAY_ROUTE[Expedition.gate])
	elif id=="": travel(Expedition.target)
	elif id=="camp":
		if Expedition.run_data().cargo!="": Expedition.deliver()
		elif Expedition.done("dish"): Expedition.start_race()
		else: travel(Expedition.target if Expedition.target!="camp" else "solar")
	elif id in Expedition.LOGS: Expedition.read_log(id)
	elif Expedition.done(id):
		if id=="dish": set_view("Workshop"); select_page("Orbit")
		else: set_view("Workshop"); select_page("Tools")
	elif not Expedition.available(id):
		show_notice("Restore solar power first." if id!="dish" else "Install the drive core and prism lens first.")
	elif Expedition.run_data().cargo!="": travel("camp")
	else:
		set_view("Console")
		console.begin(id)

func refresh() -> void:
	if not is_node_ready() and not is_instance_valid(context): return
	location_tag.text="%s   /   %s" % [str(GameManager.planet().name).to_upper(),Expedition.sector_name().to_upper()]
	var aim:Vector2=Expedition.RELAY_ROUTE[Expedition.gate] if Expedition.gate>=0 else Expedition.site_pos(Expedition.target)
	var distance:=roundi(Expedition.location.distance_to(aim))
	metric.text="⚑  %d m    ·    %s" % [distance,"Ion drift · glide through" if field.heavy_ground else ("Sweep chain ×%d" % field.chain if field.chain>=2 else "Relay gate" if Expedition.gate>=0 else Expedition.SITE[Expedition.target].name)]
	scan.disabled=field.scan_age<field.scan_recharge()
	scan.text="Scan  %ds" % ceili(field.scan_recharge()-field.scan_age) if scan.disabled else "Pulse scan"
	glide_btn.disabled=field.glide_age<field.glide_recharge()
	glide_btn.text="Glide  %ds" % ceili(field.glide_recharge()-field.glide_age) if glide_btn.disabled else "Glide"
	if Expedition.gate>=0: context.text="Track gate"
	elif field.nearest=="": context.text="Set course"
	elif field.nearest=="camp" and Expedition.run_data().cargo=="" and not Expedition.done("dish"): context.text="Set course"
	else: context.text=Expedition.action_for(field.nearest)
	guide.refresh()

func show_notice(message:String) -> void:
	if toast_tween: toast_tween.kill()
	toast.text=message
	toast.modulate.a=1
	toast.show()
	toast_tween=create_tween()
	toast_tween.tween_interval(2.3)
	toast_tween.tween_property(toast,"modulate:a",0,0.25)
	toast_tween.tween_callback(toast.hide)

func _unhandled_key_input(e:InputEvent) -> void:
	if flight.live: return
	if e.is_action_pressed("ui_cancel") and active!="Field":
		set_view("Field")
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and active=="Field":
		match e.keycode:
			KEY_SPACE: field.do_scan()
			KEY_E: interact()
			KEY_SHIFT: field.glide()

func _notification(what:int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready() and not flight.live:
		if active!="Field": set_view("Field")
		else:
			SaveManager.save_game()
			NotificationManager.schedule()
			get_tree().quit()
