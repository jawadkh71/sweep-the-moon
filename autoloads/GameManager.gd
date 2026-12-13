extends Node

signal dust_changed
signal upgrade_purchased(id: String, quantity: int)
signal prestige_completed
signal boost_started
signal swept(amount: float)
signal appearance_changed
signal save_requested
signal notice(message: String)

const LIMIT := 1.0e240
const SUFFIXES := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "De"]
var upgrades: Array
var planets: Array
var shop_items: Array
var balance: Dictionary
var moon_dust := 0.0
var star_shards := 0
var prestige_tokens := 0.0
var prestige_count := 0
var dust_per_tap := 1.0
var dust_per_second := 0.0
var income_multiplier := 1.0
var boost_active := false
var boost_timer := 0.0
var dust_collected := 0.0
var total_taps := 0
var levels := {}
var owned: Array = []
var active_skin := {}
var settings := {}
var tutorial_complete := false
var offline_earned := 0.0
var suspended := false
var _pulse := 0.0

func _ready() -> void:
	upgrades = _data("upgrades")
	planets = _data("planets")
	shop_items = _data("shop_items")
	balance = _data("balance")
	fresh()

func _data(file: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))

func fresh() -> void:
	moon_dust = 0.0
	star_shards = 0
	prestige_tokens = 0.0
	prestige_count = 0
	total_taps = 0
	dust_collected = 0.0
	boost_timer = 0.0
	offline_earned = 0.0
	levels = {}
	owned = ["wooden_broom", "default_suit"]
	active_skin = {"broom": "wooden_broom", "suit": "default_suit"}
	settings = {"music": true, "sound": true, "notifications": false}
	tutorial_complete = false
	recalculate()

func _process(delta: float) -> void:
	if suspended:
		return
	_advance(delta, delta)
	_pulse += delta
	if _pulse >= 0.1:
		_pulse = fmod(_pulse, 0.1)
		dust_changed.emit()

func _advance(earning_time: float, elapsed: float) -> float:
	var boosted_time := minf(boost_timer, earning_time)
	var amount := minf(LIMIT, dust_per_second * (earning_time + boosted_time * (float(balance.boost_multiplier) - 1.0)))
	_credit(amount)
	boost_timer = maxf(0.0, boost_timer - elapsed)
	boost_active = boost_timer > 0.0
	return amount

func collect_offline(elapsed: float) -> float:
	var seconds := maxf(elapsed, 0.0)
	offline_earned = _advance(minf(seconds, float(balance.offline_cap_hours) * 3600.0), seconds)
	return offline_earned

func _credit(amount: float) -> void:
	moon_dust = minf(LIMIT, moon_dust + amount)
	dust_collected = minf(LIMIT, dust_collected + amount)

func boost_factor() -> float:
	return float(balance.boost_multiplier) if boost_active else 1.0

func sweep() -> float:
	var amount := minf(LIMIT, dust_per_tap * boost_factor())
	if suspended:
		return 0.0
	_credit(amount)
	total_taps += 1
	if total_taps % int(balance.taps_per_shard_bonus) == 0:
		star_shards += int(balance.shards_per_tap_bonus)
		notice.emit("+%d Star Shards for %d sweeps!" % [int(balance.shards_per_tap_bonus), int(balance.taps_per_shard_bonus)])
		save_requested.emit()
	swept.emit(amount)
	return amount

func token_multiplier() -> float:
	return exp(minf(log(LIMIT), prestige_tokens * log(float(balance.token_multiplier_per_token))))

func recalculate() -> void:
	var tap := 1.0
	var auto := 0.0
	income_multiplier = token_multiplier()
	for item in upgrades:
		var lv := level(item.id)
		match item.type:
			"manual":
				tap *= pow(float(item.effect.tap_multiplier), lv)
			"collector":
				auto += float(item.effect.base_dps) * lv
			"global":
				income_multiplier = minf(LIMIT, income_multiplier * pow(float(item.effect.multiplier), lv))
	dust_per_tap = minf(LIMIT, tap * income_multiplier)
	dust_per_second = minf(LIMIT, auto * income_multiplier)
	boost_active = boost_timer > 0.0

