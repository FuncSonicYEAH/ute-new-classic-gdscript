class_name BattleSoul
extends Node2D
## Port of objects/battle_soul (Create_0, Step_0, Draw_0, Other_10, Other_11) plus the red soul
## movement rules of objects/battle_soul_red.
##
## The reference uses place_meeting(x, y, block) against four frame blocks for clamping; the
## port clamps against BattleBoard.clamp_to_interior() instead (documented deviation), and
## exposes the soul rectangle so bullets can test collisions without a physics engine.

## Reference sprite half size (16x16 sprite, origin 8,8).
const Radius : float = 8.0

## Upper bound on catch-up ticks in one render frame.
const MAX_CATCH_UP_TICKS : int = 600

## Game-frame tolerance so binary rounding does not drop a tick at 144/165 Hz.
const FRAME_EPSILON : float = 1e-9

## Owning battle (assigned by Battle.set_soul).
var battle : Battle = null

## Reference follow_board: the soul follows the board during turns.
var follow_board : bool = false

## Reference moveable: true for the red soul (objects/battle_soul_red).
var moveable : bool = false

## Reference _inv: invulnerability frames counted down per frame.
var inv : int = 0

## True while the invulnerability animation (image_speed 1/2 from frame 1) is running.
var _inv_blinking : bool = false

## Game-frame ticks elapsed inside the current blink cycle (8 ticks per image).
var _inv_blink_tick : int = 0

## Render time accumulated toward the next fixed 60 Hz game-frame tick.
var _frame_accumulator : float = 0.0

## The AnimatedSprite2D child created by BattleSprites.
var _body : AnimatedSprite2D = null

## Sprite name used by this soul (C# protected virtual string SpriteName).
func _get_sprite_name() -> String:
	return "spr_battle_soul"

## Reference x.
var x : float:
	get:
		return position.x
	set(value):
		position = Vector2(value, position.y)

## Reference y.
var y : float:
	get:
		return position.y
	set(value):
		position = Vector2(position.x, value)

## Collision rectangle in world space (16x16 around the soul position).
var soul_rect : Rect2:
	get:
		return Rect2(position - Vector2(Radius, Radius), Vector2(Radius * 2.0, Radius * 2.0))


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.SOUL, image_speed=0.
	z_index = 900  # -(DEPTH_BATTLE.SOUL)
	_body = BattleSprites.create(self, _get_sprite_name())
	BattleSprites.set_frame(_body, 0)


func _process(delta : float) -> void:
	if battle == null:
		return

	# Draw_0.gml: the soul is only visible in these state/menu combinations.
	visible = battle.is_soul_visible

	# Step_0.gml: the follow_board / block-clamp block only runs during
	# TURN_PREPARATION and IN_TURN. In MENU the soul is positioned by the menu logic and
	# must not be clamped to the board (the button soul sits below the board).
	if battle.state == BattleState.TurnPreparation or battle.state == BattleState.InTurn:
		if follow_board:
			if battle.board != null:
				position += battle.board.delta

		if moveable and battle.state == BattleState.InTurn:
			_move_red_soul(delta)

		# Step_0.gml: keep the soul inside the board frame (block collision).
		if battle.board != null:
			position = battle.board.clamp_to_interior(position, Vector2(Radius, Radius))

	# Step_0.gml runs once per fixed 60 Hz game step, while _process(delta) runs at the
	# display refresh rate. Accumulate render time into whole game frames and run the
	# invulnerability/blink block once per fixed frame; otherwise a 144 Hz display would drain
	# inv and cycle the blink 2.4x faster than the reference.
	if delta > 0.0 and not is_nan(delta) and not is_inf(delta):
		_frame_accumulator += delta * GameConstants.FramesPerSecond
		var catch_up : int = 0
		while _frame_accumulator >= 1.0 - FRAME_EPSILON and catch_up < MAX_CATCH_UP_TICKS:
			catch_up += 1
			_frame_accumulator -= 1.0
			if _frame_accumulator < 0.0:
				_frame_accumulator = 0.0
			_step_invulnerability_frame()

	# Step_2.gml: hp <= 0 sends the game to the gameover room (handled by Battle).
	var player : PlayerService = battle.player
	if player != null and player.hp <= 0:
		battle.on_player_died()


