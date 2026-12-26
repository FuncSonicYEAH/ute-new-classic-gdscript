class_name DemoService
extends GameService
## Port of scripts/Demo_* plus objects/demo_recorder and objects/demo_player: records the states of
## a set of inputs and replays them by forcing InputService state overrides.
##
## The reference stored one state byte per frame and replayed one frame per step. The port stamps
## every sample with a time in seconds and applies each sample whose timestamp has elapsed, which is
## equivalent at 60 fps and stays correct at any other frame rate (project decision: delta seconds
## everywhere). The Begin Step timing itself is kept: the first sample is written by the first
## _process tick after start_recording(), and the first playback frame is applied by the first tick
## after start_playing(). The recording lives in memory.

var _inputs : Array[int] = []
var _frames : Array[DemoFrame] = []
var _overlay : DemoOverlay = null

var _recording : DemoRecording = null
var _input : InputService = null

var _is_recording : bool = false
var _is_playing : bool = false
var _is_recording_paused : bool = false
var _is_playing_paused : bool = false

var _record_time : float = 0.0
var _play_time : float = 0.0
var _play_index : int = 0
var _seed : int = 0
var _input_warning_shown : bool = false

## Port of Demo_IsRecording (instance_exists(demo_recorder)).
var is_recording : bool:
	get:
		return _is_recording

## Port of Demo_IsPlaying (instance_exists(demo_player)).
var is_playing : bool:
	get:
		return _is_playing

## Port of Demo_IsRecordingPaused (demo_recorder._paused).
var is_recording_paused : bool:
	get:
		return _is_recording and _is_recording_paused

## Port of Demo_IsPlayingPaused (demo_player._paused).
var is_playing_paused : bool:
	get:
		return _is_playing and _is_playing_paused

## Last completed capture, used by start_playing().
var recording : DemoRecording:
	get:
		return _recording

## Port of demo_recorder._frame_number (samples written so far).
var recorded_frame_count : int:
	get:
		return _frames.size()

## Port of demo_player._frame_current (samples applied so far).
var played_frame_count : int:
	get:
		return _play_index

## Port of demo_player._frame_number (samples in the capture being played).
var playback_frame_count : int:
	get:
		return 0 if _recording == null else _recording.frames.size()

## Port of demo_player's elapsed play time, in seconds.
var playback_time : float:
	get:
		return _play_time

## The fps byte of the last frame applied by the player (demo_player/_fps; Create_0 starts it at 0
## and Step_1 sets it from buffer_read before the HUD draws it). Not the live engine frame rate.
var current_playback_fps : int:
	get:
		# demo_player/_fps starts at 0 in Create_0 and is only set once Step_1 applies a frame.
		if not _is_playing or _recording == null or _recording.frames.is_empty() or _play_index <= 0:
			return 0
		var index : int = clampi(_play_index - 1, 0, _recording.frames.size() - 1)
		return _recording.frames[index].fps

## HUD node (objects/demo_recorder + objects/demo_player), non-null exactly while a demo runs.
var overlay : DemoOverlay:
	get:
		if _overlay != null and is_instance_valid(_overlay):
			return _overlay
		return null


## Port of scripts/Demo_Init/Demo_Init.gml.
func init() -> void:
	_reset_state()


## Restores the empty state (used by GameBootstrap.reset()).
func reset() -> void:
	_reset_state()


## Port of scripts/Demo_Uninit/Demo_Uninit.gml.
func uninit() -> void:
	_reset_state()


## Port of objects/demo_recorder/Step_1.gml and objects/demo_player/Step_1.gml (both Begin Step
## events). The service samples while recording and applies due samples while playing. Like the
## reference, nothing is sampled or applied by start_recording()/start_playing() themselves: the first
## tick after the call writes the first sample or applies frame 0, and a recorder that is stopped
## before its first tick holds zero frames.
func _process(delta : float) -> void:
	if _is_recording and not _is_recording_paused:
		_record_time += delta
		_frames.append(_capture_frame(_record_time))
	elif _is_playing and not _is_playing_paused:
		_play_time += delta
		_advance_playback()


