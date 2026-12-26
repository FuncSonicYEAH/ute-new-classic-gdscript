class_name AudioService
extends GameService
## Port of scripts/BGM_*: six background-music slots (BGM_Init / BGM_Play / BGM_Stop / BGM_Pause /
## BGM_Resume / BGM_SetVolume / BGM_SetPitch / BGM_Step) plus one-shot sound effects.
## The reference has no SFX wrapper script, so every <c>audio_play_sound(snd_*, 0, false)</c> call site
## is served by play_sfx() / play_sound().
## Implements the ISoundPlayer contract (play_sound) through duck typing.
## Volume arguments are linear gains (0..1) exactly like <c>audio_sound_gain</c>; fade times are SECONDS
## (the reference passes frames and multiplies by 1000/fps internally).

## Port of scripts/BGM_Init/BGM_Init.gml, which repeats <c>repeat(6)</c> over the slot arrays.
const BgmSlotCount : int = 6

## Port of the reference sound asset location (<c>sounds/snd_*.wav</c>): every imported sound lives here.
const AudioRoot : String = "res://assets/audio/"

## Bus name used by the music slots when the project defines it (reference has a single default bus).
const BgmBusName : String = "BGM"

## Bus name used by one-shot effects when the project defines it (reference has a single default bus).
const SfxBusName : String = "SFX"

var _bgm_players : Array[AudioStreamPlayer] = []
var _bgm_audio : Array[String] = []
var _bgm_loop_start : Array[float] = []
var _bgm_loop_end : Array[float] = []
var _bgm_playing : Array[bool] = []
var _fade_from : Array[float] = []
var _fade_to : Array[float] = []
var _fade_duration : Array[float] = []
var _fade_elapsed : Array[float] = []
var _streams : Dictionary = {}  # String -> AudioStream
## Entries: {"name": String, "player": AudioStreamPlayer}.
var _sfx : Array[Dictionary] = []
var _initialised : bool = false

## When true (default) the service advances step() from its own _process, mirroring
## objects/world/Step_0.gml calling <c>BGM_Step()</c> every frame. Set to false if the bootstrap or a
## test drives step() explicitly.
var auto_step : bool = true

## True once init() ran and the six slot players exist (mirrors global BGM arrays being set up).
var is_initialised : bool:
	get:
		return _initialised


func _init() -> void:
	for slot : int in range(BgmSlotCount):
		_bgm_players.append(null)
		_bgm_audio.append("")
		_bgm_loop_start.append(-1.0)
		_bgm_loop_end.append(-1.0)
		_bgm_playing.append(false)
		_fade_from.append(1.0)
		_fade_to.append(1.0)
		_fade_duration.append(0.0)
		_fade_elapsed.append(0.0)


## Port of scripts/BGM_Init/BGM_Init.gml: creates the six slot players, then resets slot state.
func init() -> void:
	for slot : int in range(BgmSlotCount):
		_ensure_player(slot)

	_initialised = true
	reset()


## Port of scripts/BGM_Init/BGM_Init.gml: -1s every slot array entry and silences all playback.
func reset() -> void:
	for slot : int in range(BgmSlotCount):
		_bgm_playing[slot] = false
		_bgm_audio[slot] = ""
		_bgm_loop_start[slot] = -1.0
		_bgm_loop_end[slot] = -1.0
		_fade_from[slot] = 1.0
		_fade_to[slot] = 1.0
		_fade_duration[slot] = 0.0
		_fade_elapsed[slot] = 0.0

		var player : AudioStreamPlayer = _bgm_players[slot]
		if player == null or not is_instance_valid(player):
			# Players are freed by release() before the tree exits; the bootstrap's _exit_tree
			# still calls uninit() -> reset() afterwards, so skip rather than touch a dead node.
			_bgm_players[slot] = null
			continue

		player.stop()
		player.stream = null
		player.stream_paused = false
		player.volume_linear = 1.0
		player.pitch_scale = 1.0

	stop_all_sfx()


## Port of scripts/BGM_* teardown: stops everything and releases the slot players and stream cache.
func uninit() -> void:
	reset()

	for slot : int in range(BgmSlotCount):
		var player : AudioStreamPlayer = _bgm_players[slot]
		if player != null and is_instance_valid(player):
			player.queue_free()

		_bgm_players[slot] = null

	_streams.clear()
	_initialised = false