func level(id: String) -> int:
	return int(levels.get(id, 0))

func unlocked(item: Dictionary) -> bool:
	return dust_collected >= float(item.unlock_requirement)

func price(item: Dictionary, lv: int) -> float:
	return ceilf(float(item.base_cost) * pow(float(item.get("cost_scale", balance.cost_scale_default)), lv))

func quote(item: Dictionary, bulk: bool) -> Dictionary:
	var lv := level(item.id)
	var count := 0
	var cost := 0.0
	if unlocked(item):
		while lv + count < int(item.max_level):
			var next := price(item, lv + count)
			if next + cost > moon_dust:
				break
			cost += next
			count += 1
			if not bulk:
				break
	return {"count": count, "cost": cost if count else price(item, lv)}

func purchase(id: String, bulk: bool) -> bool:
	for item in upgrades:
		if item.id != id:
			continue
		var offer := quote(item, bulk)
		if offer.count == 0:
			return false
		moon_dust -= float(offer.cost)
		levels[id] = level(id) + int(offer.count)
		recalculate()
		upgrade_purchased.emit(id, int(offer.count))
		dust_changed.emit()
		save_requested.emit()
		return true
	return false

func token_preview() -> float:
	var science := 16.0 + Expedition.sector_number() * 4 if Expedition.done("dish") else 0.0
	return maxf(science, floorf(sqrt(dust_collected / float(balance.prestige_token_divisor))))

func can_prestige() -> bool:
	return Expedition.done("dish") or dust_collected >= float(balance.prestige_requirement)

func prestige() -> bool:
	if not can_prestige():
		return false
	prestige_tokens = minf(LIMIT, prestige_tokens + token_preview())
	prestige_count += 1
	moon_dust = 0.0
	dust_collected = 0.0
	levels.clear()
	tutorial_complete = true
	recalculate()
	prestige_completed.emit()
	dust_changed.emit()
	save_requested.emit()
	return true

func planet(ahead := 0) -> Dictionary:
	return planets[mini(prestige_count + ahead, planets.size() - 1)]

func start_boost() -> void:
	boost_timer = float(balance.boost_duration_seconds)
	boost_active = true
	boost_started.emit()
	dust_changed.emit()
	save_requested.emit()

func equip(id: String) -> bool:
	for item in shop_items:
		if item.id != id:
			continue
		if id not in owned:
			if star_shards < int(item.cost):
				return false
			star_shards -= int(item.cost)
			owned.append(id)
		active_skin[item.type] = id
		appearance_changed.emit()
		dust_changed.emit()
		save_requested.emit()
		return true
	return false

func skin_color(kind: String) -> Color:
	for item in shop_items:
		if item.id == active_skin[kind]:
			return Color(item.color)
	return Color.WHITE

func finish_tutorial() -> void:
	tutorial_complete = true
	save_requested.emit()

static func _decimal(value: float) -> String:
	var number := "%.2f" % value
	return number.trim_suffix("0").trim_suffix("0").trim_suffix(".")

static func fmt(value: float, show_fraction := false) -> String:
	var n := absf(value)
	var sign_text := "-" if value < 0 else ""
	var group := 0
	while n >= 1000.0 and group < SUFFIXES.size():
		n /= 1000.0
		group += 1
	if group >= SUFFIXES.size():
		var exponent := floori(log(absf(value)) / log(10.0) + 1e-10)
		return "%s%se%d" % [sign_text, _decimal(absf(value) / pow(10.0, exponent)), exponent]
	if group == 0:
		return sign_text + (_decimal(n) if show_fraction else str(floori(n)))
	return sign_text + _decimal(n) + SUFFIXES[group]
