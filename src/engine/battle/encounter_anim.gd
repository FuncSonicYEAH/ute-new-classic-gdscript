class_name EncounterAnim
extends Node2D
## Port of objects/encounter_anim (Create_0, Alarm_0..3, Draw_64, CleanUp_0): the encounter
## transition - the "!" over the player, the room going black, the soul flashing three times, the
## soul flying to its battle slot and the fade into the battle scene.

enum EncounterStage {
	Exclamation,
	Blackout,
	Flash,
	Travel,
	Finished,
}

## Encounter to start once the animation ends (reference _encounter).
var encounter_id : int = 0

## Reference _exclam: show the "!" marker before the screen goes black.
var exclam : bool = true

## Reference _quick: halves the flash and travel waits.
var quick : bool = false

## Reference _soul_x: where the soul lands in battle (Encounter_GetSoulX).
var soul_x : float = 48.0

## Reference _soul_y: vertical landing point (Encounter_GetSoulY, 454).
var soul_y : float = 454.0

## Reference Encounter_IsPauseBGM: pause slot 0 when the screen goes black.
var pause_bgm : bool = true

## Colour of the closing Fader_Fade(-1, 0, 20).
var color : Color = Color.BLACK

var _phase : int = EncounterStage.Exclamation
var _timer : float = 0.0
var _flash : int = 0
var _marker_shown : bool = false
var _draw_black : bool = false
var _draw_player : bool = false
var _draw_soul : bool = false
var _soul_pos : Vector2 = Vector2.ZERO
var _soul_from : Vector2 = Vector2.ZERO
var _soul_to : Vector2 = Vector2.ZERO
var _travel_elapsed : float = 0.0
var _travel_frames : float = 1.0
var _player : CharPlayer = null

## Current animation stage; the reference keeps this implicit across its four alarms.
var stage : int:
	get:
		return _phase

## Current soul draw position on the 640x480 UI canvas (_draw_soul_x/_y).
var soul_position : Vector2:
	get:
		return _soul_pos

## True while the black overlay is drawn (_draw_black).
var is_blackout : bool:
	get:
		return _draw_black

## True while the player snapshot is drawn (_draw_player).
var shows_player : bool:
	get:
		return _draw_player


## Alarm_0.gml guard: the encounter must still be registered and char_player must exist. When the
## guard fails the alarm destroys the animation without showing the marker, notifying anyone or
## starting a battle.
var _is_encounter_valid : bool:
	get:
		var boot : GameBootstrap = GameBootstrap.instance
		if boot == null or boot.encounters == null or not boot.encounters.is_exists(encounter_id):
			return false
		return _player != null and is_instance_valid(_player) and _player.is_inside_tree()


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_UI.ENCOUNTER_ANIM, _moveable_encounter=false on the player.
	z_index = 300  # -(DEPTH_UI.ENCOUNTER_ANIM)
	var found : Char = Char.find_player()
	_player = found as CharPlayer
	if _player == null:
		# Alarm_0.gml destroys the instance when char_player does not exist.
		queue_free()
		return

	_player.moveable_encounter = false
	_timer = 1.0  # alarm[0] = 1


func _exit_tree() -> void:
	# CleanUp_0.gml: hand movement back to the player, including an early free.
	if _player != null and is_instance_valid(_player):
		_player.moveable_encounter = true


func _process(delta : float) -> void:
	if _phase == EncounterStage.Finished:
		return

	var frames : float = delta * GameConstants.FramesPerSecond
	_timer -= frames

	match _phase:
		EncounterStage.Exclamation:
			if _timer <= 0.0:
				_show_exclamation()
		EncounterStage.Blackout:
			if _timer <= 0.0:
				_enter_blackout()
		EncounterStage.Flash:
			if _timer <= 0.0:
				_advance_flash(frames)
		EncounterStage.Travel:
			_advance_travel(frames)
			if _timer <= 0.0:
				_begin_wipe()

	queue_redraw()


## Stops the alarm chain and schedules the node for removal (CleanUp_0 restores the player).
func _release() -> void:
	_phase = EncounterStage.Finished
	queue_free()


## Alarm_0: draw the "!" over the player, then wait its 30..39 frame lifetime.
func _show_exclamation() -> void:
	if not _is_encounter_valid:
		# Alarm_0.gml else-branch: instance_destroy().
		_release()
		return

	if exclam and not _marker_shown:
		_marker_shown = true
		var time : int = 30 + randi_range(0, 10)
		var marker : Exclamation = Exclamation.new()
		marker.name = "Exclamation"
		marker.time = BattleTime.from_frames(float(time))

		var parent : Node = _player.get_parent()
		if parent == null:
			parent = self
		parent.add_child(marker)
		marker.position = _player.position - Vector2(0.0, _sprite_height())
		_sound("snd_exclamation")
		# Alarm_0.gml sets alarm[1] = time, so Alarm_1 (the black overlay) fires time frames
		# later with no extra frame in between.
		_phase = EncounterStage.Blackout
		_timer = float(time)
		return

	_phase = EncounterStage.Blackout
	_timer = 1.0  # alarm[1] = 1


