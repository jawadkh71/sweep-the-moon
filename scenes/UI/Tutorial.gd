extends PanelContainer

const U:=preload("res://scenes/UI/HUD.gd")
var phase:Label
var goal:Label
var hint:Label
var bar:ProgressBar
var guided:=false

func _ready() -> void:
	add_theme_stylebox_override("panel",U.box(U.PANEL,U.EDGE,10,9))
	var col:=U.column(1)
	add_child(col)
	phase=U.bold(U.label("",11,U.GOLD))
	col.add_child(phase)
	goal=U.bold(U.label("",17))
	goal.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(goal)
	hint=U.note("")
	col.add_child(hint)
	bar=U.progress()
	col.add_child(bar)
	Expedition.changed.connect(refresh)
	refresh()

func refresh() -> void:
	var data:=Expedition.run_data()
	var completed:int=data.done.size()
	phase.text="MERIDIAN OBSERVATORY     %d / 4 SYSTEMS" % completed
	goal.text=Expedition.objective()
	if Expedition.gate>=0:
		var best:float=data.best
		hint.text="Flight  %.1f s    ·    %s" % [Expedition.race_elapsed,"Best %.1f s" % best if best>0 else "Set a course record"]
	elif completed==0:
		hint.text="Tap the ground to travel, or drag to steer. Follow the gold marker."
	elif data.cargo!="":
		hint.text="Sled integrity %d%%. Skirt ion drifts or glide through to protect the shipment." % roundi(data.get("integrity",100))
	elif completed==1: hint.text="Choose a recovery site in the atlas. Both paths advance the mission."
	elif completed==2: hint.text="One more subsystem will bring the array within reach."
	elif completed==3: hint.text="The antenna has power, a drive core and optics. It needs a signal lock."
	else: hint.text="Depart from Orbit in the workshop, or race your ghost at the outpost."
	bar.max_value=4
	bar.value=completed
