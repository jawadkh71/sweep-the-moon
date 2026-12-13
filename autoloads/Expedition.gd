extends Node

signal changed
signal transmission(title: String, message: String)
const MAP_SIZE := Vector2(1800, 1560)
const HOME := Vector2(840, 845)
const SYSTEMS := ["solar","rover","glass","dish"]
const LOGS := ["log1","log2","log3"]
const SITE := {
	"camp": {"name":"Meridian Outpost","pos":Vector2(749,887),"art":1,"size":133},
	"solar":{"name":"Solar Gantry","pos":Vector2(963,761),"art":2,"size":120},
	"rover":{"name":"Crawler Wreck","pos":Vector2(415,445),"art":3,"size":140},
	"glass":{"name":"Prism Hollow","pos":Vector2(1365,490),"art":5,"size":140},
	"dish":{"name":"Silent Array","pos":Vector2(1220,1210),"art":4,"size":165},
	"log1":{"name":"Cairn Nine","pos":Vector2(325,1050),"art":-1,"size":50},
	"log2":{"name":"Far Rim","pos":Vector2(945,275),"art":-1,"size":50},
	"log3":{"name":"Surveyor’s Rest","pos":Vector2(1490,960),"art":-1,"size":50}}
const SECTORS := ["Meridian Basin","Cinder Valley","Amber Drift","Ringfall Shelf","Pelagic Rift","Corona Reach"]
const DISPATCH := [
	"An answer rises from Mars. Someone kept the next station warm. The array sends you a landing corridor.",
	"The red dust carries glass from Jupiter. Your signal picks out a station drifting in its amber bands.",
	"A repeating pulse points beyond the clouds. The next receiver is hidden in Saturn’s ring shadow.",
	"The rings sing back a set of coordinates. A blue station is still listening at the edge of Neptune.",
	"The last carrier points inward. A shielded observatory is orbiting inside the solar corona.",
	"Six stations answer in sequence. For the first time since the blackout, every world can hear the others."]
const FRAGMENTS := [
	"The last shift left the airlock light on. The log ends with a promise: keep the array pointing home.",
	"Two parallel tracks cross the ridge. One crawler returned empty so the other could carry the lens.",
	"The signal was never a distress call. It was a roll call, waiting for every station to answer."]
const OUTER_LOGS := [
	["Iron dust sealed the relay box from the inside. The engineer scratched the access code into a boot sole.","The wreck travelled fifty kilometres after its pilot left. Its last instruction was to follow the sunrise.","Dawn lasted forty seconds here before the ridge swallowed it. The crew still logged a successful shift."],
	["The deck floats because the storm pushes upward. A hand-drawn arrow warns against switching off the lift fans.","Someone used the emergency radio to broadcast a violin lesson through twelve hours of cloud.","The aurora at this latitude obscures every instrument except the little copper compass."],
	["The ring shadow crossed the receiver twice. Each shadow silenced the same note in the beacon.","A cracked sample tube holds ice grains older than any of the relay stations.","The pilot signed the manifest with a drawing of two hands passing a lantern."],
	["Pressure flattened the outer dish. The surviving wire still points toward the Sun.","The buried coil stayed warm beneath the blue frost long after the station shut down.","The final chart is a mirror image. Read it against the ice and the last corridor appears."],
	["The shield shows five distinct scorch marks. Each belongs to an earlier attempt to complete the chain.","A tiny iris opens on the cold side of the shield. Through it, six pinpricks of light answer.","The watch log ends with six call signs, one for every station. There is room for a seventh."]]
func fragment(index:int, sector:int) -> String:
	return FRAGMENTS[index] if sector==0 else OUTER_LOGS[mini(sector,5)-1][index]

const PRIZES := {"solar":125.0,"rover":500.0,"glass":850.0,"dish":3500.0}
const RELAY_ROUTE := [Vector2(660,760),Vector2(480,610),Vector2(740,390),Vector2(1030,595),HOME]
var runs := {}
const RIGS := ["Field suit","Prospector","Courier","Pathfinder"]
var rig := "Field suit"
var target := "solar"
var location := HOME
var local_time := 0.0
var gate := -1
var race_elapsed := 0.0
var race_recording: Array = []
var _sample := 0.0

func _ready() -> void:
	GameManager.prestige_completed.connect(new_sector)

func reset() -> void:
	runs = {}
	rig = "Field suit"
	new_sector()

func new_sector() -> void:
	target = "solar"
	location = HOME
	gate = -1
	race_elapsed = 0
	race_recording.clear()
	local_time = 0
	changed.emit()

func sector_number() -> int:
	return mini(GameManager.prestige_count,5)

func sector_name() -> String:
	return SECTORS[sector_number()]

func contact_count() -> int:
	var worlds := {}
	for key in runs:
		if "dish" in runs[key].done: worlds[mini(int(key),5)] = true
	return worlds.size()