## Alarm_1: black overlay, the player snapshot and the soul at its start position.
func _enter_blackout() -> void:
	_draw_black = true
	_draw_player = true
	_draw_soul = false
	_flash = 0
	# Alarm_1.gml: (px - camera.x) * 2, (py - sprite_height + 17 - camera.y) * 2.
	_soul_pos = _screen_position() + Vector2(0.0, 17.0 - _sprite_height()) * _camera_scale()

	if pause_bgm:
		var boot : GameBootstrap = GameBootstrap.instance
		if boot != null and boot.audio != null:
			boot.audio.pause_bgm(0)

	_phase = EncounterStage.Flash
	_timer = 1.0  # alarm[2] = 1


## Alarm_2: three soul flashes, then the soul starts moving to its battle slot.
func _advance_flash(frames : float) -> void:
	if _flash < 3:
		_draw_soul = not _draw_soul
		if _draw_soul:
			_flash += 1
			_sound("snd_noise")

		_timer = 2.0 if quick else 4.0  # alarm[2] = 2 * (!_quick ? 2 : 1)
		return

	_draw_player = false
	_draw_soul = true
	_soul_from = _soul_pos
	_soul_to = Vector2(soul_x, soul_y)
	_travel_frames = 15.0 * (1.0 if quick else 2.0)
	_travel_elapsed = 0.0
	_sound("snd_encounter_soul_move")

	_phase = EncounterStage.Travel
	_timer = 20.0 * (1.0 if quick else 2.0)  # alarm[3] = 20 * (!_quick ? 2 : 1)

	# Alarm_2 creates the two tweens inside the alarm event; world/Step_0.gml runs Anim_Step in
	# the same step, so the soul is already one step along on the transition frame.
	_advance_travel(frames)


## Anim_Create on _draw_soul_x / _draw_soul_y: a linear move over 15 * (!_quick ? 2 : 1) frames.
func _advance_travel(frames : float) -> void:
	_travel_elapsed += frames
	var t : float = clampf(_travel_elapsed / _travel_frames, 0.0, 1.0)
	_soul_pos = _soul_from.lerp(_soul_to, t)


## Alarm_3: instant black, Fader_Fade(-1, 0, 20), then Encounter_Start(id, false).
func _begin_wipe() -> void:
	# Encounter_Start re-checks Encounter_IsExists; Encounter_Get* on a missing id would fall
	# back to defaults, so the animation releases itself instead of requesting a battle.
	if not _is_encounter_valid:
		_release()
		return

	_phase = EncounterStage.Finished

	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null:
		if boot.world != null and boot.world.fader != null:
			boot.world.fader.alpha = 1.0

		# Fader_Fade(-1, 0, 20): keeps the room fader's colour, only animates alpha.
		OverworldBridge.request_fade_from_current(0.0, 20.0 / GameConstants.FramesPerSecond)
		if boot.encounters != null:
			boot.encounters.request_battle(encounter_id)
	queue_free()


func _draw() -> void:
	if _draw_black:
		BattleDraw.pixel_rect(self, Rect2(0.0, 0.0, GameConstants.ViewWidth, GameConstants.ViewHeight), Color.BLACK, 1.0)

	if _draw_player:
		_draw_player_sprite()
	if _draw_soul:
		_draw_soul_sprite()


## Draw_64: the player sprite on the 2x GUI canvas, at its current frame and facing.
func _draw_player_sprite() -> void:
	if _player == null:
		return
	var sprite : AnimatedSprite2D = _player.sprite()
	if sprite == null or sprite.sprite_frames == null:
		return

	var texture : Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if texture == null:
		return

	# Draw_64.gml draws on the 2x GUI canvas: world delta * camera scale, sprite scaled by the same.
	var scale_value : Vector2 = _camera_scale()
	draw_set_transform(
		_screen_position(),
		0.0,
		Vector2((-1.0 if sprite.flip_h else 1.0) * scale_value.x, scale_value.y))
	draw_texture(texture, sprite.offset)
	draw_set_transform(Vector2.ZERO)


## Draw_64: the red soul frame at its current animation position.
func _draw_soul_sprite() -> void:
	var texture : Texture2D = BattleSprites.frame_texture("spr_battle_soul_red")
	if texture != null:
		# Draw_64.gml:7-9: draw_sprite(spr_battle_soul_red, 0, _draw_soul_x, _draw_soul_y).
		# _draw_soul_x/y are the soul centre (Alarm_1.gml:3-4); the 16x16 sprite has origin (8,8).
		draw_texture(texture, _soul_pos - BattleSprites.origin("spr_battle_soul_red"))


## World position mapped to the 640x480 GUI canvas (reference multiplies by the view scale).
func _screen_position() -> Vector2:
	return (_player.global_position - _camera_top_left()) * _camera_scale()


static func _camera_scale() -> Vector2:
	var camera : UtCamera = null
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.world != null:
		camera = boot.world.camera
	return Vector2.ONE if camera == null else Vector2(camera.view_scale_x, camera.view_scale_y)


static func _camera_top_left() -> Vector2:
	var camera : UtCamera = null
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.world != null:
		camera = boot.world.camera
	return camera.top_left if camera != null and is_instance_valid(camera) else Vector2.ZERO


func _sprite_height() -> float:
	if _player == null:
		return 0.0
	var sprite : AnimatedSprite2D = _player.sprite()
	if sprite == null or sprite.sprite_frames == null:
		return 0.0
	var texture : Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	return float(texture.get_height()) if texture != null else 0.0


static func _sound(sound_name : String) -> void:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.audio != null:
		boot.audio.play_sound(sound_name)
