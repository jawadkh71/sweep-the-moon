extends Node

const CHANNEL := "lunar_collectors"
const REMINDERS := {7200: "Your moon needs sweeping! 🌙", 28800: "Your collectors are full!"}
var scheduler: Variant
var data_script: Variant
var channel_script: Variant

func _ready() -> void:
	if OS.get_name() not in ["Android", "iOS"]:
		return
	var scheduler_script := optional_class("NotificationScheduler")
	data_script = optional_class("NotificationData")
	channel_script = optional_class("NotificationChannel")
	if scheduler_script == null or data_script == null or channel_script == null:
		return
	scheduler = scheduler_script.new()
	if scheduler.has_signal("initialization_completed"):
		scheduler.connect("initialization_completed", _initialized)
	if scheduler.has_signal("permission_denied"):
		scheduler.connect("permission_denied", _denied)
	add_child(scheduler)
	cancel()

static func optional_class(class_id: String) -> Script:
	for entry in ProjectSettings.get_global_class_list():
		if entry["class"] == class_id:
			return load(entry.path) as Script
	return null

func _initialized(_result: Variant = null) -> void:
	cancel()

func _denied(_detail: Variant = null) -> void:
	GameManager.settings.notifications = false
	GameManager.save_requested.emit()
	GameManager.notice.emit("Reminders are off. Allow notifications in device settings.")

func set_enabled(enabled: bool) -> void:
	GameManager.settings.notifications = enabled
	if not enabled:
		cancel()
	elif scheduler and not scheduler.has_post_notifications_permission():
		scheduler.request_post_notifications_permission()
	elif not scheduler:
		GameManager.notice.emit("Local reminders require the mobile notification plugin.")
	GameManager.save_requested.emit()

func cancel() -> void:
	if scheduler:
		for id in REMINDERS:
			scheduler.cancel(id)

func schedule() -> void:
	if not scheduler or not GameManager.settings.notifications or not scheduler.has_post_notifications_permission():
		return
	cancel()
	if OS.get_name() == "Android":
		var channel: Variant = channel_script.new()
		channel.set_id(CHANNEL).set_name("Collector reminders").set_description("Lunar shift reminders").set_importance(3)
		scheduler.create_notification_channel(channel)
	for id in REMINDERS:
		var data: Variant = data_script.new()
		data.set_id(id).set_channel_id(CHANNEL).set_title("Sweep the Moon").set_content(REMINDERS[id]).set_delay(id)
		if OS.get_name() == "Android":
			data.set_small_icon_name("ic_moon_notification")
		scheduler.schedule(data)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		schedule()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		cancel()
