extends VBoxContainer

signal finished
signal dismissed
const U := preload("res://scenes/UI/HUD.gd")
const A := preload("res://scenes/Field/Art.gd")
const DIR := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const CONNECTORS := [[3,1],[3,1],[3,2],[1,2],[1,3],[0,3],[0,1],[3,1],[3,1]]
const FOSSILS := [Vector2i(2,2),Vector2i(8,1),Vector2i(6,5)]
const OTHER_ANCHORS := [
	[Vector2i(3,1),Vector2i(9,3),Vector2i(4,5)],
	[Vector2i(9,1),Vector2i(3,3),Vector2i(8,5)],
	[Vector2i(6,1),Vector2i(2,4),Vector2i(9,5)]]
var site := ""
var state: Dictionary
var board := Control.new()
var title: Label
var instruction: Label
var status: Label
var exit_button: Button
var live := false
var clock := 0.0
var hold := 0.0
var touch_down := false
var reticle := Vector2(0.5,0.5)
var previous := Vector2.ZERO
var feedback:=""

func _ready() -> void:
	add_theme_constant_override("separation",9)
	var top:=U.row()
	add_child(top)
	var label:=U.bold(U.label("FIELD INSTRUMENT",12,U.GOLD))
	U.expand(label)
	top.add_child(label)
	exit_button=U.button("‹ Field",close)
	top.add_child(exit_button)
	title=U.bold(U.label("",26))
	add_child(title)
	instruction=U.note("")
	add_child(instruction)
	board.custom_minimum_size.y=125
	board.size_flags_vertical=SIZE_EXPAND_FILL
	board.mouse_filter=MOUSE_FILTER_STOP
	add_child(board)
	board.draw.connect(_draw_board)
	board.gui_input.connect(_input_board)
	status=U.bold(U.label("",14,U.MINT))
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	add_child(status)
	hide()

func begin(id: String) -> void:
	site=id
	if not Expedition.run_data().has("work"): Expedition.run_data().work={}
	var work: Dictionary=Expedition.run_data().work
	if not work.has(id):
		var random:=RandomNumberGenerator.new()
		random.seed=8710+Expedition.sector_number()*593
		var angles: Array=[]
		for i in 9: angles.append(random.randi_range(1,3))
		work[id]={"angles":angles,"clean":{},"locks":0,"dial":0.18}
	state=work[id]
	title.text={"solar":"Restore the circuit","rover":"Find the carrier","glass":"Uncover the lens","dish":"Acquire the relay"}[site]
	instruction.text={"solar":"Tap tiles to rotate their copper traces. Carry power from IN to OUT.","rover":"Drag the frequency dial until the coral wave matches the cyan reference. Hold it steady to lock both carriers.","glass":"Brush across the dust with your finger. Expose all three crystal anchors to lift the lens.","dish":"Drag the crosshair onto the moving return. Keep it centered to lock both antenna axes."}[site]
	live=true
	clock=0
	feedback=""
	hold=0
	touch_down=false
	reticle=Vector2(0.5,0.5)
	show()
	update_array_instructions()
	refresh()

func array_mode() -> String:
	if site!="dish": return ""
	match Expedition.sector_number():
		1,4: return "bearings"
		2,3: return "timing"
		5: return "bearings" if int(state.locks)==0 else "timing"
	return "tracking"

func update_array_instructions() -> void:
	match array_mode():
		"bearings":
			title.text="Triangulate the beacon"
			instruction.text="Three listening posts received the call. Tap where their bearings cross to pinpoint the transmitter."
		"timing":
			title.text="Transmit through the storm"
			instruction.text="Watch the white sweep. Tap the panel when it crosses the cyan window to send a packet through the interference."

func bearing_fix() -> Vector2:
	return Vector2(0.36+0.28*int(state.locks),0.32+0.19*((Expedition.sector_number()+int(state.locks))%3))

func channel_center() -> float:
	return 0.29 if int(state.locks)==0 else 0.68

