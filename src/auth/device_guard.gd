## One device per account, on the phone's side. While the game is open it
## asks the server every [member AuthConfig.device_check_seconds] (and when
## the app comes back to the front) whether this device still holds the
## account. Once the account has signed in on another device it signs out
## here, shows "Akunmu dipakai di perangkat lain" over whatever screen is
## up, and its one button goes back to the title screen, where the next
## tap asks to sign in again.
##
## Runs as the SessionGuard autoload (project.godot). Off with the mock
## backend, with [member AuthConfig.single_device] off, headless (tests,
## exports) and with --no-session-guard (screenshot runs).
##
## The server side (who holds the account, and refusing room and score
## calls from a replaced session) is
## supabase/migrations/20261203060000_single_device.sql.
##
## Example (a service that got 'session_replaced' from the server):
##   var guard := tree.root.get_node_or_null(DeviceGuard.NODE_PATH)
##   if guard: guard.check_now()
class_name DeviceGuard
extends Node

## Emitted after the sign-out, before the alert is answered.
signal signed_out_elsewhere(device_name: String)

const NODE_PATH := "/root/SessionGuard"
const AUTH_CONFIG_PATH := "res://assets/data/auth_config.tres"
const SKIP_ARG := "--no-session-guard"
const PREVIEW_ARG := "--device-out-preview"
## Checks closer together than this are skipped (resume + timer at once).
const MIN_GAP_MSEC := 3000
## Above every screen, dialog and toast.
const ALERT_LAYER := 120

var config: AuthConfig
## This guard's own copy, read from disk before every check (screens keep
## their own copies and save token refreshes there).
var store: AccountStore
var service: SupabaseAuthService

var _timer: Timer
var _checking := false
var _last_check_msec := -MIN_GAP_MSEC
var _alert_layer: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		# Dev: the alert alone, nobody signed out (screenshots).
		if arg.begins_with(PREVIEW_ARG):
			config = load(AUTH_CONFIG_PATH)
			_show_alert.call_deferred(arg.trim_prefix(PREVIEW_ARG).trim_prefix("="))
			return
	if DisplayServer.get_name() == "headless" or SKIP_ARG in OS.get_cmdline_user_args():
		return
	config = load(AUTH_CONFIG_PATH)
	if config == null or config.use_mock or not config.single_device:
		return
	store = AccountStore.new()
	store.load_from_disk()
	service = SupabaseAuthService.new(config, store, get_tree())
	_timer = Timer.new()
	_timer.wait_time = config.device_check_seconds
	_timer.timeout.connect(check_now)
	add_child(_timer)
	_timer.start()
	get_tree().create_timer(config.device_check_first_delay).timeout.connect(check_now)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		# Deferred: this notification walks the tree, and the request's
		# HTTPRequest node cannot be added to it until the walk is over.
		check_now.call_deferred()


## Asks the server now (unless a check ran moments ago, one is under way,
## or nobody is signed in). Safe to call from anywhere.
func check_now() -> void:
	if service == null or _checking or _alert_layer != null:
		return
	var now := Time.get_ticks_msec()
	if now - _last_check_msec < MIN_GAP_MSEC:
		return
	store.load_from_disk()
	if not AuthServices.has_session(service, store):
		return
	_checking = true
	_last_check_msec = now
	var uid := store.uid
	var answer: Dictionary = await service.device_status()
	_checking = false
	# Signed out (or into another account) while the answer was on its way.
	store.load_from_disk()
	if store.uid != uid:
		return
	if answer.get("state") == SupabaseAuthService.DeviceState.REPLACED:
		_sign_out_here(String(answer.get("device_name", "")))


## True while the "signed in elsewhere" alert is up.
func showing_alert() -> bool:
	return _alert_layer != null


func _sign_out_here(device_name: String) -> void:
	service.sign_out()
	signed_out_elsewhere.emit(device_name)
	_show_alert(device_name)


func _show_alert(device_name: String) -> void:
	_alert_layer = CanvasLayer.new()
	_alert_layer.layer = ALERT_LAYER
	add_child(_alert_layer)
	var where := device_name if not device_name.is_empty() else tr("UI_DEVICE_OUT_UNKNOWN")
	var alert := PlayConfirm.new(PlayConfirm.Look.NORMAL, PlayIcon.Kind.LOGOUT,
			"UI_DEVICE_OUT_TITLE", tr("UI_DEVICE_OUT_BODY").format({"device": where}), "UI_DEVICE_OUT_GO")
	alert.alert_only()
	alert.accessibility_live = AccessibilityServer.LIVE_ASSERTIVE
	alert.confirmed.connect(func() -> void:
		_alert_layer.queue_free()
		_alert_layer = null
		FrontNav.open_title(get_tree()))
	_alert_layer.add_child(alert)