func run_data() -> Dictionary:
	var key := str(GameManager.prestige_count)
	if not runs.has(key):
		runs[key] = {"done":[],"cargo":"","logs":[],"best":0.0,"ghost":[]}
	return runs[key]

func snapshot() -> Dictionary:
	return {"runs":runs, "rig":rig, "target":target, "position":[location.x,location.y]}

func restore(data: Dictionary) -> void:
	runs = data.get("runs",{}).duplicate(true)
	rig = str(data.get("rig","Field suit"))
	if rig not in RIGS or not rig_unlocked(rig): rig="Field suit"
	gate = -1
	race_recording.clear()
	target = str(data.get("target","solar"))
	var pos: Array = data.get("position",[HOME.x,HOME.y])
	location = Vector2(float(pos[0]),float(pos[1])).clamp(Vector2(30,30),MAP_SIZE-Vector2(30,30))
	fix_target()

func valid(data: Variant) -> bool:
	if not data is Dictionary or not data.get("runs") is Dictionary or not data.get("position") is Array:
		return false
	if data.position.size() != 2 or not SITE.has(str(data.get("target",""))):
		return false
	for coord in data.position:
		if typeof(coord) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(coord)):
			return false
	for run in data.runs.values():
		if not run is Dictionary or not run.get("done") is Array or not run.get("logs") is Array:
			return false
		if run.get("cargo") not in ["","rover","glass"] or typeof(run.get("best")) not in [TYPE_INT,TYPE_FLOAT]:
			return false
		for id in run.done:
			if id not in SYSTEMS: return false
		for id in run.logs:
			if id not in LOGS: return false
		if not run.get("work",{}) is Dictionary: return false
		for site in run.get("work",{}):
			var puzzle:Variant=run.work[site]
			if site not in SYSTEMS or not puzzle is Dictionary: return false
			if not puzzle.get("angles") is Array or puzzle.angles.size()!=9: return false
			for angle in puzzle.angles:
				if not _within(angle,0,3) or float(angle)!=floorf(angle): return false
			if not puzzle.get("clean") is Dictionary or not _within(puzzle.get("dial"),0,1): return false
			if not _within(puzzle.get("locks"),0,2) or float(puzzle.locks)!=floorf(puzzle.locks): return false
		if not _within(run.get("integrity",100),0,100): return false
		if not _within(run.best,0,1e20): return false
		if not run.get("ghost") is Array: return false
		for coord in run.ghost:
			if not coord is Array or coord.size()!=2: return false
			for n in coord:
				if not _within(n,0,maxf(MAP_SIZE.x, MAP_SIZE.y)): return false
	return true

func _within(value:Variant, low:float, high:float) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value)) and float(value)>=low and float(value)<=high

func site_pos(id: String) -> Vector2:
	var raw: Vector2 = SITE[id].pos
	if id in ["solar","camp"]: return raw
	# Rotating the remote sites changes the route and the hazardous crossings on later planets.
	var offset := raw - MAP_SIZE/2
	return (MAP_SIZE/2 + offset.rotated(sector_number()*0.87)).clamp(Vector2(115,115),MAP_SIZE-Vector2(115,115))

func done(id: String) -> bool:
	return id in run_data().done

func available(id: String) -> bool:
	match id:
		"glass","rover": return done("solar")
		"dish": return done("glass") and done("rover")
	return true

func useful(id: String) -> bool:
	if id in LOGS: return id not in run_data().logs
	if id == "camp": return run_data().cargo != "" or done("dish")
	return available(id) and not done(id) and run_data().cargo == ""

func fix_target() -> void:
	if run_data().cargo != "":
		target = "camp"
	elif target == "" or not SITE.has(target) or not useful(target):
		target = "camp"
		for id in SYSTEMS:
			if useful(id):
				target = id
				break

func track(id: String) -> void:
	if SITE.has(id):
		target = id
		changed.emit()

func objective() -> String:
	if gate >= 0: return "Fly through gate %d of %d" % [gate+1, RELAY_ROUTE.size()]
	if run_data().cargo != "": return "Install the %s at outpost" % ("drive core" if run_data().cargo=="rover" else "prism lens")
	if not done("solar"): return "Restore the solar gantry"
	if not done("rover") and not done("glass"): return "Recover the drive core or prism lens"
	if not done("rover"): return "Recover the crawler drive core"
	if not done("glass"): return "Excavate the buried prism lens"
	if not done("dish"): return "Bring the silent array online"
	return "Launch to %s or run the relay" % GameManager.planet(1).name

func action_for(id: String) -> String:
	if id == "camp":
		if run_data().cargo != "": return "Install cargo"
		if done("dish"): return "Run relay"
		return "View atlas"
	if id in LOGS: return "Read log"
	if not available(id): return "Inspect site"
	if done(id): return "Inspect site"
	if run_data().cargo != "": return "Cargo full"
	return {"solar":"Wire gantry","rover":"Tune radio","glass":"Brush lens","dish":"Aim array"}.get(id,"Inspect")

