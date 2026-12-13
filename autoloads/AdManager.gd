extends Node

signal availability_changed
# Poing Studios 4.x API. Supply Android ad-unit IDs in Project Settings.
const TYPES := ["MobileAds", "RewardedAdLoader", "RewardedAdLoadCallback",
	"InterstitialAdLoader", "InterstitialAdLoadCallback", "FullScreenContentCallback",
	"OnUserEarnedRewardListener", "AdRequest", "AdView", "AdSize", "AdPosition"]
var api := {}
var ads := {}
var unit_ids := {}
var loading := {}
var banner: Variant
var pending := ""
var busy := false
var _session := 0
var _last_interstitial := -1

func _ready() -> void:
	GameManager.prestige_completed.connect(_after_prestige)
	if OS.get_name() != "Android":
		return
	for kind in ["rewarded", "interstitial", "banner"]:
		unit_ids[kind] = ProjectSettings.get_setting("moon_ads/" + kind, "")
	if unit_ids.values().all(func(id): return str(id).is_empty()):
		return
	for type_name in TYPES:
		var script := NotificationManager.optional_class(type_name)
		if not script:
			return
		api[type_name] = script
	api.MobileAds.initialize()
	_load_full("rewarded")
	_load_full("interstitial")

func _load_full(kind: String) -> void:
	if api.size() != TYPES.size() or str(unit_ids.get(kind, "")).is_empty() or loading.has(kind) or ads.has(kind):
		return
	loading[kind] = true
	var family := "Rewarded" if kind == "rewarded" else "Interstitial"
	var callback: Variant = api[family + "AdLoadCallback"].new()
	callback.on_ad_loaded = func(ad):
		loading.erase(kind)
		ads[kind] = ad
		availability_changed.emit()
	callback.on_ad_failed_to_load = func(_error):
		loading.erase(kind)
		availability_changed.emit()
		get_tree().create_timer(45).timeout.connect(_load_full.bind(kind))
	api[family + "AdLoader"].new().load(unit_ids[kind], api.AdRequest.new(), callback)

func reward_ready() -> bool:
	return ads.has("rewarded") and not busy

func request_reward(kind: String) -> bool:
	if kind not in ["shards", "boost"] or not reward_ready():
		return false
	if kind == "boost" and GameManager.boost_active:
		return false
	pending = kind
	_session += 1
	var request_id := _session
	var listener: Variant = api.OnUserEarnedRewardListener.new()
	listener.on_user_earned_reward = func(_reward): _earned(request_id)
	_show("rewarded", listener)
	return true

func _earned(request_id: int) -> void:
	if request_id != _session or pending.is_empty():
		return
	var reward := pending
	pending = ""
	if reward == "boost":
		GameManager.start_boost()
		GameManager.notice.emit("Double income for 30 minutes")
	else:
		GameManager.star_shards += int(GameManager.balance.ad_star_shards_reward)
		GameManager.dust_changed.emit()
		GameManager.save_requested.emit()
		GameManager.notice.emit("+50 Star Shards")
	AudioManager.play("ad_reward")

func _show(kind: String, listener: Variant = null) -> void:
	var ad: Variant = ads[kind]
	ads.erase(kind)
	busy = true
	var finished := func():
		pending = ""
		busy = false
		ad.destroy()
		_load_full(kind)
		availability_changed.emit()
	var callback: Variant = api.FullScreenContentCallback.new()
	callback.on_ad_dismissed_full_screen_content = finished
	callback.on_ad_failed_to_show_full_screen_content = func(_error): finished.call()
	ad.full_screen_content_callback = callback
	availability_changed.emit()
	if listener:
		ad.show(listener)
	else:
		ad.show()

func _after_prestige() -> void:
	if _last_interstitial == GameManager.prestige_count:
		return
	_last_interstitial = GameManager.prestige_count
	if ads.has("interstitial") and not busy:
		_show("interstitial")

func set_banner(wanted: bool) -> void:
	if not wanted:
		if banner:
			banner.destroy()
			banner = null
		return
	if banner or api.size() != TYPES.size() or str(unit_ids.get("banner", "")).is_empty():
		return
	banner = api.AdView.new(unit_ids.banner, api.AdSize.BANNER, api.AdPosition.Values.BOTTOM)
	banner.load_ad(api.AdRequest.new())
