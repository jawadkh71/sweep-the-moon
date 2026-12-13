extends Control

signal context_changed
const A := preload("res://scenes/Field/Art.gd")
const U := preload("res://scenes/UI/HUD.gd")
const POCKETS := 90
var camera_at := Vector2.ZERO
var waypoint := Vector2.ZERO
var travelling := false
var face_left := false
var moving := false
var time := 0.0
var walk_cycle := 0.0
var pressed := false
var steering := false
var press_at := Vector2.ZERO
var pointer := Vector2.ZERO
var scan_age := 12.0
var glide_age := 12.0
var chain := 0
var chain_left := 0.0
var nearest := ""
var patches := PackedVector2Array()
var respawn := PackedFloat32Array()
var footprints: Array = []
var flashes: Array = []
var crew_at := Vector2.ZERO
var sled_at:=Vector2.ZERO
var crew_goal := -1
var heavy_ground := false
var _last_trail := Vector2(-999,-999)
var _ui_time := 0.0
var _button_down := false

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_STOP
	clip_contents=true
	texture_filter=TEXTURE_FILTER_LINEAR
	resized.connect(snap_camera)
	GameManager.prestige_completed.connect(rebuild)
	rebuild()

func rebuild() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=39277+Expedition.sector_number()*971
	patches.clear()
	respawn.clear()
	for i in POCKETS:
		patches.append(Vector2(rng.randf_range(85,1715),rng.randf_range(85,1475)))
		respawn.append(0.0)
	for i in 7:
		patches[i]=Expedition.HOME.lerp(Expedition.site_pos("solar"),(i+1)/9.0)+Vector2(0,8*sin(i))
	var routes:=[["solar","rover"],["solar","glass"],["rover","camp"],["glass","dish"],["dish","camp"]]
	for lane in routes.size():
		var a:=Expedition.site_pos(routes[lane][0])
		var b:=Expedition.site_pos(routes[lane][1])
		for j in 8:
			var t:=(j+1)/9.0
			patches[7+lane*8+j]=a.lerp(b,t)+a.direction_to(b).orthogonal()*sin(t*PI)*54.0
	crew_at=Expedition.location+Vector2(-58,40)
	sled_at=Expedition.location+Vector2(26,18)
	crew_goal=-1
	travelling=false
	pressed=false
	steering=false
	footprints.clear()
	flashes.clear()
	chain=0
	chain_left=0
	scan_age=12
	glide_age=12
	snap_camera()
	update_nearest()
	queue_redraw()

func zoom_level() -> float:
	return clampf(size.x/405.0,0.85,1.2)

func screen_of(point: Vector2) -> Vector2:
	return (point-camera_at)*zoom_level()+size*0.5

func world_of(point: Vector2) -> Vector2:
	return (point-size*0.5)/zoom_level()+camera_at

func camera_goal() -> Vector2:
	var half := size*0.5/zoom_level()
	return Expedition.location.clamp(half,Expedition.MAP_SIZE-half)

func snap_camera() -> void:
	camera_at=camera_goal()

func set_course(point: Vector2) -> void:
	waypoint=point.clamp(Vector2(32,32),Expedition.MAP_SIZE-Vector2(32,32))
	travelling=true

func halt() -> void:
	pressed=false
	steering=false
	travelling=false
	moving=false

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:
			pressed=true
			steering=false
			press_at=e.position
			pointer=e.position
		elif pressed:
			pressed=false
			if not steering: set_course(world_of(e.position))
			steering=false
		accept_event()
	elif e is InputEventMouseMotion and pressed:
		pointer=e.position
		if pointer.distance_to(press_at)>9:
			steering=true
			travelling=false
		accept_event()

func do_scan() -> void:
	if scan_age<scan_recharge(): return
	scan_age=0
	AudioManager.play("scan")
	if Expedition.done("glass") or Expedition.rig in ["Prospector","Pathfinder"]:
		for i in patches.size():
			if respawn[i]<=time and Expedition.location.distance_to(patches[i])<(215 if Expedition.rig=="Pathfinder" else 165):
				harvest(i)
	context_changed.emit()

func glide() -> void:
	if glide_age<glide_recharge(): return
	var heading := (waypoint-Expedition.location).normalized() if travelling else Vector2.LEFT if face_left else Vector2.RIGHT
	if not moving and not travelling: set_course(Expedition.location+heading*165)
	glide_age=0
	AudioManager.play("glide")

func glide_recharge() -> float:
	return 2.0 if Expedition.rig in ["Courier","Pathfinder"] else 3.0 if Expedition.done("rover") else 5.0

func scan_recharge() -> float:
	return 3.5 if Expedition.rig in ["Prospector","Pathfinder"] else 6.0

