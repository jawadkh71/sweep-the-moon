extends Node

const SAVE := "user://mission-v1.json"
const BACKUP := "user://mission-v1.backup"
const TEMP := "user://mission-v1.tmp"
const VERSION := 2
var write_locked := false
var warning := ""
var _elapsed := 0.0
var _paused_at := 0
var _started := false

func _ready() -> void:
	GameManager.save_requested.connect(save_game)
	load_game()
	_started = true

func _process(delta: float) -> void:
	if GameManager.suspended:
		return
	_elapsed += delta
	if _elapsed >= float(GameManager.balance.auto_save_interval):
		save_game()

func _now() -> int:
	return int(Time.get_unix_time_from_system())

func snapshot() -> Dictionary:
	var g := GameManager
	return {"version": VERSION, "expedition": Expedition.snapshot(), "moon_dust": g.moon_dust, "star_shards": g.star_shards,
		"prestige_tokens": g.prestige_tokens, "prestige_count": g.prestige_count,
		"dust_collected": g.dust_collected, "total_taps": g.total_taps,
		"boost_timer": g.boost_timer, "levels": g.levels, "settings": g.settings,
		"owned": g.owned, "active_skin": g.active_skin, "tutorial_complete": g.tutorial_complete,
		"last_close_timestamp": _paused_at if _paused_at else _now()}

func _valid(record: Variant) -> bool:
	if not record is Dictionary:
		return false
	var version: Variant = record.get("version")
	if typeof(version) not in [TYPE_INT, TYPE_FLOAT] or (version != 1 and version != VERSION):
		return false
	if record.version == VERSION and not Expedition.valid(record.get("expedition")):
		return false
	for key in ["moon_dust","star_shards","prestige_tokens","prestige_count","dust_collected","total_taps","boost_timer","last_close_timestamp"]:
		var val: Variant = record.get(key)
		if not (val is float or val is int) or not is_finite(float(val)) or float(val) < 0:
			return false
	for key in ["levels","settings","active_skin"]:
		if not record.get(key) is Dictionary:
			return false
	if not record.get("owned") is Array or not record.get("tutorial_complete") is bool:
		return false
	for key in ["music", "sound", "notifications"]:
		if not record.settings.get(key) is bool:
			return false
	for kind in ["broom", "suit"]:
		var found := false
		for item in GameManager.shop_items:
			if item.type == kind and item.id == record.active_skin.get(kind) and item.id in record.owned:
				found = true
		if not found:
			return false
	for item in GameManager.upgrades:
		var lv: Variant = record.levels.get(item.id, 0)
		if not (lv is int or lv is float) or float(lv) != floorf(float(lv)) or lv < 0 or lv > item.max_level:
			return false
	return true

func load_game() -> void:
	var exists := false
	for path in [SAVE, TEMP, BACKUP]:
		if not FileAccess.file_exists(path):
			continue
		exists = true
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(path)) != OK:
			continue
		var r: Variant = parser.data
		if r is Dictionary and float(r.get("version", 0)) > VERSION:
			break
		if not _valid(r):
			continue
		var g := GameManager
		g.moon_dust = r.moon_dust
		g.star_shards = int(r.star_shards)
		g.prestige_tokens = r.prestige_tokens
		g.prestige_count = int(r.prestige_count)
		g.dust_collected = r.dust_collected
		g.total_taps = int(r.total_taps)
		g.boost_timer = r.boost_timer
		g.levels = r.levels
		g.settings = r.settings
		g.owned = r.owned
		g.active_skin = r.active_skin
		g.tutorial_complete = r.tutorial_complete
		Expedition.restore(r.get("expedition", {}))
		g.recalculate()
		g.collect_offline(float(_now() - int(r.last_close_timestamp)))
		if path != SAVE and FileAccess.file_exists(SAVE):
			var orphan := SAVE + ".damaged-" + str(Time.get_ticks_usec())
			if DirAccess.rename_absolute(SAVE, orphan) != OK:
				write_locked = true
		save_game()
		return
	if exists:
		write_locked = true
		warning = "Save could not be read. Saving is paused. Reset in Settings to start fresh."

func save_game() -> bool:
	_elapsed = 0
	if write_locked:
		return false
	var stream := FileAccess.open(TEMP, FileAccess.WRITE)
	if stream == null:
		return _io_failure()
	stream.store_string(JSON.stringify(snapshot(), "", true, true))
	stream.flush()
	var err := stream.get_error()
	stream.close()
	if err != OK:
		return _io_failure()
	if FileAccess.file_exists(SAVE):
		if FileAccess.file_exists(BACKUP) and DirAccess.remove_absolute(BACKUP) != OK:
			return _io_failure()
		if DirAccess.rename_absolute(SAVE, BACKUP) != OK:
			return _io_failure()
	if DirAccess.rename_absolute(TEMP, SAVE) != OK:
		return _io_failure()
	return true

func _io_failure() -> bool:
	warning = "Could not write your save. Check available storage."
	GameManager.notice.emit(warning)
	return false

func reset_save(confirmation: String) -> bool:
	if confirmation != "RESET":
		return false
	# Move previous generations aside until the replacement has been committed.
	var moved := {}
	for path in [SAVE, BACKUP, TEMP]:
		if FileAccess.file_exists(path):
			var archived := str(path) + ".reset-" + str(Time.get_ticks_usec())
			if DirAccess.rename_absolute(path, archived) != OK:
				for old_path in moved:
					DirAccess.rename_absolute(moved[old_path], old_path)
				return false
			moved[path] = archived
	GameManager.fresh()
	Expedition.reset()
	write_locked = false
	warning = ""
	if not save_game():
		for old_path in moved:
			DirAccess.rename_absolute(moved[old_path], old_path)
		load_game()
		return false
	for old_path in moved:
		DirAccess.remove_absolute(moved[old_path])
	GameManager.appearance_changed.emit()
	GameManager.dust_changed.emit()
	return true

func _notification(what: int) -> void:
	if not _started:
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			if not _paused_at:
				_paused_at = _now()
				GameManager.suspended = true
				save_game()
		NOTIFICATION_APPLICATION_RESUMED:
			if _paused_at:
				var earned := GameManager.collect_offline(_now() - _paused_at)
				_paused_at = 0
				GameManager.suspended = false
				save_game()
				if earned >= 1:
					GameManager.notice.emit("Collectors brought back %s dust" % GameManager.fmt(earned))
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST:
			if what == NOTIFICATION_WM_CLOSE_REQUEST:
				save_game()
