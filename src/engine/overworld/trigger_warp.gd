class_name TriggerWarp
extends Trigger
## Port of objects/trigger_warp (Create_0, Other_10, Alarm_0): fades out, stores the warp
## landmark/direction in FLAG_TEMP_TRIGGER_WARP_*, optionally fades and stops the BGM and changes
## the room. char_player consumes the two flags in its room-start event.
##
## The reference target_room is a GameMaker room asset; here target_scene is the res:// path of
## the Godot scene (room_goto maps to SceneTree.change_scene_to_file). The fader and BGM are owned
## by other layers, so this trigger calls OverworldBridge requests, and the fader must live
## outside the scene (persistent world) for the post-change fade-out to be visible.

## target_room: res:// path of the scene to change to.
@export var target_scene : String = ""

## target_landmark: landmark_id the player is placed on in the target room.
@export var target_landmark : int = -1

## fade_in_time in reference frames (fade to opaque).
@export var fade_in_time : float = 20.0

## fade_in_color (the reference sets fader.color before Fader_Fade).
@export var fade_in_color : Color = Color.BLACK

## fade_out_time in reference frames (fade back in after the room change).
@export var fade_out_time : float = 20.0

## fade_out_color.
@export var fade_out_color : Color = Color.BLACK

## bgm_fade: fade the BGM to 0 before the room change.
@export var bgm_fade : bool = false

## bgm_fade_time in reference frames.
@export var bgm_fade_time : float = 20.0

## warp_wait in reference frames, added to the alarm delay.
@export var warp_wait : float = 0.0

## player_dir: stored as FLAG_TEMP_TRIGGER_WARP_DIR; -1 keeps the current facing.
@export var player_dir : int = -1

var _warping : bool = false
var _completed : bool = false
var _timer : float = 0.0
var _skipFirstTick : bool = false


## True once the trigger fired (fade in progress or room change requested).
func is_warping() -> bool:
	return _warping


func _ready() -> void:
	super._ready()

	# Create_0.gml: user_char = 0.
	user_char = 0
	if sprite_name.is_empty():
		sprite_name = "spr_trigger"


## Other_10.gml: start the warp sequence when the target room exists.
func on_trigger_enter() -> void:
	if target_scene.is_empty() or not target_scene.begins_with("res://") or not ResourceLoader.exists(target_scene):
		push_warning("Attempt to warp to non-existing room '" + target_scene + "'! (TriggerWarp.target_scene must be a res:// scene path.)")
		return

	_warping = true
	_completed = false

	# alarm[0] = fade_in_time + warp_wait + 1 (frames).
	_timer = (fade_in_time + warp_wait + 1.0) / GameConstants.FramesPerSecond
	# The alarm is armed during this tick's Step; GameMaker only starts counting alarms down
	# on the following step, so the trigger tick itself must not consume one frame.
	_skipFirstTick = true

	OverworldBridge.request_fade(fade_in_color, 1.0, fade_in_time / GameConstants.FramesPerSecond)

	var found_player : Char = Char.find_player()
	if found_player is CharPlayer:
		(found_player as CharPlayer).moveable_warp = false

	if bgm_fade:
		OverworldBridge.request_music_fade(0.0, bgm_fade_time / GameConstants.FramesPerSecond)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)

	if not _warping or _completed:
		return

	if _skipFirstTick:
		_skipFirstTick = false
		return

	_timer -= delta
	if _timer > 0.0:
		return

	_completed = true

	# Alarm_0.gml.
	OverworldBridge.temp_set(Flags.TempTriggerWarpLandmark, target_landmark)

	# Alarm_0.gml: the direction flag is only written when char_player exists; the default
	# pdir only applies to an invalid player_dir (the -1 branch always reads char_player.dir).
	var player : Char = Char.find_player()
	if player != null:
		# Alarm_0.gml: if(player_dir==-1){ pdir=char_player.dir; } else { pdir=player_dir; }
		# The value is stored verbatim (no enum validation in the reference).
		var direction : int = player.dir if player_dir == -1 else player_dir
		OverworldBridge.temp_set(Flags.TempTriggerWarpDir, direction)

	if bgm_fade:
		OverworldBridge.request_music_stop()

	OverworldBridge.request_room_change(target_scene)
	OverworldBridge.request_fade(fade_out_color, 0.0, fade_out_time / GameConstants.FramesPerSecond)