func sweep_phase() -> float:
	return 0.5+0.47*sin(clock*(1.6+0.13*Expedition.sector_number()))

func packet() -> void:
	state.locks=int(state.locks)+1
	hold=0
	AudioManager.play("gate")
	if int(state.locks)>=2:
		solve()
	else:
		feedback="First fix received."
		update_array_instructions()

func close() -> void:
	touch_down=false
	live=false
	hide()
	GameManager.save_requested.emit()
	dismissed.emit()

func refresh() -> void:
	match site:
		"solar": status.text="Circuit energized    %d / 9" % powered().size()
		"glass": status.text="Crystal anchors exposed    %d / 3" % anchors_found()
		"rover","dish": status.text="Signal lock    %d / 2       Synchronizing    %d%%" % [int(state.locks),int(clampf(hold,0,1)*100)]
	if array_mode() in ["bearings","timing"]:
		status.text="%d / 2 received    %s" % [int(state.locks),feedback]
	board.queue_redraw()

func solve() -> void:
	if not live: return
	live=false
	hide()
	finished.emit()
	Expedition.finish_site(site)

func panel_rect() -> Rect2:
	return Rect2(Vector2(8,10),board.size-Vector2(16,20))

func grid_rect() -> Rect2:
	var area:=panel_rect()
	var side:=maxf(40,minf(area.size.x-38,area.size.y-48))
	return Rect2(area.get_center()-Vector2.ONE*side*0.5,Vector2.ONE*side)

func ports(i: int) -> Array:
	var turn:=int(state.angles[i])
	if Expedition.sector_number()%2==1:
		var route:=[[3,2],[2,1],[3,2],[0,2],[0,2],[0,2],[0,1],[3,0],[0,1]]
		return [(int(route[i][0])+turn)%4,(int(route[i][1])+turn)%4]
	return [(int(CONNECTORS[i][0])+turn)%4,(int(CONNECTORS[i][1])+turn)%4]

func anchors() -> Array:
	var sector:=Expedition.sector_number()
	return FOSSILS if sector==0 else OTHER_ANCHORS[(sector-1)%OTHER_ANCHORS.size()]

func powered() -> Array:
	var visited:Array=[]
	if 3 not in ports(0): return visited
	var queue:Array=[0]
	while not queue.is_empty():
		var i:=int(queue.pop_back())
		if i in visited: continue
		visited.append(i)
		for direction in ports(i):
			var coord:=Vector2i(i%3,floori(i/3.0))+Vector2i(DIR[direction])
			if coord.x<0 or coord.y<0 or coord.x>2 or coord.y>2: continue
			var j:=coord.y*3+coord.x
			if j not in visited and (direction+2)%4 in ports(j): queue.append(j)
	return visited

func anchor_clear(f: Vector2i) -> bool:
	for delta in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var c:Vector2i=f+delta
		if not state.clean.has(str(c.y*12+c.x)): return false
	return true

func anchors_found() -> int:
	var n:=0
	for f in anchors():
		if anchor_clear(f): n+=1
	return n

func scrub(pt: Vector2) -> void:
	var area:=panel_rect().grow(-12)
	var cell:Vector2=area.size/Vector2(12,7)
	for y in 7:
		for x in 12:
			var center:=area.position+(Vector2(x,y)+Vector2.ONE*0.5)*cell
			if ((pt-center)/cell).length()<1.28: state.clean[str(y*12+x)]=true
	if anchors_found()==3: solve()

func dial_target() -> float:
	var shift:=Expedition.sector_number()*0.026
	return 0.71-shift if int(state.locks)==0 else 0.33+shift

func echo_position() -> Vector2:
	var level:=int(state.locks)
	return Vector2(0.5+0.24*sin(clock*(0.65+0.1*level)+0.9*level),0.5+0.22*cos(clock*0.53+1.3*level))

func normalized_pos(pt:Vector2) -> Vector2:
	var area:=panel_rect().grow(-20)
	return ((pt-area.position)/area.size).clamp(Vector2.ZERO,Vector2.ONE)

