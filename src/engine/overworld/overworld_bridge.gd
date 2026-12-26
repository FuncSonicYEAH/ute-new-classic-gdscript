class_name OverworldBridge
extends RefCounted
## Adapter between the ported overworld objects and the engine services. The overworld GML called
## engine helpers directly (Fader_Fade, BGM_*, room_goto, Player_*, Storage_*, Input_IsHeld), so
## every ported object funnels those calls through here.
##
## When GameBootstrap.instance is initialised the adapter drives the real services (InputService,
## PlayerService, SaveService, AudioService and the persistent World's Fader/camera). The public
## signals remain as a fallback for tooling or editor previews where no bootstrap exists; they are
## NOT emitted while the services are available, so a scene layer must not write the fader/music a
## second time.

## Godot action names, matching InputService's UtInput mapping (used only without a bootstrap).
const ACTION_NAMES : Dictionary[int, String] = {
	UtInput.Up: "up",
	UtInput.Down: "down",
	UtInput.Left: "left",
	UtInput.Right: "right",
	UtInput.Confirm: "confirm",
	UtInput.Cancel: "cancel",
	UtInput.Menu: "menu",
}

static var _fallback_hp : int = 20
static var _fallback_hp_max : int = 20
static var _temp_store : ITempFlagStore = MemoryTempStore.new()
static var _bound_zone : Variant = null
static var _custom_store : bool = false
static var _warnings : Dictionary[String, bool] = {}


# ---------------------------------------------------------------------------------------
# Bootstrap access
# ---------------------------------------------------------------------------------------

static func _bootstrap() -> GameBootstrap:
	return GameBootstrap.instance


# ---------------------------------------------------------------------------------------
# Scene-layer fallback hooks. With a live bootstrap the services below are driven directly;
# these signals only fire when the engine is unavailable (tools, editor previews).
#
# GDScript signals can only be declared on a class instance and emitted from instance code, so
# the static C# events live on one process-lifetime event object (OverworldBridgeEvents).
# ---------------------------------------------------------------------------------------

static var _events : OverworldBridgeEvents = null


## The fallback event object: connect to its signals (fade_requested, music_fade_requested,
## music_stop_requested, sound_requested, room_change_requested).
static func events() -> OverworldBridgeEvents:
	if _events == null:
		_events = OverworldBridgeEvents.new()
	return _events


## Fader_Fade(startAlpha, targetAlpha, seconds): fallback fade request.
static func fade_requested() -> Signal:
	return events().fade_requested


## BGM_SetVolume(0, volume, seconds): fallback music fade request (volume 0..1).
static func music_fade_requested() -> Signal:
	return events().music_fade_requested


## BGM_Stop(0): fallback music stop request.
static func music_stop_requested() -> Signal:
	return events().music_stop_requested


## audio_play_sound(name, 0, false): fallback sound request.
static func sound_requested() -> Signal:
	return events().sound_requested


## room_goto(room): fallback room change; the argument is a res:// scene path.
static func room_change_requested() -> Signal:
	return events().room_change_requested


## True when a scene layer is listening for the fallback (no live bootstrap) room change request.
static func _has_room_change_listener() -> bool:
	return _events != null and _events.room_change_requested.get_connections().size() > 0


## Process-lifetime holder of the fallback events (the C# static events).
class OverworldBridgeEvents:
	extends RefCounted

	signal fade_requested(color: Color, target_alpha: float, seconds: float)
	signal music_fade_requested(target_volume: float, seconds: float)
	signal music_stop_requested
	signal sound_requested(name: String)
	signal room_change_requested(scene_path: String)


## True once the autoload created and initialised every service in boot order.
static func _engine_ready() -> bool:
	var boot : GameBootstrap = _bootstrap()
	return boot != null and boot.is_initialised


## Live Fader of the persistent World, or null when no bootstrap / world exists.
static func _world_fader() -> Variant:
	if not _engine_ready():
		return null
	var world : World = _bootstrap().world
	return world.fader if world != null else null


# ---------------------------------------------------------------------------------------
# Fader / BGM / sound / room change
# ---------------------------------------------------------------------------------------

## Port of Fader_Fade (scripts/Fader_Fade) for the overworld's room wipes. Drives the persistent
## World fader through AnimService; the fader outlives the scene so the post-warp fade-out still
## runs after room_goto.
static func request_fade(color: Color, target_alpha: float, seconds: float) -> void:
	target_alpha = clampf(target_alpha, 0.0, 1.0)
	seconds = maxf(0.0, seconds)

	var fader : Variant = _world_fader()
	if fader != null:
		fader.color = color
		_bootstrap().anim.destroy(fader, "alpha")
		if seconds <= 0.0:
			fader.alpha = target_alpha
		else:
			var start : float = clampf(fader.alpha, 0.0, 1.0)
			_bootstrap().anim.tween(fader, "alpha", AnimTween.Linear, AnimEase.In,
				start, target_alpha - start, seconds)
		return

	events().fade_requested.emit(color, target_alpha, seconds)


