extends Node

var m
var checks:=0
var failures:=0
var frame_times:Array=[]
var last_tick:=0
var timing:=false
var capture_index:=0
var capture_stride:=0
var video_folder:=""

func _ready() -> void:
	video_folder=OS.get_environment("MERIDIAN_VIDEO")
	start.call_deferred()

func _process(_dt:float) -> void:
	if video_folder!="" and is_instance_valid(m):
		capture_stride+=1
		if capture_stride%4==0:
			var frame:=get_viewport().get_texture().get_image()
			frame.save_jpg(video_folder+"/%05d.jpg" % capture_index,0.78)
			capture_index+=1
	if not timing: return
	var now:=Time.get_ticks_usec()
	if last_tick>0: frame_times.append((now-last_tick)/1000.0)
	last_tick=now

func test(ok:bool, label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func frames(n:int=2) -> void:
	for i in n: await get_tree().process_frame

func send(pos:Vector2,down:bool) -> void:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=pos
	e.pressed=down
	get_viewport().push_input(e,true)

func motion(pos:Vector2,down:bool) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=pos
	if down: e.button_mask=MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(e,true)

func click_pt(pos:Vector2) -> void:
	motion(pos,false)
	send(pos,true)
	send(pos,false)
	await frames(2)

func click(node:Control) -> void:
	var ancestor:=node.get_parent()
	while ancestor:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(node)
			await frames()
			break
		ancestor=ancestor.get_parent()
	await click_pt(node.get_global_rect().get_center())

func shot(key:String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var dir:=OS.get_environment("MOON_QA_CAPTURES")
	var error:=get_viewport().get_texture().get_image().save_png(dir+"/"+key+".png")
	test(error==OK,"capture "+key)
	if video_folder!="": await frames(40)

func travel(id:String) -> void:
	await click(m.tabs.Atlas)
	await click_pt(m.atlas.chart.global_position+m.atlas.map_point(Expedition.site_pos(id)))
	test(m.atlas.selected==id,"map select "+id)
	await click(m.atlas.plot)
	for i in 900:
		if not m.field.travelling: break
		await get_tree().process_frame
	test(Expedition.location.distance_to(Expedition.site_pos(id))<8,"walk to "+id)

func restore_grid() -> void:
	var c=m.console
	for i in 9:
		var grid:Rect2=c.grid_rect()
		var point:Vector2=c.board.global_position+grid.position+(Vector2(i%3,floori(i/3.0))+Vector2.ONE*.5)*grid.size.x/3
		for j in 4:
			if not c.live or int(c.state.angles[i])==0: break
			await click_pt(point)

func tune_signal() -> void:
	var c=m.console
	for lock_id in 2:
		var bed:Rect2=c.panel_rect().grow(-20)
		await click_pt(c.board.global_position+bed.position+Vector2(c.dial_target(),0.7)*bed.size)
		await frames(80)

func brush_lens() -> void:
	var c=m.console
	var area:Rect2=c.panel_rect().grow(-12)
	var unit:Vector2=area.size/Vector2(12,7)
	for f in c.anchors():
		var center:Vector2=c.board.global_position+area.position+(Vector2(f)+Vector2.ONE*.5)*unit
		var left:=center-Vector2(unit.x*.9,0)
		motion(left,false)
		send(left,true)
		motion(center,true)
		motion(center+Vector2(unit.x*.9,0),true)
		send(center,false)
		await frames(2)

func aim_array() -> void:
	var c=m.console
	var bed:Rect2=c.panel_rect().grow(-20)
	if c.array_mode() in ["bearings","timing"]:
		for axis in 2:
			var point:Vector2=bed.get_center()
			if c.array_mode()=="bearings":
				await click_pt(c.board.global_position+bed.position+Vector2.ONE*4)
				test(int(c.state.locks)==axis,"rejected false triangulation")
				point=bed.position+c.bearing_fix()*bed.size
			else:
				for tick in 300:
					if absf(c.sweep_phase()-c.channel_center())<0.075: break
					await frames(1)
			await click_pt(c.board.global_position+point)
		return
	var pos:Vector2=c.board.global_position+bed.position+c.echo_position()*bed.size
	send(pos,true)
	for i in 180:
		if not c.live: break
		pos=c.board.global_position+bed.position+c.echo_position()*bed.size
		motion(pos,true)
		await frames(1)
	send(pos,false)
	await frames(2)

func dismiss() -> void:
	if m.comms.visible: await click(m.comm_choices.get_child(-1))

func start() -> void:
	# Only run in the dedicated launcher-provided isolated test profile.
	if OS.get_environment("MOON_QA_CAPTURES")=="" or "meridian-qa-" not in OS.get_user_data_dir():
		push_error("Need isolated QA user data")
		get_tree().quit(2)
		return
	var old:=SaveManager.snapshot().duplicate(true)
	old.version=1
	old.erase("expedition")
	old.star_shards=62
	old.owned.append("silver_broom")
	old.active_skin.broom="silver_broom"
	var f:=FileAccess.open(SaveManager.SAVE,FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	SaveManager.load_game()
	test(not SaveManager.write_locked and GameManager.star_shards==62 and GameManager.active_skin.broom=="silver_broom" and Expedition.run_data().done.is_empty(),"v1 migration")
	test(SaveManager.reset_save("RESET"),"fresh isolated profile")
	m=preload("res://scenes/Main.tscn").instantiate()
	add_child(m)
	await frames(12)
	await shot("01-surface")
	var spawn:=Expedition.location
	var pos:Vector2=m.field.global_position+m.field.size*0.45
	send(pos,true)
	motion(pos+Vector2(39,14),true)
	await frames(12)
	send(pos+Vector2(39,14),false)
	await frames(2)
	test(Expedition.location.distance_to(spawn)>10,"drag steering")
	await click(m.scan)
	test(m.field.scan_age<1 and m.scan.disabled,"pulse scan and cooldown")
	await travel("solar")
	await click(m.context)
	test(m.console.live and m.console.site=="solar","gantry console opens")
	await shot("02-circuit")
	var grid:Rect2=m.console.grid_rect()
	var first:int=m.console.state.angles[0]
	await click_pt(m.console.board.global_position+grid.position+grid.size/6)
	var angles:Array=m.console.state.angles.duplicate()
	test(int(angles[0])!=(first),"rotate individual circuit tile")
	await click(m.console.exit_button)
	SaveManager.load_game()
	await click(m.context)
	test(PackedInt32Array(m.console.state.angles)==PackedInt32Array(angles),"reopen puzzle safely")
	await restore_grid()
	test(Expedition.done("solar") and GameManager.dust_per_second>=1 and m.comms.visible,"power restored and crew online")
	await click(m.comm_choices.get_child(1))
	test(Expedition.target=="glass","choose optics branch first")
	await travel("glass")
	await click(m.context)
	await shot("03-excavation")
	await brush_lens()
	test(Expedition.run_data().cargo=="glass" and not Expedition.done("glass"),"excavation recovers physical cargo")
	await dismiss()
	SaveManager.save_game()
	Expedition.run_data().cargo=""
	Expedition.target="dish"
	SaveManager.load_game()
	test(Expedition.run_data().cargo=="glass" and Expedition.target=="camp","save restores cargo and route")
	await shot("06-haul")
	await travel("camp")
	await click(m.context)
	test(Expedition.done("glass") and Expedition.run_data().cargo=="","install optics")
	await dismiss()
	await travel("rover")
	await click(m.context)
	await tune_signal()
	test(Expedition.run_data().cargo=="rover","radio carrier locks")
	await dismiss()
	await travel("camp")
	await click(m.context)
	test(Expedition.done("rover") and Expedition.rig_unlocked("Courier"),"rover repair and rig unlock")
	await dismiss()
	await click(m.tabs.Workshop)
	await click(m.subnav.Rigs)
	await click(m.pages.Rigs.buttons["Courier"])
	test(Expedition.rig=="Courier" and m.field.glide_recharge()==2,"rig equip changes movement")
	await travel("log1")
	await click(m.context)
	var shard_count:=GameManager.star_shards
	await dismiss()
	await click(m.context)
	test(GameManager.star_shards==shard_count and Expedition.rig_unlocked("Prospector"),"log collection single claim unlocks rig")
	await dismiss()
	await travel("dish")
	await click(m.context)
	await aim_array()
	test(Expedition.done("dish") and GameManager.can_prestige() and GameManager.token_preview()>=16,"first contact unlocks flight")
	await shot("04-contact")
	await click(m.comm_choices.get_child(-1))
	await travel("camp")
	await click(m.context)
	test(Expedition.gate==0,"optional race starts")
	timing=true
	for i in Expedition.RELAY_ROUTE.size():
		await click(m.context)
		if i==1: await click(m.glide_btn)
		for tick in 500:
			if Expedition.gate!=i: break
			await frames(1)
	timing=false
	test(Expedition.run_data().best>0 and not Expedition.run_data().ghost.is_empty(),"finished relay creates record and ghost")
	await dismiss()
	await click(m.tabs.Atlas)
	await shot("05-atlas")
	await click(m.atlas.log_tab)
	test(m.atlas.journal.get_child_count()>=1,"read archive")
	await click(m.tabs.Workshop)
	await click(m.subnav.Orbit)
	await click(m.pages.Orbit.depart)
	test(m.pages.Orbit.confirm.visible,"flight asks confirmation")
	m.pages.Orbit.confirm.get_ok_button().pressed.emit()
	await frames(204)
	test(GameManager.planet().name=="Mars" and Expedition.sector_name()=="Cinder Valley" and Expedition.run_data().done.is_empty(),"arrival resets sector mission")
	await shot("07-mars")
	test(Expedition.runs["0"].done.size()==4 and Expedition.rig=="Courier" and GameManager.prestige_tokens>=16,"archive rig and reward survive departure")
	SaveManager.save_game()
	SaveManager.load_game()
	test(Expedition.runs["0"].logs.size()==1 and Expedition.rig=="Courier","version two round trip")
	if DisplayServer.get_name()=="headless":
		for sector in range(1,6):
			await complete_world(sector)
		test(Expedition.contact_count()==6 and Expedition.rig_unlocked("Pathfinder"),"six-world campaign and Pathfinder qualification")
	frame_times.sort()
	if not frame_times.is_empty():
		print("RELAY frame intervals ms median=",frame_times[frame_times.size()/2]," 95th=",frame_times[floori(frame_times.size()*.95)]," frames=",frame_times.size())
	print("RESULT ",checks," checks / ",failures," failures")
	GameManager.settings.music=false
	AudioManager.sync_settings()
	await frames(15)
	get_tree().quit(1 if failures>0 else 0)

func complete_world(sector:int) -> void:
	test(Expedition.sector_number()==sector,"arrival at world "+str(sector))
	await travel("solar")
	await click(m.context)
	await restore_grid()
	test(m.comms.visible and Expedition.done("solar"),"restore sector power "+str(sector))
	await click(m.comm_choices.get_child(0))
	for id in ["rover","glass"]:
		await travel(id)
		await click(m.context)
		if id=="rover": await tune_signal()
		else: await brush_lens()
		test(Expedition.run_data().cargo==id,"recover "+id+" on "+str(sector))
		await dismiss()
		await travel("camp")
		await click(m.context)
		await dismiss()
	for id in Expedition.LOGS:
		await travel(id)
		await click(m.context)
		await dismiss()
	await travel("dish")
	await click(m.context)
	await aim_array()
	test(Expedition.done("dish") and Expedition.run_data().logs.size()==3,"sector first contact and three recordings "+str(sector))
	if sector==5:
		test(m.comm_title.text=="Network restored","final network dispatch")
		return
	await click(m.comm_choices.get_child(0))
	await click(m.pages.Orbit.depart)
	m.pages.Orbit.confirm.get_ok_button().pressed.emit()
	await frames(204)