func _input_board(event: InputEvent) -> void:
	if not live: return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		touch_down=event.pressed
		previous=event.position
		if touch_down and site=="solar":
			var grid:=grid_rect()
			if grid.has_point(previous):
				var cell:=Vector2i((previous-grid.position)/(grid.size/3))
				var i:=cell.y*3+cell.x
				state.angles[i]=(int(state.angles[i])+1)%4
				AudioManager.play("button_click")
				var lit:=powered()
				if 8 in lit and 1 in ports(8): solve()
		elif touch_down and array_mode() in ["bearings","timing"]:
			reticle=normalized_pos(previous)
			var correct:=reticle.distance_to(bearing_fix())<0.09 if array_mode()=="bearings" else absf(sweep_phase()-channel_center())<0.1
			if correct: packet()
			else: feedback="Outside the fix. Try again." if array_mode()=="bearings" else "Packet lost. Wait for the window."
		elif touch_down: apply_pointer(previous)
		refresh()
		board.accept_event()
	elif event is InputEventMouseMotion and touch_down:
		var steps:=maxi(1,ceili(previous.distance_to(event.position)/8))
		for i in steps:
			if live: apply_pointer(previous.lerp(event.position,float(i+1)/steps))
		previous=event.position
		refresh()
		board.accept_event()

func apply_pointer(point:Vector2) -> void:
	match site:
		"rover": state.dial=normalized_pos(point).x
		"dish": reticle=normalized_pos(point)
		"glass": scrub(point)

func _process(delta:float) -> void:
	if not live or not is_visible_in_tree() or GameManager.suspended: return
	clock+=delta
	if array_mode() in ["bearings","timing"]:
		board.queue_redraw()
		return
	if site in ["rover","dish"]:
		var aligned:bool=absf(float(state.dial)-dial_target())<0.04 if site=="rover" else reticle.distance_to(echo_position())<0.095
		hold=clampf(hold+delta*(0.9 if aligned else -1.6),0,1)
		if hold>=1.0:
			state.locks=int(state.locks)+1
			hold=0
			AudioManager.play("gate")
			if int(state.locks)>=2:
				solve()
				return
		refresh()

