class_name SteamService
## The only code that talks to Steam. It uses the GodotSteam GDExtension
## (the "Steam" engine singleton) when that addon is installed and the game
## was started by the Steam client, and does nothing otherwise: in the GitHub
## build, the Web build and the headless tests every call is a safe no-op.
## The addon is looked up at run time, so this script parses without it.
## See docs/decisions/0003-steam-integration-godotsteam.md.

## Steam app id. 480 is Valve's public test app ("Spacewar"); replace it with
## RRS's own id once the Steamworks account has one.
const APP_ID := 480

static var _steam: Object = null
static var _started := false


## Connects to Steam once; later calls do nothing. Adds a small node to `tree`
## that pumps Steam's callbacks every frame. Returns true when Steam is running.
static func start(tree: SceneTree) -> bool:
	if _started:
		return is_running()
	_started = true
	if not Engine.has_singleton("Steam"):
		return false
	# The Steam client sets these when it starts the game; set them for runs
	# started outside Steam so the SDK knows which app this is.
	if OS.get_environment("SteamAppId").is_empty():
		OS.set_environment("SteamAppId", str(APP_ID))
		OS.set_environment("SteamGameId", str(APP_ID))
	var steam := Engine.get_singleton("Steam")
	var result: Variant = steam.call("steamInitEx")
	if not (result is Dictionary and int((result as Dictionary).get("status", -1)) == 0):
		push_warning("Steam not started: %s" % str(result))
		return false
	_steam = steam
	var pump := _CallbackPump.new()
	pump.name = "SteamCallbacks"
	pump.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(pump)
	return true


## True after `start` connected to a running Steam client.
static func is_running() -> bool:
	return _steam != null


## The player's Steam name, or "" when Steam isn't running.
static func player_name() -> String:
	return str(_steam.call("getPersonaName")) if _steam else ""


## True when Steam reports a Steam Deck. False when Steam isn't running.
static func on_steam_deck() -> bool:
	return bool(_steam.call("isSteamRunningOnSteamDeck")) if _steam else false


## Runs Steam's callbacks once per frame, also while the game is paused.
class _CallbackPump extends Node:
	func _process(_delta: float) -> void:
		if SteamService._steam:
			SteamService._steam.call("run_callbacks")