## Hard teardown for an explicit quit: stops everything and frees the players immediately.
## uninit() only queues the players for deletion, which never runs when the tree is
## torn down by SceneTree.quit(), so the still-playing streams show up as ObjectDB
## leaks at exit. Call this before quitting.
func release() -> void:
	if not is_inside_tree():
		return

	stop_all_sounds()
	for child : Node in get_children():
		var player : AudioStreamPlayer = child as AudioStreamPlayer
		if player == null:
			continue

		remove_child(player)
		player.free()

	for slot : int in range(BgmSlotCount):
		_bgm_players[slot] = null
		_bgm_playing[slot] = false

	_streams.clear()
	_initialised = false

	# AudioServer.stop_playback_stream() hands the playback to the audio thread, which drops it on
	# its next mix. Process frames can pass far faster than one audio mix, so quitting immediately
	# afterwards leaves AudioStreamPlayback* / OggPacketSequence alive and Godot reports
	# "ObjectDB instances were leaked at exit". Give the audio thread a real-time window.
	OS.delay_msec(150)


## Port of scripts/BGM_Step/BGM_Step.gml: wraps a slot's play position inside
## [_bgm_loop_start, _bgm_loop_end] (the reference sets the track position back to
## <c>start + (pos - end)</c>). Fade interpolation from set_bgm_volume() runs here too,
## because <c>audio_sound_gain</c> animates the gain on the audio thread.
func step(delta : float) -> void:
	for slot : int in range(BgmSlotCount):
		var player : AudioStreamPlayer = _bgm_players[slot]
		if player == null or not _bgm_playing[slot]:
			continue

		if not player.playing and not player.stream_paused:
			_bgm_playing[slot] = false
			continue

		if not player.stream_paused and _bgm_loop_start[slot] >= 0.0 and _bgm_loop_end[slot] >= 0.0:
			var loop_end : float = _bgm_loop_end[slot]
			var position : float = player.get_playback_position()
			if position >= loop_end:
				player.seek(_bgm_loop_start[slot] + (position - loop_end))

		if _fade_duration[slot] <= 0.0:
			continue

		_fade_elapsed[slot] += delta
		var progress : float = clampf(_fade_elapsed[slot] / _fade_duration[slot], 0.0, 1.0)
		player.volume_linear = lerpf(_fade_from[slot], _fade_to[slot], progress)
		if progress >= 1.0:
			_fade_duration[slot] = 0.0
			player.volume_linear = _fade_to[slot]


func _process(delta : float) -> void:
	if auto_step:
		step(delta)


## Port of scripts/BGM_IsSlotValid/BGM_IsSlotValid.gml: <c>SLOT &gt;= 0 &amp;&amp; SLOT &lt; 6</c>.
static func is_bgm_slot_valid(slot : int) -> bool:
	return slot >= 0 and slot < BgmSlotCount


## Port of scripts/BGM_Play/BGM_Play.gml: stops the slot, remembers the audio name and the loop bracket,
## then plays the sound with <c>loop</c>. Returns false for an invalid slot or a missing sound.
func play_bgm(slot : int, audio : String, loop : bool = true, loop_start : float = -1.0, loop_end : float = -1.0) -> bool:
	if not is_bgm_slot_valid(slot):
		return false

	var stream : AudioStream = load_stream(audio)
	if stream == null:
		return false

	stop_bgm(slot)

	_bgm_audio[slot] = audio
	_bgm_loop_start[slot] = loop_start
	_bgm_loop_end[slot] = loop_end
	_fade_from[slot] = 1.0
	_fade_to[slot] = 1.0
	_fade_duration[slot] = 0.0
	_fade_elapsed[slot] = 0.0

	var player : AudioStreamPlayer = _ensure_player(slot)
	player.stream = _prepare_stream(stream, loop)
	player.volume_linear = 1.0
	player.pitch_scale = 1.0
	player.stream_paused = false
	player.play()
	_bgm_playing[slot] = true
	return true


## Port of scripts/BGM_Stop/BGM_Stop.gml: stops the slot only when it is playing; the stored
## audio name / loop bracket are deliberately left untouched, exactly like the reference.
func stop_bgm(slot : int) -> bool:
	if not is_bgm_slot_valid(slot) or not is_bgm_playing(slot):
		return false

	var player : AudioStreamPlayer = _bgm_players[slot]
	if player == null or not is_instance_valid(player):
		_bgm_playing[slot] = false
		return false

	player.stop()
	_bgm_playing[slot] = false
	return true


## Port of scripts/BGM_Pause/BGM_Pause.gml: pauses only a playing, unpaused slot.
func pause_bgm(slot : int) -> bool:
	if not is_bgm_slot_valid(slot) or not is_bgm_playing(slot) or is_bgm_paused(slot):
		return false

	var player : AudioStreamPlayer = _bgm_players[slot]
	if player == null:
		return false

	player.stream_paused = true
	return true