func hazards() -> Array:
	return [Expedition.site_pos("rover").lerp(Expedition.site_pos("solar"),0.38),Expedition.site_pos("glass").lerp(Expedition.site_pos("dish"),0.52),Vector2(690,613)]

func update_nearest() -> void:
	var choice := ""
	var distance := 95.0
	for id in Expedition.SITE:
		var span := Expedition.location.distance_to(Expedition.site_pos(id))
		if span<distance:
			distance=span
			choice=id
	if nearest!=choice:
		nearest=choice
		context_changed.emit()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or GameManager.suspended: return
	time+=delta
	scan_age+=delta
	glide_age+=delta
	chain_left=maxf(0,chain_left-delta)
	if chain_left<=0: chain=0
	var direction:=Vector2(float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if direction.length_squared()>0:
		travelling=false
	elif steering:
		direction=(pointer-press_at).limit_length(55)/55.0
	elif travelling:
		direction=Expedition.location.direction_to(waypoint)
	heavy_ground=false
	for hazard in hazards():
		if Expedition.location.distance_to(hazard)<75: heavy_ground=true
	var speed:=140.0*(1.25 if Expedition.done("rover") else 1.0)
	speed*=1.0+0.035*Expedition.sector_number()
	if glide_age<0.68: speed*=2.9
	elif heavy_ground:
		match Expedition.sector_number():
			1: speed*=0.38 if sin(time*1.3)>0 else 0.85
			2,4: direction=(direction+Vector2(sin(time),cos(time))*0.42).limit_length(1); speed*=0.68
			5: speed*=0.3 if sin(time*2)>0 else 1.15
			_: speed*=0.48
	moving=direction.length_squared()>0.002
	if moving:
		var step:=direction.limit_length(1)*speed*delta
		if travelling and step.length()>=Expedition.location.distance_to(waypoint):
			Expedition.location=waypoint
			travelling=false
		else:
			Expedition.location=(Expedition.location+step).clamp(Vector2(32,32),Expedition.MAP_SIZE-Vector2(32,32))
		if absf(direction.x)>0.08: face_left=direction.x<0
		walk_cycle+=step.length()*0.13
		if _last_trail.distance_to(Expedition.location)>14:
			footprints.append([Expedition.location,time])
			if footprints.size()>50: footprints.pop_front()
			_last_trail=Expedition.location
		for i in patches.size():
			if respawn[i]<=time and Expedition.location.distance_squared_to(patches[i])<pow(30+Expedition.sector_number()*3,2):
				harvest(i)
		update_nearest()
	if Expedition.run_data().cargo!="":
		var gap:=sled_at.distance_to(Expedition.location)
		if gap>39: sled_at=sled_at.move_toward(Expedition.location,gap-39)
		if heavy_ground and glide_age>=0.68:
			var wear:=2.0 if Expedition.rig in ["Courier","Pathfinder"] else 8.0
			Expedition.run_data().integrity=maxf(35,float(Expedition.run_data().get("integrity",100))-delta*wear)
	else: sled_at=Expedition.location+Vector2(20,24)
	run_crew(delta)
	Expedition.race_tick(delta)
	camera_at=camera_at.lerp(camera_goal(),1-exp(-delta*8))
	while not flashes.is_empty() and time-float(flashes.front()[1])>1.0: flashes.pop_front()
	_ui_time+=delta
	if _ui_time>=0.12:
		_ui_time=0
		context_changed.emit()
	queue_redraw()

func harvest(i: int) -> void:
	respawn[i]=time+45.0
	chain=mini(chain+1,6)
	chain_left=3.5
	var amount:=GameManager.sweep()
	var bonus:=amount*(0.5*chain+1.0)
	GameManager._credit(bonus)
	flashes.append([patches[i],time,"+"+GameManager.fmt(amount+bonus,true)])
	if flashes.size()>16: flashes.pop_front()
	AudioManager.play("sweep")

func run_crew(delta: float) -> void:
	if GameManager.dust_per_second<=0: return
	if crew_goal<0 or respawn[crew_goal]>time or patches[crew_goal].distance_to(Expedition.location)>175:
		crew_goal=-1
		var best:=175.0
		for i in patches.size():
			var d:=patches[i].distance_to(Expedition.location)
			if d<best and respawn[i]<=time:
				best=d
				crew_goal=i
	var goal:=Expedition.location+Vector2(-42,36) if crew_goal<0 else patches[crew_goal]
	crew_at=crew_at.move_toward(goal,delta*(190 if crew_at.distance_to(Expedition.location)>220 else 78))
	if crew_goal>=0 and crew_at.distance_to(goal)<5:
		respawn[crew_goal]=time+38
		var bonus:=GameManager.dust_per_second*GameManager.boost_factor()
		GameManager._credit(bonus)
		flashes.append([goal,time,"+"+GameManager.fmt(bonus)])
		crew_goal=-1

func _draw() -> void:
	if size.x<60 or size.y<90: return
	var z:=zoom_level()
	A.terrain(self,Rect2(screen_of(Vector2.ZERO),Expedition.MAP_SIZE*z),Expedition.sector_number())
	var pos:=screen_of(Expedition.location)
	for h in hazards():
		var c:=screen_of(h)
		if not Rect2(Vector2.ZERO,size).grow(90).has_point(c): continue
		draw_circle(c,71*z,Color(0.85,0.38,0.18,0.08))
		for i in 4:
			var a:=time*0.2+i*1.52
			draw_arc(c, (63+5*sin(time+i))*z,a,a+0.91,18,Color(0.98,0.68,0.39,0.58),1.5,true)
	for footprint in footprints:
		var age:=time-float(footprint[1])
		if age<8: draw_circle(screen_of(footprint[0]),2.1*z,Color(0.86,0.94,1.0,0.38*(1-age/8)))
	for i in patches.size():
		if respawn[i]>time: continue
		var p:=screen_of(patches[i])
		if not Rect2(Vector2.ZERO,size).grow(12).has_point(p): continue
		var bright:=scan_age<3.2 and Expedition.location.distance_to(patches[i])<(510 if Expedition.done("glass") else 265)
		var tint:=U.MINT if bright else Color("#f9cc8b")
		draw_circle(p,5.5*z,Color(0.18,0.12,0.09,0.62))
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-7)*z,p+Vector2(3,0)*z,p+Vector2(0,4)*z,p+Vector2(-3,0)*z]),tint)
		if bright: draw_arc(p,11+sin(time*4),0,TAU,18,U.MINT,1,true)
	if travelling:
		var tip:=screen_of(waypoint)
		draw_dashed_line(pos,tip,Color(0.69,0.95,0.84,0.52),1.3,6,true)
		draw_arc(tip,7+sin(time*4),0,TAU,26,U.MINT,1.7,true)
	for id in Expedition.SITE:
		_draw_site(id,z)
	if Expedition.run_data().cargo!="":
		var sled:=screen_of(sled_at)
		draw_line(pos-Vector2(0,8),sled,Color("#dcb17a"),2,true)
		draw_set_transform(sled,0,Vector2(1,0.47))
		draw_circle(Vector2.ZERO,17*z,U.INK)
		draw_arc(Vector2.ZERO,16*z,0,TAU,30,U.GOLD,2,true)
		draw_set_transform(Vector2.ZERO)
		A.sprite(self,5 if Expedition.run_data().cargo=="glass" else 3,sled,27*z)
	if GameManager.dust_per_second>0:
		var cb:=screen_of(crew_at)
		if Expedition.done("rover") or GameManager.level("moon_rover")>0: A.sprite(self,3,cb,44*z)
		else:
			draw_circle(cb+Vector2(2,3),9*z,Color(0,0,0,0.4))
			draw_circle(cb,8*z,U.PANEL)
			draw_arc(cb,6*z,0,TAU,24,U.MINT,2,true)
			draw_circle(cb-Vector2(0,1),2*z,U.GOLD)
		if crew_goal>=0 and crew_at.distance_to(patches[crew_goal])<50:
			draw_line(cb,screen_of(patches[crew_goal]),Color(0.44,1,0.84,0.65),1.6,true)
	if glide_age<0.68:
		draw_arc(pos,18+glide_age*30,0,TAU,30,Color(0.65,0.91,1,0.65),2,true)
	draw_set_transform(pos+Vector2(4,0),0,Vector2(1,0.29))
	draw_circle(Vector2.ZERO,20*z,Color(0,0,0,0.42))
	draw_set_transform(Vector2.ZERO)
	var hop:=absf(sin(walk_cycle))*3.5 if moving else sin(time*1.7)*0.55
	var suit:=Color.WHITE.lerp(GameManager.skin_color("suit"),0.45)
	A.sprite(self,0,pos-Vector2(0,hop),69*z,suit,face_left)
	if moving:
		var broom_tip:=pos+Vector2(-29 if face_left else 29,-2)*z
		draw_arc(broom_tip,11*z,0.3,2.7,10,Color(GameManager.skin_color("broom"),0.6),2,true)
	if scan_age<1.4:
		draw_arc(pos,(35+scan_age*(370 if Expedition.done("glass") else 200))*z,0,TAU,80,Color(0.45,1.0,0.87,1-scan_age/1.4),2,true)
	if Expedition.gate>=0:
		var ring:=screen_of(Expedition.RELAY_ROUTE[Expedition.gate])
		draw_arc(ring,36*z,0,TAU,50,U.GOLD,3,true)
		A.tag(self,ring+Vector2(0,-42),"GATE %d" % (Expedition.gate+1),U.GOLD)
		var ghost:Array=Expedition.run_data().ghost
		var index:=floori(Expedition.race_elapsed/0.25)
		if index<ghost.size():
			var entry:Array=ghost[index]
			A.sprite(self,0,screen_of(Vector2(entry[0],entry[1])),62*z,Color(0.4,1,0.9,0.4))
	for flash in flashes:
		var age:=time-float(flash[1])
		var pt:=screen_of(flash[0])-Vector2(0,18+age*35)
		draw_string_outline(ThemeDB.fallback_font,pt,flash[2],HORIZONTAL_ALIGNMENT_LEFT,-1,15,4,Color(0.06,0.08,0.1,1-age))
		draw_string(ThemeDB.fallback_font,pt,flash[2],HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(1,0.85,0.51,1-age))
	_draw_bearing(pos)
	if steering:
		draw_arc(press_at,32,0,TAU,30,Color(1,1,1,0.45),2,true)
		draw_circle(press_at+(pointer-press_at).limit_length(32),10,Color(0.7,0.96,0.88,0.64))