## Port of Fader_Fade(-1, target, seconds): keeps whatever colour the room fader already has
## (the reference never writes fader.color in Fader_Fade) and fades alpha from its current value.
static func request_fade_from_current(target_alpha: float, seconds: float) -> void:
	target_alpha = clampf(target_alpha, 0.0, 1.0)
	seconds = maxf(0.0, seconds)

	var fader : Variant = _world_fader()
	if fader != null:
		_bootstrap().anim.destroy(fader, "alpha")
		if seconds <= 0.0:
			fader.alpha = target_alpha
		else:
			var start : float = clampf(fader.alpha, 0.0, 1.0)
			_bootstrap().anim.tween(fader, "alpha", AnimTween.Linear, AnimEase.In,
				start, target_alpha - start, seconds)
		return

	var fallback_color : Color = Color.BLACK
	var live_fader : Variant = _world_fader()
	if live_fader != null:
		fallback_color = live_fader.color
	events().fade_requested.emit(fallback_color, target_alpha, seconds)


## Port of BGM_SetVolume(slot, volume, 0, seconds) for the one music slot the overworld fades.
static func request_music_fade(target_volume: float, seconds: float) -> void:
	target_volume = clampf(target_volume, 0.0, 1.0)
	seconds = maxf(0.0, seconds)

	if _engine_ready():
		_bootstrap().audio.set_bgm_volume(0, target_volume, seconds)
		return

	events().music_fade_requested.emit(target_volume, seconds)


## Port of BGM_Stop(0).
static func request_music_stop() -> void:
	if _engine_ready():
		_bootstrap().audio.stop_bgm(0)
		return

	events().music_stop_requested.emit()


## Port of the raw audio_play_sound calls in char_save (snd_item_heal).
static func request_sound(name: String) -> void:
	if name.is_empty():
		return

	if _engine_ready():
		_bootstrap().audio.play_sfx(name)
		return

	events().sound_requested.emit(name)


## Port of room_goto(room). Uses World.change_room(scene_path) so the change is deferred
## (the reference also defers it to the end of the alarm) and the persistent world survives.
static func request_room_change(scene_path: String) -> void:
	if scene_path.is_empty():
		push_warning("OverworldBridge.request_room_change: empty scene path.")
		return

	if _engine_ready():
		_bootstrap().world.change_room(scene_path)
		return

	if _has_room_change_listener():
		events().room_change_requested.emit(scene_path)
		return

	var main_loop : MainLoop = Engine.get_main_loop()
	if not (main_loop is SceneTree):
		push_warning("OverworldBridge: cannot change to '" + scene_path + "' outside a SceneTree.")
		return

	var tree : SceneTree = main_loop as SceneTree
	var error : Error = tree.change_scene_to_file(scene_path)
	if error != OK:
		push_warning("OverworldBridge: change_scene_to_file('" + scene_path + "') failed: " + str(error) + ".")


# ---------------------------------------------------------------------------------------
# Input (Input_IsHeld / Input_IsPressed)
# ---------------------------------------------------------------------------------------

## Port of Input_IsHeld; goes through InputService so demo overrides apply.
static func is_held(input: int) -> bool:
	if _engine_ready():
		return _bootstrap().input.is_held(input)

	if ACTION_NAMES.has(input):
		var action : String = ACTION_NAMES[input]
		if action.length() > 0:
			return Input.is_action_pressed(action)
	return false


## Port of Input_IsPressed.
static func is_pressed(input: int) -> bool:
	if _engine_ready():
		return _bootstrap().input.is_pressed(input)

	if ACTION_NAMES.has(input):
		var action : String = ACTION_NAMES[input]
		if action.length() > 0:
			return Input.is_action_just_pressed(action)
	return false


# ---------------------------------------------------------------------------------------
# Player (Player_GetHp / Player_GetHpMax / Player_GetLv / Player_GetName / Player_Heal)
# ---------------------------------------------------------------------------------------

## Player_GetHp().
static func player_hp() -> int:
	return _bootstrap().player.hp if _engine_ready() else _fallback_hp


## Player_GetHpMax().
static func player_hp_max() -> int:
	return _bootstrap().player.hp_max if _engine_ready() else _fallback_hp_max


## Player_GetLv().
static func player_lv() -> int:
	return _bootstrap().player.lv if _engine_ready() else 1


## Player_GetName().
static func player_name() -> String:
	return _bootstrap().player.player_name if _engine_ready() else ""


## Port of Player_Heal(heal): negative amounts hurt, positive amounts never exceed HpMax.
## PlayerService already clamps and redirects negative values, so this is a straight call.
static func player_heal(amount: int) -> void:
	if amount == 0:
		return

	if _engine_ready():
		_bootstrap().player.heal(amount)
		return

	if amount < 0:
		_fallback_hp = maxi(0, _fallback_hp + amount)
		return

	_fallback_hp = mini(_fallback_hp_max, _fallback_hp + amount)


## Port of Player_Hurt(damage), used by Player_Heal for negative amounts.
static func player_hurt(amount: int) -> void:
	if amount <= 0:
		return

	if _engine_ready():
		_bootstrap().player.hurt(amount)
		return

	_fallback_hp = maxi(0, _fallback_hp - amount)


