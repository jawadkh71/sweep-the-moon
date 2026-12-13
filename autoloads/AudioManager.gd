extends Node

const CUES := ["sweep","upgrade_buy","prestige","dust_tick","button_click","ad_reward","gate","scan","discovery","glide"]
var music := AudioStreamPlayer.new()
var players := {}
var _tick := 0.0

func _ready() -> void:
	music.name = "Music"
	music.stream = load("res://audio/night_signal.ogg")
	music.volume_db = -7
	add_child(music)
	for cue in CUES:
		var player := AudioStreamPlayer.new()
		player.name = cue
		player.stream = load("res://audio/%s.wav" % cue)
		player.volume_db = -11 if cue in ["sweep","button_click","dust_tick"] else -4
		player.max_polyphony = 4
		add_child(player)
		players[cue] = player
	music.finished.connect(sync_settings)
	GameManager.upgrade_purchased.connect(func(_id, _count): play("upgrade_buy"))
	GameManager.prestige_completed.connect(func(): play("prestige"))
	sync_settings()

func _process(delta: float) -> void:
	if GameManager.dust_per_second > 0.0 and not GameManager.suspended:
		_tick += delta
		if _tick >= 5.0:
			_tick = 0.0
			play("dust_tick")

func sync_settings() -> void:
	if DisplayServer.get_name()=="headless": return
	if not GameManager.settings.music:
		music.stop()
	elif music.stream and not music.playing:
		music.play()
	if not GameManager.settings.sound:
		for player in players.values():
			player.stop()

func play(cue: String) -> void:
	if DisplayServer.get_name()=="headless": return
	var player: AudioStreamPlayer = players.get(cue)
	if GameManager.settings.sound and player and player.stream:
		player.play()

func _exit_tree() -> void:
	if is_instance_valid(music): music.stop()