func _draw_site(id: String,z: float) -> void:
	var data: Dictionary=Expedition.SITE[id]
	var p:=screen_of(Expedition.site_pos(id))
	if not Rect2(Vector2.ZERO,size).grow(190).has_point(p): return
	var tracked:=id==Expedition.target and Expedition.gate<0
	var lit:=Expedition.done(id) or (id=="camp" and Expedition.done("solar"))
	var tint:=U.GOLD if tracked else U.MINT if lit else Color("#dae1e5")
	if tracked or lit:
		draw_set_transform(p,0,Vector2(1,0.43))
		draw_arc(Vector2.ZERO,clampf(float(data.size)*0.5,24,70)*z,0,TAU,52,Color(tint,0.78),2,true)
		draw_set_transform(Vector2.ZERO)
	if data.art>=0:
		if id=="camp" and Expedition.done("solar"):
			A.sprite(self,2,p+Vector2(-43,-15)*z,61*z)
			draw_line(p+Vector2(-37,-9)*z,p-Vector2(10,5)*z,U.MINT,1.6,true)
		if id=="camp" and Expedition.done("glass"): A.sprite(self,5,p+Vector2(51,1)*z,33*z)
		A.sprite(self,data.art,p,float(data.size)*z,Color.WHITE if lit or id in ["camp","glass","solar"] else Color("#abbbc9"))
		if lit:
			var lamp:=p-Vector2(0,float(data.size)*0.49)*z
			draw_circle(lamp,4.2*z,Color(0.3,1,0.85,0.3+0.13*sin(time*3)))
			draw_circle(lamp,1.7*z,U.MINT)
		if id=="dish" and lit:
			var beacon:=p-Vector2(0,80)*z
			for i in 3:
				var t:=fmod(time*0.45+i/3.0,1.0)
				draw_arc(beacon,(14+65*t)*z,-2.72,-1.42,32,Color(0.55,0.99,1,1-t),1.8,true)
	else:
		draw_line(p,p-Vector2(0,26)*z,U.INK,4,true)
		draw_circle(p-Vector2(0,26)*z,5,U.MINT if id in Expedition.run_data().logs else U.GOLD)
	if tracked or nearest==id:
		A.tag(self,p+Vector2(0,17),str(data.name).to_upper(),tint,11)

func _draw_bearing(pos: Vector2) -> void:
	var goal:Vector2=Expedition.RELAY_ROUTE[Expedition.gate] if Expedition.gate>=0 else Expedition.site_pos(Expedition.target)
	var pt:=screen_of(goal)
	var inside:=Rect2(Vector2(24,48),size-Vector2(48,82))
	if inside.has_point(pt): return
	var dir:=pos.direction_to(pt)
	var center:=size*0.5
	var half:=Vector2(maxf(35,size.x/2-30),maxf(35,size.y/2-45))
	var k:=minf(half.x/maxf(0.001,absf(dir.x)),half.y/maxf(0.001,absf(dir.y)))
	var arrow:=center+dir*k
	draw_circle(arrow,15,Color(0.04,0.08,0.12,0.88))
	draw_colored_polygon(PackedVector2Array([arrow+dir*10,arrow-dir*5+dir.orthogonal()*6,arrow-dir*5-dir.orthogonal()*6]),U.GOLD)
