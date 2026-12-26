class_name BattleMenuFightKnife
extends Node2D
## Port of objects/battle_menu_fight_knife (Create_0, Alarm_0, Alarm_1, Step_0, Other_10, Other_12,
## Draw_0): the swinging knife that selects the fight damage multiplier.

## Reference sprite width / 2 used by the damage falloff (spr_battle_menu_fight_bg.Width/2).
const AimWidth : float = 273.0

## Owning battle.
var battle : Battle = null

## Reference _input_acceptable.
var input_acceptable : bool = true

## Reference _aim_image: the aiming sprite blinks on alarm[0].
var aim_image : bool = false

## Reference _aim_x; tweened across the board.
var aim_x : float = 0.0

## Reference image_alpha: 1 until Other_12 (End) fades the knife out.
var image_alpha : float = 1.0

## Reference image_xscale, tweened 1 -> -1 by Other_12 (End).
var flip : float:
	get:
		return _flip
	set(value):
		_flip = value
		queue_redraw()

var _flip : float = 1.0
var _blink_active : bool = false
var _blink : float = 0.0
var _travel : float = 0.0
var _aim_end : float = 0.0
var _armed : bool = false
var _ending : bool = false
var _end_timer : float = 0.0


func _ready() -> void:
	# Create_0.gml: event_inherited (x=board.x, y=board.y, sprite=spr_battle_menu_fight_bg with
	# image_xscale=1 and image_alpha=1), _dir=choose(DIR.LEFT, DIR.RIGHT), _input_acceptable=true,
	# _aim_x=0, _aim_image=0. alarm[0] is NOT armed here: the reticle only starts toggling its two
	# frames when Step_0 sets alarm[0]=1 on a confirmed strike.
	_travel = BattleTime.from_frames(90.0)

	if battle == null or battle.board == null:
		return
	var board : BattleBoard = battle.board

	position = Vector2(board.x, board.y)
	# aimW = sprite_get_width(spr_battle_menu_fight_aim) (14 px): the reticle sweeps from just
	# outside one board edge to just outside the other over 90 linear frames.
	var aim_half : float = BattleSprites.size("spr_battle_menu_fight_aim").x / 2.0
	var sweep : float = board.left + board.right + aim_half * 2.0
	var from_left : bool = randi() % 2 == 0
	if from_left:
		# LEFT: _aim_x = x + right + aimW/2; Anim_Create(change = -(left+right+aimW), 90).
		aim_x = board.x + board.right + aim_half
		_aim_end = aim_x - sweep
	else:
		# RIGHT: _aim_x = x - left - aimW/2; Anim_Create(change = +(left+right+aimW), 90).
		aim_x = board.x - board.left - aim_half
		_aim_end = aim_x + sweep

	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.anim != null:
		boot.anim.tween(self, "aim_x", AnimTween.Linear, AnimEase.InOut, aim_x, _aim_end - aim_x, _travel)


func _process(delta : float) -> void:
	var battle_ref : Battle = battle
	if battle_ref == null:
		return

	# GameMaker redraws every instance every frame: the reticle (drawn in _draw at aim_x, which is
	# written by the AnimService tween through reflection and sends no CanvasItem notification)
	# must follow the tween on every frame, not only when the blink alarm fires.
	queue_redraw()

	# Alarm_0.gml: _aim_image=!_aim_image; alarm[0]=5 (armed by Step_0 on a confirmed strike).
	if _blink_active:
		_blink -= delta
		if _blink <= 0.0:
			aim_image = not aim_image
			_blink += BattleTime.from_frames(5.0)

	if _ending:
		# Other_12.gml: alarm[1] = TIME (30) -> Alarm_1 destroys the instance.
		_end_timer -= delta
		if _end_timer <= 0.0:
			queue_free()
		return

	_travel -= delta
	if _travel <= 0.0:
		# Step_0.gml: the reticle reached the far edge -> Battle_SetMenuFightDamage(-1),
		# Battle_EndMenuFightAim(), _input_acceptable=false.
		battle_ref.set_menu_fight_damage(-1)
		battle_ref.end_menu_fight_aim()
		input_acceptable = false
		return

	if not input_acceptable or battle_ref.menu != BattleMenu.FightAim:
		return
	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null or boot.input == null:
		return
	var input : InputService = boot.input

	# The aim menu is opened by the same CONFIRM press that would otherwise be seen here on the
	# next frame (Godot keeps the override for more than one frame). Require a release first so
	# the knife cannot auto-confirm on the very press that spawned it.
	if not _armed:
		if not input.is_pressed(UtInput.Confirm):
			_armed = true
		return

	if input.is_pressed(UtInput.Confirm):
		_attack()