func _draw_board() -> void:
	if not live: return
	var area:=panel_rect()
	board.draw_rect(area,Color("#0b1925"))
	board.draw_rect(area,U.EDGE,false,1)
	var grid_color:=Color(0.5,0.74,0.79,0.12)
	for i in 14:
		var x:=area.position.x+area.size.x*i/13
		board.draw_line(Vector2(x,area.position.y),Vector2(x,area.end.y),grid_color,1)
	for i in 12:
		var y:=area.position.y+area.size.y*i/11
		board.draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),grid_color,1)
	match site:
		"solar":
			var grid:=grid_rect()
			var unit:=grid.size.x/3
			var lit:=powered()
			for i in 9:
				var pt:=grid.position+Vector2(i%3,floori(i/3.0))*unit
				board.draw_rect(Rect2(pt+Vector2.ONE*2,Vector2.ONE*(unit-4)),U.PANEL)
				var center:=pt+Vector2.ONE*unit*0.5
				var color:=U.MINT if i in lit else U.GOLD.darkened(0.17)
				for port in ports(i):
					var tip:=center+Vector2(DIR[port])*unit*0.46
					board.draw_line(center,tip,color,6,true)
					board.draw_circle(tip,3.2,color)
				board.draw_circle(center,8,U.INK)
				board.draw_arc(center,7,0,TAU,24,color,2,true)
			var inlet:=grid.position+Vector2(0,unit*0.5)
			var outlet:=grid.end-Vector2(0,unit*0.5)
			board.draw_line(inlet-Vector2(15,0),inlet,U.MINT,4,true)
			board.draw_line(outlet,outlet+Vector2(15,0),U.GOLD,4,true)
			A.tag(board,grid.position+Vector2(12,-8),"IN",U.MINT)
			A.tag(board,grid.end+Vector2(-15,18),"OUT",U.GOLD)
		"glass":
			var bed:=area.grow(-12)
			var cell:=bed.size/Vector2(12,7)
			for f in anchors():
				var artifact:=bed.position+(Vector2(f)+Vector2.ONE*0.5)*cell
				A.sprite(board,5,artifact+Vector2(0,cell.y*0.75),cell.x*2.8)
			for y in 7:
				for x in 12:
					if state.clean.has(str(y*12+x)): continue
					var at:=bed.position+Vector2(x,y)*cell
					var fog:=Color("#677585").lerp(Color("#424f60"),float((x*7+y*11)%13)/13.0)
					board.draw_rect(Rect2(at,cell+Vector2.ONE),fog)
					board.draw_line(at+cell*0.26,at+cell*0.36,fog.lightened(0.17),1.0)
			for f in anchors():
				var p:=bed.position+(Vector2(f)+Vector2.ONE*0.5)*cell
				board.draw_arc(p,cell.x*0.67,0,TAU,32,U.MINT if anchor_clear(f) else U.GOLD,1.8,true)
		"rover":
			var bed:=area.grow(-20)
			for channel in 2:
				var wave:=PackedVector2Array()
				var dial:=dial_target() if channel==0 else float(state.dial)
				for i in 101:
					var x:=i/100.0
					var y:=sin(x*TAU*(1.3+dial*4)+clock*1.8)*0.18+sin(x*TAU*8+clock)*0.022
					wave.append(bed.position+Vector2(x*bed.size.x,(0.45+y)*bed.size.y))
				board.draw_polyline(wave,U.MINT if channel==0 else U.GOLD,2,true)
			var y:=bed.end.y-24
			board.draw_line(Vector2(bed.position.x,y),Vector2(bed.end.x,y),U.EDGE,4)
			var x:=bed.position.x+bed.size.x*float(state.dial)
			board.draw_circle(Vector2(x,y),11,U.GOLD)
			A.tag(board,Vector2(bed.get_center().x,y-30),"%.1f MHz" % (20+float(state.dial)*40),U.GOLD,15)
		"dish":
			var bed:=area.grow(-20)
			if array_mode()=="bearings":
				var fix:=bed.position+bed.size*bearing_fix()
				for station in [Vector2(0.06,0.18),Vector2(0.82,0.07),Vector2(0.12,0.91)]:
					var origin:Vector2=bed.position+station*bed.size
					board.draw_dashed_line(origin,fix+(fix-origin)*0.25,Color(U.MINT,0.8),2,7,true)
					board.draw_circle(origin,8,U.GOLD)
				return
			if array_mode()=="timing":
				var meter:=Rect2(bed.position+Vector2(0,bed.size.y*0.38),Vector2(bed.size.x,bed.size.y*0.24))
				board.draw_rect(meter,U.CARD)
				var open:=Rect2(meter.position+Vector2(meter.size.x*(channel_center()-0.1),0),Vector2(meter.size.x*0.2,meter.size.y))
				board.draw_rect(open,Color(U.MINT,0.31))
				board.draw_rect(open,U.MINT,false,2)
				var x:=meter.position.x+sweep_phase()*meter.size.x
				board.draw_line(Vector2(x,meter.position.y-8),Vector2(x,meter.end.y+8),U.TEXT,4,true)
				A.tag(board,Vector2(open.get_center().x,meter.end.y+28),"TX WINDOW",U.MINT)
				return
			var target:=bed.position+bed.size*echo_position()
			var aim:=bed.position+bed.size*reticle
			for i in 3: board.draw_arc(bed.get_center(),minf(bed.size.x,bed.size.y)*(i+1)/6.0,0,TAU,48,grid_color,2,true)
			board.draw_circle(target,8+sin(clock*4)*2,U.GOLD)
			board.draw_arc(aim,21,0,TAU,40,U.MINT,2,true)
			board.draw_line(aim-Vector2(32,0),aim+Vector2(32,0),U.MINT,1)
			board.draw_line(aim-Vector2(0,32),aim+Vector2(0,32),U.MINT,1)