## Port of scripts/BGM_Resume/BGM_Resume.gml: resumes only a playing, paused slot.
func resume_bgm(slot : int) -> bool:
	if not is_bgm_slot_valid(slot) or not is_bgm_playing(slot) or not is_bgm_paused(slot):
		return false

	var player : AudioStreamPlayer = _bgm_players[slot]
	if player == null:
		return false

	player.stream_paused = false
	return true


## Port of scripts/BGM_IsPlaying/BGM_IsPlaying.gml (<c>audio_is_playing</c>). A paused stream still
## counts as playing, matching GameMaker where paused sounds report playing and paused separately.
func is_bgm_playing(slot : int) -> bool:
	if not is_bgm_slot_valid(slot) or not _bgm_playing[slot]:
		return false

	var player : AudioStreamPlayer = _bgm_players[slot]
	return player != null and (player.playing or player.stream_paused)


## Port of scripts/BGM_IsPaused/BGM_IsPaused.gml (<c>audio_is_paused</c>).
func is_bgm_paused(slot : int) -> bool:
	if not is_bgm_playing(slot):
		return false

	var player : AudioStreamPlayer = _bgm_players[slot]
	return player != null and player.stream_paused


## Port of scripts/BGM_GetAudio/BGM_GetAudio.gml. The reference returns the sound asset index and
## -1 when the slot is invalid; here the logical sound name and "" (C# null) stand in for them
## (call sites such as objects/hint_bgm compare the value against the sound they want).
func get_bgm(slot : int) -> String:
	return _bgm_audio[slot] if is_bgm_slot_valid(slot) else ""


## Port of scripts/BGM_SetPitch/BGM_SetPitch.gml (<c>audio_sound_pitch</c>): only applies while playing.
func set_bgm_pitch(slot : int, pitch : float) -> bool:
	if not is_bgm_slot_valid(slot) or not is_bgm_playing(slot):
		return false

	var player : AudioStreamPlayer = _bgm_players[slot]
	if player == null:
		return false

	player.pitch_scale = pitch
	return true


## Port of scripts/BGM_SetVolume/BGM_SetVolume.gml (<c>audio_sound_gain</c>): linear gain 0..1,
## faded over fade_seconds seconds. The reference converts its frame argument with
## <c>argument[2]*(1000/game_get_speed(gamespeed_fps))</c> ms, i.e. frames/60 seconds.
func set_bgm_volume(slot : int, volume : float, fade_seconds : float = 0.0) -> bool:
	if not is_bgm_slot_valid(slot) or volume < 0.0 or not is_bgm_playing(slot):
		return false

	var player : AudioStreamPlayer = _bgm_players[slot]
	if player == null:
		return false

	if fade_seconds > 0.0:
		_fade_from[slot] = player.volume_linear
		_fade_to[slot] = volume
		_fade_duration[slot] = fade_seconds
		_fade_elapsed[slot] = 0.0
	else:
		_fade_duration[slot] = 0.0
		_fade_elapsed[slot] = 0.0
		player.volume_linear = volume

	return true


## Port of the reference gameover loop (<c>for i&lt;6 BGM_Stop(i)</c>): stops every music slot.
func stop_all_bgm() -> void:
	for slot : int in range(BgmSlotCount):
		stop_bgm(slot)


## Port of the raw <c>audio_play_sound(sound, 0, false)</c> call sites (no SFX wrapper exists in the
## reference). Creates a dedicated player so overlapping copies of one sound behave like GameMaker
## sound instances; it frees itself when playback finishes. Returns null when the sound is missing.
func play_sfx(sound_name : String, volume_linear : float = 1.0, pitch : float = 1.0, loop : bool = false) -> AudioStreamPlayer:
	var stream : AudioStream = load_stream(sound_name)
	if stream == null:
		return null

	var player : AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = "Sfx_" + sound_name
	player.bus = _resolve_bus(SfxBusName)
	player.stream = _prepare_stream(stream, loop)
	player.volume_linear = volume_linear
	player.pitch_scale = pitch

	add_child(player)
	_sfx.append({"name": sound_name, "player": player})
	player.finished.connect(_on_sfx_finished.bind(player))
	player.play()
	return player


## Port of <c>audio_play_sound(name, 0, false)</c> (ISoundPlayer): volume_db is in decibels.
func play_sound(sound_name : String, volume_db : float = 0.0, loop : bool = false) -> void:
	var player : AudioStreamPlayer = play_sfx(sound_name, 1.0, 1.0, loop)
	if player != null:
		player.volume_db = volume_db