## One fixed 60 Hz Step_0.gml invulnerability/blink tick. On the first afflicted tick the
## reference sets image_speed = 1/2 and image_index = 1; the sprite's playbackSpeed (15 fps)
## becomes 7.5 fps, i.e. 8 game frames per image: frame 1 for the first eight ticks, frame 0
## for the next eight. The tick that decrements inv to 0 still keeps image_speed = 1/2 and the
## current image; the following tick's else branch resets image_speed = 0 and image_index = 0.
func _step_invulnerability_frame() -> void:
	if inv > 0:
		if not _inv_blinking:
			_inv_blinking = true
			_inv_blink_tick = 0
			if _body != null:
				_body.speed_scale = 0.5
			BattleSprites.set_frame(_body, 1)
		else:
			_inv_blink_tick += 1
			BattleSprites.set_frame(_body, 1 if _inv_blink_tick / 8 % 2 == 0 else 0)
		inv -= 1
		# Step_0.gml only decrements _inv in this branch; the tick that takes it to 0
		# still keeps image_speed = 1/2 and the current image. The else branch below
		# resets image_speed = 0 and image_index = 0 on the following tick.
	elif _inv_blinking or (_body != null and _body.frame != 0):
		_stop_invincibility_blink()


## Reference end of the blink block: image_speed = 0, image_index = 0.
func _stop_invincibility_blink() -> void:
	_inv_blinking = false
	if _body == null:
		return
	_body.stop()
	_body.speed_scale = 1.0
	BattleSprites.set_frame(_body, 0)


## objects/battle_soul_red/Step_0.gml: player speed movement, half speed while cancel is held.
func _move_red_soul(delta : float) -> void:
	var battle_ref : Battle = battle
	if battle_ref == null:
		return
	var player : PlayerService = battle_ref.player
	if player == null:
		return

	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null:
		return
	var input : InputService = boot.input
	if input == null:
		return

	var speed : float = player.spd_total
	if input.is_held(UtInput.Cancel):
		speed /= 2.0
	if speed <= 0.0:
		return

	# battle_soul_red/Step_0.gml: repeat(SPD*10) of 0.1 px steps, each axis moved
	# independently while its edge point does not meet a block. Only the outer board frame
	# exists in the reference, so per-axis clamping to the board interior is equivalent;
	# diagonal movement is not normalised (each axis moves the full distance).
	var distance : float = speed * delta * GameConstants.FramesPerSecond
	var direction : Vector2 = Vector2.ZERO

	if input.is_held(UtInput.Right):
		direction.x += 1.0
	if input.is_held(UtInput.Left):
		direction.x -= 1.0
	if input.is_held(UtInput.Down):
		direction.y += 1.0
	if input.is_held(UtInput.Up):
		direction.y -= 1.0

	if direction == Vector2.ZERO:
		return

	var target : Vector2 = position + direction * distance
	var board : BattleBoard = battle_ref.board
	if board != null:
		var clamped : Vector2 = board.clamp_to_interior(target, Vector2(Radius, Radius))
		# Per-axis motion: an axis blocked by the frame stops while the other keeps moving.
		if direction.x != 0.0:
			position = Vector2(clamped.x, position.y)
		if direction.y != 0.0:
			position = Vector2(position.x, clamped.y)
	else:
		position = target


## Other_11.gml (Hurt): grants invulnerability, plays snd_hurt and shakes the camera.
func hurt() -> void:
	var player : PlayerService = null
	if battle != null:
		player = battle.player
	inv = player.inv_total if player != null else 0
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null:
		if boot.audio != null:
			boot.audio.play_sound("snd_hurt")
		if boot.world != null and boot.world.camera != null:
			boot.world.camera.shake(2.0, 2.0, 4.0, 4.0)


## Other_10.gml (Bullet collision): only hurts while not invulnerable.
func on_bullet_collision(bullet : BattleBullet = null) -> void:
	if inv > 0:
		return

	if bullet != null:
		if battle != null:
			battle.call_bullet_event_soul_collision(bullet)
	else:
		if battle != null:
			battle.call_soul_event_hurt()