## GML round() is banker's rounding: exact halves go to the nearest even integer.
## Godot's roundf() uses the same midpoint rule.
static func round_damage(damage : float) -> float:
	return roundf(damage)


## Step_0.gml confirm branch: calculates and stores the damage.
func _attack() -> void:
	var battle_ref : Battle = battle
	if battle_ref == null:
		return
	var player : PlayerService = battle_ref.player
	if player == null:
		return

	# Battle_GetEnemyDEF(Battle_ConvertMenuChoiceEnemyToEnemySlot(choice)).
	var enemy : BattleEnemy = battle_ref.enemy_for_menu_choice(battle_ref.menu_choice_enemy)
	# Anim_Destroy(id,"_aim_x"): the reticle freezes where the strike landed.
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.anim != null:
		boot.anim.destroy(self, "aim_x")
	var distance : float = absf(aim_x - position.x)
	var damage : float = float(player.atk_total) - (enemy.def if enemy != null else 0.0) + randf() * 2.0
	damage = damage * 2.2 if distance <= 12.0 else damage * (1.0 - distance / AimWidth) * 2.0
	damage = round_damage(damage)
	if damage < 1.0:
		damage = 1.0

	# No sound here: snd_slice belongs to the slash animation (battle_menu_fight_anim_knife).
	battle_ref.set_menu_fight_damage(int(damage))
	battle_ref.set_menu_fight_anim_time(BattleTime.from_frames(50.0))
	battle_ref.set_menu_fight_damage_time(BattleTime.from_frames(45.0))
	battle_ref.end_menu_fight_aim()
	input_acceptable = false
	# The boundary check in Step_0 is also what ends the aim window on a miss; on a hit the
	# _input_acceptable flag gates it, but keep the timer out of the way as well.
	_travel = 1.7976931348623157e308
	# alarm[0]=1: the reticle starts blinking while the slash / damage plays.
	_blink_active = true
	_blink = BattleTime.from_frames(1.0)


## Other_12.gml (End): 30 frame tween image_xscale 1 -> -1 and image_alpha 1 -> 0, then Alarm_1
## destroys the instance. In the reference it is reached through
## with(battle_menu_fight) event_user(END) in Battle_EndMenu.
func end() -> void:
	if _ending:
		return
	_ending = true
	input_acceptable = false
	_end_timer = BattleTime.from_frames(30.0)
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.anim != null:
		boot.anim.tween(self, "flip", AnimTween.Linear, AnimEase.In, 1.0, -1.0, _end_timer)
		boot.anim.tween(self, "image_alpha", AnimTween.Linear, AnimEase.In, 1.0, -1.0, _end_timer)


## Battle_MenuFightEvent dispatch for the knife (in the reference the with(battle_menu_fight)
## dispatch reaches the child object): Other_10 (Anim) spawns the slash when damage is not a
## miss, Other_12 (End) fades the knife out; Other_11 (Damage) is empty.
func notify(menu_fight_event : int) -> void:
	match menu_fight_event:
		BattleMenuFightEvent.Anim:
			if battle != null:
				battle.spawn_fight_anim()
		BattleMenuFightEvent.End:
			end()


func _draw() -> void:
	# Draw_0.gml:
	#   draw_self();                      // the inherited target bg with image_xscale / image_alpha
	#   if(image_alpha == 1){ draw_sprite(spr_battle_menu_fight_aim, _aim_image, _aim_x, y); }
	var bg : Texture2D = BattleSprites.frame_texture("spr_battle_menu_fight_bg", 0)
	if bg != null and image_alpha > 0.0:
		var origin : Vector2 = BattleSprites.origin("spr_battle_menu_fight_bg")
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(_flip, 1.0))
		draw_texture(bg, -origin, Color(1.0, 1.0, 1.0, image_alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if image_alpha < 1.0:
		return
	var aim : Texture2D = BattleSprites.frame_texture("spr_battle_menu_fight_aim", 1 if aim_image else 0)
	if aim == null:
		return
	draw_texture(aim, Vector2(aim_x - position.x - aim.get_width() / 2.0, -aim.get_height() / 2.0))