## Port of the raw <c>audio_stop_sound(sound)</c> call site (stops every copy). Returns how many stopped.
func stop_sfx(sound_name : String) -> int:
	if sound_name.is_empty():
		return 0

	var stopped : int = 0
	for i : int in range(_sfx.size() - 1, -1, -1):
		var entry : Dictionary = _sfx[i]
		if String(entry["name"]) != sound_name:
			continue

		var player : AudioStreamPlayer = entry["player"] as AudioStreamPlayer
		if player != null and is_instance_valid(player):
			player.stop()
			player.queue_free()

		_sfx.remove_at(i)
		stopped += 1

	return stopped


## Port of the raw <c>audio_stop_all()</c> call site: stops every one-shot effect.
func stop_all_sfx() -> void:
	for i : int in range(_sfx.size() - 1, -1, -1):
		var player : AudioStreamPlayer = _sfx[i]["player"] as AudioStreamPlayer
		if player != null and is_instance_valid(player):
			player.stop()
			player.queue_free()

		_sfx.remove_at(i)


## Port of <c>audio_stop_all()</c> (objects/gameover/Create_0.gml): every slot and every effect.
func stop_all_sounds() -> void:
	stop_all_bgm()
	stop_all_sfx()


## Number of live one-shot players for a logical sound name. Used to observe
## <c>audio_stop_sound</c> call sites (the text voice restarts one instance per char).
func sfx_count(sound_name : String) -> int:
	var count : int = 0
	for entry : Dictionary in _sfx:
		var player : AudioStreamPlayer = entry["player"] as AudioStreamPlayer
		if String(entry["name"]) == sound_name and player != null and is_instance_valid(player):
			count += 1

	return count


## Port of <c>audio_exists</c>: true when the logical sound name resolves to an imported stream.
func has_sound(sound_name : String) -> bool:
	return load_stream(sound_name) != null


## Resolves a logical sound name (e.g. <c>snd_menu_switch</c>, or a full res:// path) to its imported
## stream, caching the result. Missing assets log a warning instead of throwing (asserts are non-fatal).
func load_stream(sound_name : String) -> AudioStream:
	if sound_name.is_empty():
		return null

	if _streams.has(sound_name):
		return _streams[sound_name] as AudioStream

	for path : String in _candidate_paths(sound_name):
		if not ResourceLoader.exists(path):
			continue

		var stream : AudioStream = load(path) as AudioStream
		if stream == null:
			continue

		_streams[sound_name] = stream
		return stream

	push_warning("AudioService: sound '%s' was not found under %s." % [sound_name, AudioRoot])
	return null


static func _candidate_paths(sound_name : String) -> Array[String]:
	if sound_name.begins_with("res://"):
		return [sound_name]

	var lower : String = sound_name.to_lower()
	if lower.ends_with(".wav") or lower.ends_with(".ogg") or lower.ends_with(".mp3"):
		return [AudioRoot + sound_name]

	return [AudioRoot + sound_name + ".wav", AudioRoot + sound_name + ".ogg"]


## Creates a per-playback copy of the stream and applies the loop flag, because the imported assets
## are shared by every call site (<c>edit/loop_mode=0</c>) and must never be mutated in place.
## The loop bracket itself is applied by step() (<c>BGM_Step</c>), exactly as in the reference.
static func _prepare_stream(source : AudioStream, loop : bool) -> AudioStream:
	var stream : AudioStream = source.duplicate() as AudioStream
	var wav : AudioStreamWAV = stream as AudioStreamWAV
	if wav != null:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		if loop:
			wav.loop_begin = 0
			var frames : int = int(round(wav.get_length() * wav.mix_rate))
			if frames > 1:
				wav.loop_end = frames - 1
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop

	return stream


## Port of <c>audio_play_sound</c>'s implicit bus/instance handling for one music slot.
func _ensure_player(slot : int) -> AudioStreamPlayer:
	var existing : AudioStreamPlayer = _bgm_players[slot]
	if existing != null and is_instance_valid(existing):
		return existing

	var player : AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = "Bgm%d" % slot
	player.bus = _resolve_bus(BgmBusName)
	player.finished.connect(_on_bgm_finished.bind(slot))
	add_child(player)
	_bgm_players[slot] = player
	return player


func _on_bgm_finished(slot : int) -> void:
	_bgm_playing[slot] = false


func _on_sfx_finished(player : AudioStreamPlayer) -> void:
	for i : int in range(_sfx.size() - 1, -1, -1):
		if _sfx[i]["player"] == player:
			_sfx.remove_at(i)

	if is_instance_valid(player):
		player.queue_free()


static func _resolve_bus(preferred : String) -> String:
	if not preferred.is_empty() and AudioServer.get_bus_index(preferred) >= 0:
		return preferred

	return "Master"