## Port of scripts/Demo_AddInput/Demo_AddInput.gml.
func add_input(input : int) -> bool:
	if _is_recording:
		return false

	if _inputs.has(input):
		return false

	_inputs.append(input)
	return true


## Port of scripts/Demo_RemoveInput/Demo_RemoveInput.gml.
func remove_input(input : int) -> bool:
	if _is_recording:
		return false

	var index : int = _inputs.find(input)
	if index < 0:
		return false

	_inputs.remove_at(index)
	return true


## Port of scripts/Demo_ClearInput/Demo_ClearInput.gml.
func clear_input() -> bool:
	if _is_recording:
		return false

	_inputs.clear()
	return true


## Port of scripts/Demo_GetInputNumber/Demo_GetInputNumber.gml.
func get_input_number() -> int:
	return _inputs.size()


## Port of scripts/Demo_GetInput/Demo_GetInput.gml. GameMaker returned -1 for an out-of-range
## position; the port returns -1 as well (UtInput values are >= 0, so -1 stands for "none").
func get_input(pos : int) -> int:
	return _inputs[pos] if pos >= 0 and pos < _inputs.size() else -1


## Port of scripts/Demo_StartRecording/Demo_StartRecording.gml.
func start_recording() -> bool:
	if _is_recording or _is_playing:
		return false

	# objects/demo_recorder/Create_0.gml: randomize(), then remember the seed for playback.
	# Godot has no get-seed API, so draw a 32-bit seed, seed the global RNG with it and keep
	# that value; start_playing() seeds with the same value and replays the identical sequence.
	randomize()
	var drawn : int = randi() & 0xFFFFFFFF
	seed(drawn)
	_seed = _to_int32(drawn)

	_record_time = 0.0
	_frames.clear()
	_is_recording = true
	_is_recording_paused = false
	# objects/demo_recorder/Create_0.gml only initialises (_frame_number=0); the first state row
	# is written by Step_1 (Begin Step), which runs on the next frame.
	_show_overlay()
	return true


## Port of scripts/Demo_StopRecording/Demo_StopRecording.gml.
func stop_recording() -> bool:
	if not _is_recording:
		return false

	_is_recording = false
	_is_recording_paused = false
	_recording = DemoRecording.new(_seed, _inputs.duplicate(), _frames.duplicate())
	_hide_overlay()
	return true


## Port of scripts/Demo_PauseRecording/Demo_PauseRecording.gml.
func pause_recording() -> bool:
	if not _is_recording or _is_recording_paused:
		return false

	_is_recording_paused = true
	return true


## Port of scripts/Demo_ResumeRecording/Demo_ResumeRecording.gml.
func resume_recording() -> bool:
	if not _is_recording or not _is_recording_paused:
		return false

	_is_recording_paused = false
	return true


## Port of scripts/Demo_StartPlaying/Demo_StartPlaying.gml. The reference player loaded its
## bytes from a save flag (that write was commented out in the source); this port replays the
## last completed recording.
## Like the reference, an empty capture (or no capture at all) still returns true: the player
## instance is created and its Create event immediately destroys it because the buffer is
## empty, so the call reports success while is_playing stays false and no HUD appears.
func start_playing() -> bool:
	if _is_recording or _is_playing:
		return false

	if _recording == null or _recording.frames.is_empty():
		# objects/demo_player/Create_0.gml: `else { instance_destroy(); }` when the buffer is empty.
		return true

	_is_playing = true
	_is_playing_paused = false
	_play_time = 0.0
	_play_index = 0

	# objects/demo_player/Create_0.gml: random_set_seed(stored seed).
	seed(_recording.seed & 0xFFFFFFFF)

	# objects/demo_player/Create_0.gml leaves _frame_current=0 and applies nothing; Step_1
	# (Begin Step) reads the fps byte and sets the first frame's state overrides on the next tick.
	_show_overlay()
	return true


## Port of scripts/Demo_StopPlaying/Demo_StopPlaying.gml.
func stop_playing() -> bool:
	if not _is_playing:
		return false

	_remove_overrides()
	_is_playing = false
	_is_playing_paused = false
	_play_time = 0.0
	_play_index = 0
	_hide_overlay()
	return true


