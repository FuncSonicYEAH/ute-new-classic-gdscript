class_name Gameover
extends Node2D
## Port of objects/gameover (Create_0, Alarm_0, Alarm_1, Alarm_2): the soul shatter sequence.
## The GML used three chained alarms (40, 80, 100 frames); the port runs them off an accumulated
## clock in seconds. The visual is drawn in room space at the death position stored in the temp
## flags, exactly like the reference object's own sprite.

## Reference alarm[0] = 40 frames.
const BreakDelaySeconds : float = 40.0 / 60.0

## Reference alarm[1] = 80 frames after Alarm_0.
const ShardDelaySeconds : float = 80.0 / 60.0

## Reference alarm[2] = 100 frames (empty body; keeps the node alive).
const HoldSeconds : float = 100.0 / 60.0

## Number of shards created by Alarm_1 (reference repeat(6)).
const ShardCount : int = 6

var _elapsed : float = 0.0
var _phase : int = 0
var _breakFrames : SpriteFrames = null
var _hidden : bool = false
var _soulPosition : Vector2 = Vector2(320.0, 240.0)
var _shardsSpawned : int = 0


## Reference x/y read from FLAG_TEMP_GAMEOVER_SOUL_X/Y (room coordinates).
func soul_position() -> Vector2:
	return _soulPosition


## 0 = waiting, 1 = cracked soul, 2 = shattered, 3 = alarm[2] elapsed.
func phase() -> int:
	return _phase


## The soul sprite is only drawn from Alarm_0 (spr_battle_soul_break) until Alarm_1 hides it.
func soul_visible() -> bool:
	return _phase > 0 and not _hidden


## Shards created by the sequence.
func shards_spawned() -> int:
	return _shardsSpawned


func _ready() -> void:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null:
		# Create_0.gml: read the death position, then stop every BGM slot and all sounds.
		var temp : SaveZone = boot.save.temp_general
		_soulPosition = Vector2(
			temp.get_double(Flags.TempGameoverSoulX, 320.0),
			temp.get_double(Flags.TempGameoverSoulY, 240.0))

		for slot : int in range(AudioService.BgmSlotCount):
			boot.audio.stop_bgm(slot)

		boot.audio.stop_all_sounds()

	position = _soulPosition
	_breakFrames = SpriteLibrary.frames("spr_battle_soul_break")


func _process(delta : float) -> void:
	_elapsed += delta
	var boot : GameBootstrap = GameBootstrap.instance

	# Alarm_0.gml: sprite_index = spr_battle_soul_break; audio_play_sound(snd_break_0); alarm[1] = 80
	if _phase == 0 and _elapsed >= BreakDelaySeconds:
		_phase = 1
		if boot != null:
			boot.audio.play_sound("snd_break_0")
		queue_redraw()

	# Alarm_1.gml: visible = false; repeat(6) instance_create_depth(..., gameover_shard); audio_play_sound(snd_break_1)
	if _phase == 1 and _elapsed >= BreakDelaySeconds + ShardDelaySeconds:
		_phase = 2
		_hidden = true
		_spawn_shards()
		if boot != null:
			boot.audio.play_sound("snd_break_1")
		queue_redraw()

	# Alarm_2.gml: empty body in the reference; the port just records that it elapsed.
	if _phase == 2 and _elapsed >= BreakDelaySeconds + ShardDelaySeconds + HoldSeconds:
		_phase = 3


func _draw() -> void:
	if _hidden:
		return

	# objects/gameover has no Draw event and spriteId is null: until Alarm_0 sets
	# sprite_index = spr_battle_soul_break (40 frames) the room stays black.
	if _phase == 0:
		return

	var cracked : Texture2D = null
	if _breakFrames != null:
		cracked = _breakFrames.get_frame_texture("default", 0)
	if cracked != null:
		draw_texture(cracked, -SpriteLibrary.origin("spr_battle_soul_break"))


func _spawn_shards() -> void:
	var parent : Node = get_parent() if get_parent() != null else self
	for i : int in range(ShardCount):
		var shard : GameoverShard = GameoverShard.new()
		shard.name = "Shard%d" % i
		shard.position = _soulPosition
		parent.add_child(shard)
		_shardsSpawned += 1