# ---------------------------------------------------------------------------------------
# Save (Storage_SaveGame / Storage_LoadGame / Storage_HasSave)
# ---------------------------------------------------------------------------------------

## Storage_HasSave(slot).
static func has_save(slot: int) -> bool:
	return _engine_ready() and _bootstrap().save.has_save(_slot_key(slot))


## Storage_SaveGame(slot).
static func save_game(slot: int) -> bool:
	if _engine_ready():
		return _bootstrap().save.save_game(_slot_key(slot))
	return _missing_save("SaveGame")


## Storage_LoadGame(slot).
static func load_game(slot: int) -> bool:
	if _engine_ready():
		return _bootstrap().save.load_game(_slot_key(slot))
	return _missing_save("LoadGame")


## GML save slots are numbers; SaveService stores them as directory names, so the reference's
## integer slot is formatted invariantly ("0", "1", ...) instead of being culture-dependent.
static func _slot_key(slot: int) -> String:
	return str(slot)


static func _missing_save(method: String) -> bool:
	warn_once("SaveService." + method + " requested before the engine bootstrap was initialised; saving/loading is a no-op")
	return false


# ---------------------------------------------------------------------------------------
# Temp general storage (Storage_GetTempGeneral + FLAG_TEMP_* keys)
# ---------------------------------------------------------------------------------------

## Port of Storage_GetTempGeneral(). While the engine is live this is bound to
## SaveService.get_temp_general() so FLAG_TEMP_* values are shared with the dialog/text layer
## (which writes Flags.TempTextTyperChoice into the same zone). Assigning it overrides the
## binding (tests); assigning null restores automatic binding.
static func temp_store() -> ITempFlagStore:
	if not _custom_store:
		_bind_temp_store()
	return _temp_store


## Assigns a custom store (or null to restore the automatic binding).
static func set_temp_store(value: ITempFlagStore) -> void:
	if value == null:
		_custom_store = false
		_bound_zone = null
		_temp_store = MemoryTempStore.new()
		return

	_temp_store = value
	_custom_store = true
	_bound_zone = null


static func _bind_temp_store() -> void:
	if not _engine_ready():
		return

	var zone : Variant = _bootstrap().save.get_temp_general()
	if zone == null:
		warn_once("SaveService.get_temp_general() returned null; FLAG_TEMP_* values use in-memory storage")
		return

	if zone == _bound_zone:
		return

	_bound_zone = zone
	_temp_store = SaveZoneTempStore.new(zone)


## Port of Storage_GetTempGeneral().Get(key, fallback).
static func temp_get(key: String, fallback: Variant = null) -> Variant:
	return temp_store().get_flag(key, fallback)


## Typed Get for the FLAG_TEMP_* integer flags.
static func temp_get_int(key: String, fallback: int) -> int:
	var value : Variant = temp_store().get_flag(key, fallback)
	if value == null:
		return fallback

	# Convert.ToInt32(value, CultureInfo.InvariantCulture): numbers round to nearest even, bools
	# become 0/1, numeric strings parse, anything else is a conversion error -> fallback.
	match typeof(value):
		TYPE_BOOL:
			return 1 if bool(value) else 0
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return int(round(float(value)))
		TYPE_STRING, TYPE_STRING_NAME:
			var text : String = str(value).strip_edges()
			if text == "true" or text == "True":
				return 1
			if text == "false" or text == "False":
				return 0
			if text.is_valid_int():
				var parsed : int = text.to_int()
				if parsed >= -2147483648 and parsed <= 2147483647:
					return parsed
			var parsed_float : Dictionary = _try_parse_float(text)
			if bool(parsed_float["ok"]):
				var number : float = float(parsed_float["value"])
				if number >= -2147483648.0 and number <= 2147483647.0:
					return int(round(number))
			return fallback
		_:
			return fallback


## Port of Storage_GetTempGeneral().Set(key, value).
static func temp_set(key: String, value: Variant) -> void:
	temp_store().set_flag(key, value)


## float.TryParse with NumberStyles.Float + invariant culture for temp_get_int's string branch.
static func _try_parse_float(text: String) -> Dictionary:
	if text.is_empty():
		return {"ok": false, "value": 0.0}
	var lower : String = text.to_lower()
	if lower.contains("nan") or lower.contains("inf"):
		return {"ok": false, "value": 0.0}
	var body : String = text
	if body[0] == "+" or body[0] == "-":
		body = body.substr(1)
		if body.is_empty():
			return {"ok": false, "value": 0.0}
	if not body.is_valid_float():
		return {"ok": false, "value": 0.0}
	return {"ok": true, "value": text.to_float()}


# ---------------------------------------------------------------------------------------
# Diagnostics
# ---------------------------------------------------------------------------------------

static func warn_once(message: String, exception: String = "") -> void:
	if _warnings.has(message):
		return
	_warnings[message] = true
	if exception.is_empty():
		push_warning("OverworldBridge: " + message + ".")
	else:
		push_warning("OverworldBridge: " + message + " - " + exception)