func finish_site(id: String) -> bool:
	if id not in SYSTEMS or not useful(id) or location.distance_to(site_pos(id)) > 115:
		return false
	if id in ["rover","glass"]:
		run_data().cargo = id
		run_data().integrity = 100.0
		target = "camp"
		commit()
		transmission.emit("Cargo secured", "Drive core aboard. Return it to Meridian Outpost to activate a support rover." if id=="rover" else "Prism lens aboard. Bring it to the outpost to extend your survey pulse.")
	else:
		install(id)
	return true

func deliver() -> bool:
	var cargo := str(run_data().cargo)
	if cargo.is_empty() or location.distance_to(site_pos("camp")) > 115: return false
	var integrity:=float(run_data().get("integrity",100.0))
	var bonus:=12 if integrity>=90 else 6 if integrity>=65 else 2
	GameManager.star_shards+=bonus
	run_data()["last_delivery"]={"site":cargo,"integrity":integrity,"bonus":bonus}
	run_data().cargo = ""
	install(cargo)
	return true

func install(id: String) -> void:
	if done(id): return
	run_data().done.append(id)
	GameManager._credit(float(PRIZES[id]) * GameManager.token_multiplier())
	GameManager.star_shards += 15 if id == "dish" else 5
	if id == "solar" and GameManager.level("dust_bunny_robot") == 0:
		GameManager.levels.dust_bunny_robot = 1
		GameManager.recalculate()
		GameManager.upgrade_purchased.emit("dust_bunny_robot",1)
	fix_target()
	commit()
	match id:
		"solar": transmission.emit("Power restored","A collector rolls off the gantry. Two signals have appeared. Choose the wreck for a faster rover, or the hollow for a stronger scanner.")
		"rover": transmission.emit("Crawler online","The support rover now follows you. Travel speed rises 25% and your glide recharges faster. The Courier rig is ready in the workshop.\n\n"+delivery_result())
		"glass": transmission.emit("Optics restored","The prism doubles your scan reach. Survey pulses now draw nearby mineral pockets into your suit.\n\n"+delivery_result())
		"dish":
			var message:String=DISPATCH[sector_number()]
			if sector_number()==5 and contact_count()<6:
				message="The coronal receiver answers. Your flight archive now holds %d planetary contacts." % contact_count()
			transmission.emit("Network restored" if contact_count()==6 else "First contact",message)

func read_log(id: String) -> void:
	if id not in LOGS or location.distance_to(site_pos(id))>115: return
	var index := LOGS.find(id)
	if id not in run_data().logs:
		run_data().logs.append(id)
		GameManager.star_shards += 8
		fix_target()
		commit()
	transmission.emit(SITE[id].name, fragment(index,sector_number()))

func commit() -> void:
	GameManager.dust_changed.emit()
	changed.emit()
	GameManager.save_requested.emit()

func delivery_result() -> String:
	var record:Dictionary=run_data().get("last_delivery",{})
	return "Cargo integrity  %d%%    ·    +%d delivery shards" % [roundi(record.get("integrity",100)),int(record.get("bonus",0))]

func rig_unlocked(choice:String) -> bool:
	if choice=="Field suit": return true
	var recordings:=0
	var contacts:=0
	for run in runs.values():
		recordings+=run.logs.size()
		if "dish" in run.done: contacts+=1
		if choice=="Courier" and "rover" in run.done: return true
	return (choice=="Prospector" and recordings>=1) or (choice=="Pathfinder" and recordings>=6 and contacts>=2)

func equip_rig(choice:String) -> void:
	if choice in RIGS and rig_unlocked(choice):
		rig=choice
		commit()

func start_race() -> void:
	if not done("dish") or location.distance_to(site_pos("camp"))>115 or gate>=0: return
	gate=0
	race_elapsed=0
	_sample=0
	race_recording=[[location.x,location.y]]
	changed.emit()

func race_tick(delta: float) -> void:
	if gate<0: return
	race_elapsed+=delta
	_sample+=delta
	if _sample>=0.25:
		_sample=fmod(_sample,0.25)
		if race_recording.size()<1500: race_recording.append([location.x,location.y])
	if location.distance_to(RELAY_ROUTE[gate])>46: return
	gate+=1
	if gate < RELAY_ROUTE.size():
		AudioManager.play("gate")
		changed.emit()
		return
	gate=-1
	var best := float(run_data().best)
	var record := best<=0 or race_elapsed<best
	if record:
		run_data().best=race_elapsed
		run_data().ghost=race_recording.duplicate(true)
		GameManager.star_shards+=10
	commit()
	transmission.emit("Relay complete · %.1f s" % race_elapsed,"New personal best. Your flight trace is saved for the next run. +10 shards." if record else "Personal best  %.1f s. Follow your ghost and use glide on the long straights." % best)