## Port of scripts/Demo_PausePlaying/Demo_PausePlaying.gml.
func pause_playing() -> bool:
	if not _is_playing or _is_playing_paused:
		return false

	_is_playing_paused = true
	return true


## Port of scripts/Demo_ResumePlaying/Demo_ResumePlaying.gml.
func resume_playing() -> bool:
	if not _is_playing or not _is_playing_paused:
		return false

	_is_playing_paused = false
	return true


func _reset_state() -> void:
	_remove_overrides()
	_hide_overlay()
	_inputs.clear()
	_frames.clear()
	_recording = null
	_is_recording = false
	_is_playing = false
	_is_recording_paused = false
	_is_playing_paused = false
	_record_time = 0.0
	_play_time = 0.0
	_play_index = 0
	_seed = 0


## Port of objects/demo_recorder/Step_1.gml: one state sample per tracked input.
func _capture_frame(time : float) -> DemoFrame:
	var state : Array[int] = []
	state.resize(_inputs.size())
	var input_service : InputService = _resolve_input_service()
	for index : int in range(_inputs.size()):
		state[index] = input_service.get_state(_inputs[index]) if input_service != null else UtInputState.Null

	var fps : int = clampi(int(Engine.get_frames_per_second()), 0, 255)
	return DemoFrame.new(time, fps, state)


## Port of objects/demo_player/Step_1.gml: force the recorded state bytes.
func _apply_frame(frame : DemoFrame) -> void:
	if _recording == null:
		return

	var input_service : InputService = _resolve_input_service()
	if input_service == null:
		return

	var count : int = mini(_recording.inputs.size(), frame.states.size())
	for index : int in range(count):
		input_service.set_state_override(_recording.inputs[index], frame.states[index])


func _advance_playback() -> void:
	if _recording == null:
		return

	var frames : Array[DemoFrame] = _recording.frames
	while _play_index < frames.size() and frames[_play_index].time <= _play_time:
		_apply_frame(frames[_play_index])
		_play_index += 1


## Port of Demo_StartRecording/Demo_StartPlaying's instance_create_depth: spawn the HUD.
func _show_overlay() -> void:
	if overlay != null:
		return

	var world : World = null
	if GameBootstrap.instance != null:
		world = GameBootstrap.instance.world
	if world == null:
		return

	# objects/demo_recorder + demo_player are persistent and draw from Draw_64 (the GUI event),
	# so the reference HUD sits in 640x480 screen space at (320, 80) and survives a demo that
	# crosses rooms. World.ui_layer is the persistent screen-space CanvasLayer here; hanging the
	# overlay off the room root would scale it with the room camera and drop it on a room change.
	_overlay = DemoOverlay.new()
	_overlay.name = "DemoOverlay"
	world.ui_layer.add_child(_overlay)


## Port of objects/demo_player/Destroy_0.gml + demo_recorder's Destroy: free the HUD.
func _hide_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()

	_overlay = null


## Port of objects/demo_player/Destroy_0.gml: every recorded input override is removed.
func _remove_overrides() -> void:
	if _recording == null or _input == null or not is_instance_valid(_input):
		return

	for input_value : int in _recording.inputs:
		_input.remove_state_override(input_value)


## Resolves the peer InputService from GameBootstrap (the demo player drives input through
## boot.input.set_state_override/remove_state_override).
func _resolve_input_service() -> InputService:
	if _input != null and is_instance_valid(_input):
		return _input

	_input = null
	if GameBootstrap.instance != null:
		_input = GameBootstrap.instance.input
	if _input == null and not _input_warning_shown:
		_input_warning_shown = true
		push_warning("DemoService: GameBootstrap.input is unavailable; playback cannot drive input overrides.")

	return _input


## C# unchecked((int)uint) conversion.
static func _to_int32(value : int) -> int:
	var masked : int = value & 0xFFFFFFFF
	if masked >= 0x80000000:
		return masked - 0x100000000
	return masked
