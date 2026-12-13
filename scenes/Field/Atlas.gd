extends VBoxContainer

signal course(id:String)
const U:=preload("res://scenes/UI/HUD.gd")
const A:=preload("res://scenes/Field/Art.gd")
var chart:=Control.new()
var selected:="solar"
var subtitle:Label
var detail:Label
var plot:Button
var entry:Label
var journal:VBoxContainer
var ledger:VBoxContainer
var map_tab:Button
var log_tab:Button
var charting:=true
const SHORT:={"camp":"OUTPOST","solar":"GANTRY","rover":"WRECK","glass":"HOLLOW","dish":"ARRAY","log1":"IX","log2":"RIM","log3":"REST"}

func _ready() -> void:
	var top:=U.row()
	add_child(top)
	var title:=U.bold(U.label("Survey atlas",25))
	U.expand(title)
	top.add_child(title)
	map_tab=U.button("Map",func(): select_tab(true))
	log_tab=U.button("Archive",func(): select_tab(false))
	top.add_child(map_tab)
	top.add_child(log_tab)
	ledger=U.column(5)
	ledger.size_flags_vertical=SIZE_EXPAND_FILL
	add_child(ledger)
	subtitle=U.label("",13,U.GOLD)
	ledger.add_child(subtitle)
	chart.size_flags_vertical=SIZE_EXPAND_FILL
	chart.custom_minimum_size.y=115
	chart.mouse_filter=MOUSE_FILTER_STOP
	ledger.add_child(chart)
	chart.draw.connect(draw_chart)
	chart.gui_input.connect(map_input)
	var card:=U.panel(ledger)
	entry=U.bold(U.label("",18))
	detail=U.note("")
	card.add_child(entry)
	card.add_child(detail)
	plot=U.button("Set course",func(): course.emit(selected),true)
	card.add_child(plot)
	journal=U.scroll_body(self)
	select_tab(true)

func select_tab(value:bool) -> void:
	charting=value
	ledger.visible=value
	journal.get_parent().visible=not value
	U.paint_button(map_tab,value)
	U.paint_button(log_tab,not value)
	refresh()

func open_atlas() -> void:
	selected=Expedition.target
	select_tab(true)

func refresh() -> void:
	if not is_node_ready() and not is_instance_valid(plot): return
	subtitle.text="%s   /   %d of 4 systems online" % [Expedition.sector_name(),Expedition.run_data().done.size()]
	entry.text=Expedition.SITE[selected].name
	if selected=="camp":
		detail.text="Install recovered cargo here. The field relay opens after first contact."
	elif selected in Expedition.LOGS: detail.text="An abandoned recorder holds a fragment of the crew’s last shift."
	elif not Expedition.available(selected): detail.text="Needs outpost power." if selected!="dish" else "Install the drive core and prism lens to align the array."
	elif Expedition.done(selected): detail.text="System online. Its field benefit is active."
	else:
		detail.text={"solar":"Restore power to wake the collector and reveal two recovery missions.","rover":"Recover the drive core. The rover increases travel speed and reduces glide cooldown.","glass":"Extract three crystal anchors. A prism lets scan pulses collect nearby pockets.","dish":"Align the antenna to hear the next planet and unlock a flight without grinding dust."}[selected]
	plot.text="Set course  ·  %d m" % roundi(Expedition.location.distance_to(Expedition.site_pos(selected)))
	chart.queue_redraw()
	if not charting:
		for child in journal.get_children():
			journal.remove_child(child)
			child.queue_free()
		var ordered:=Expedition.runs.keys()
		var network:=U.panel(journal)
		network.add_child(U.bold(U.label("The relay network",20)))
		network.add_child(U.note("Restore contact across all six worlds. Each array returns one part of the crew’s last transmission."))
		network.add_child(U.bold(U.label("%d / 6 worlds in contact" % Expedition.contact_count(),16,U.MINT)))
		var progress:=U.progress()
		progress.max_value=6
		progress.value=Expedition.contact_count()
		network.add_child(progress)
		ordered.sort_custom(func(a,b): return int(a)>int(b))
		for run_key in ordered:
			var index:=int(run_key)
			var data:Dictionary=Expedition.runs.get(str(index),{})
			if data.is_empty(): continue
			var card:=U.panel(journal)
			card.add_child(U.bold(U.label(Expedition.SECTORS[mini(index,5)],19,U.GOLD)))
			card.add_child(U.note("%d / 4 systems   ·   %d / 3 recordings" % [data.done.size(),data.logs.size()]))
			for id in data.logs:
				card.add_child(U.bold(U.label(Expedition.SITE[id].name,15)))
				card.add_child(U.note(Expedition.fragment(Expedition.LOGS.find(id),mini(index,5))))
			if "dish" in data.done: card.add_child(U.note(Expedition.DISPATCH[mini(index,5)]))
			elif data.logs.is_empty(): card.add_child(U.note("Visit the three field recorders marked on the map to recover their transmissions."))
			if float(data.best)>0: card.add_child(U.label("Best relay   %.1f s" % float(data.best),14,U.MINT))

func map_rect() -> Rect2:
	var k:=minf((chart.size.x-10)/Expedition.MAP_SIZE.x,(chart.size.y-8)/Expedition.MAP_SIZE.y)
	var extent:=Expedition.MAP_SIZE*maxf(k,0.01)
	return Rect2((chart.size-extent)/2,extent)

func map_point(v:Vector2) -> Vector2:
	var r:=map_rect()
	return r.position+r.size*v/Expedition.MAP_SIZE

func map_input(e:InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
		var best:=45.0
		for id in Expedition.SITE:
			var d:float=e.position.distance_to(map_point(Expedition.site_pos(id)))
			if d<best:
				best=d
				selected=id
		refresh()
		chart.accept_event()

func draw_chart() -> void:
	var rect:=map_rect()
	chart.draw_rect(Rect2(Vector2.ZERO,chart.size),U.INK)
	A.terrain(chart,rect,Expedition.sector_number(),Color("#889ba6"))
	for i in range(1,8):
		var v:=float(i)/8
		chart.draw_line(rect.position+Vector2(v*rect.size.x,0),rect.position+Vector2(v*rect.size.x,rect.size.y),Color(0.8,0.94,1,0.18))
		chart.draw_line(rect.position+Vector2(0,v*rect.size.y),rect.position+Vector2(rect.size.x,v*rect.size.y),Color(0.8,0.94,1,0.18))
	for pair in [["camp","solar"],["solar","rover"],["solar","glass"],["rover","dish"],["glass","dish"]]:
		chart.draw_dashed_line(map_point(Expedition.site_pos(pair[0])),map_point(Expedition.site_pos(pair[1])),Color(0.66,0.91,0.88,0.7),1.5,4,true)
	for id in Expedition.SITE:
		var p:=map_point(Expedition.site_pos(id))
		var c:=U.GOLD if id==selected else U.MINT if Expedition.done(id) else U.TEXT
		chart.draw_circle(p,6 if id in Expedition.LOGS else 9,U.INK)
		chart.draw_arc(p,5 if id in Expedition.LOGS else 8,0,TAU,24,c,2,true)
		if id==selected: chart.draw_arc(p,13,0,TAU,32,U.GOLD,2,true)
		var dy:=17.0 if id in ["camp","dish","rover"] else -14.0
		A.tag(chart,p+Vector2(0,dy),SHORT[id],c,10)
	var p:=map_point(Expedition.location)
	chart.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-6),p+Vector2(5,5),p+Vector2(-5,5)]),U.MINT)
