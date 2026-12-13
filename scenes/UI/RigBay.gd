extends VBoxContainer

const U:=preload("res://scenes/UI/HUD.gd")
const DETAILS:={
	"Field suit":["Standard sweep pack, pulse scanner and glide jets.","Issued at landing."],
	"Prospector":["Pulse cooldown drops to 3.5 seconds. Scans magnetize nearby pockets, even before the lens is installed.","Recover any field recording."],
	"Courier":["Glide recharges in 2 seconds. A shielded tow line reduces damage to cargo in ion drifts by 75%.","Recover and install a crawler drive core."],
	"Pathfinder":["Combines the Courier jets and cargo shield with a faster, 215 m mineral scanner.","Restore two arrays and archive six recordings."]}
var buttons:={}
var progress_text:Label

func _ready() -> void:
	U.heading(self,"Rig bay")
	var body:=U.scroll_body(self)
	progress_text=U.note("")
	body.add_child(progress_text)
	for rig in Expedition.RIGS:
		var card:=U.panel(body)
		card.add_child(U.bold(U.label(rig,18,U.GOLD)))
		card.add_child(U.note(DETAILS[rig][0]))
		card.add_child(U.note(DETAILS[rig][1]))
		var b:=U.button("",func(): Expedition.equip_rig(rig); refresh())
		card.add_child(b)
		buttons[rig]=b
	refresh()

func refresh() -> void:
	var logged:=0
	var restored:=0
	for run in Expedition.runs.values():
		logged+=run.logs.size()
		if "dish" in run.done: restored+=1
	progress_text.text="Your rig travels with you.    %d signals restored  ·  %d recordings" % [restored,logged]
	for rig in Expedition.RIGS:
		var equipped:bool=Expedition.rig==rig
		var ready:bool=Expedition.rig_unlocked(rig)
		buttons[rig].text="Equipped" if equipped else "Equip rig" if ready else "Locked"
		buttons[rig].disabled=equipped or not ready
