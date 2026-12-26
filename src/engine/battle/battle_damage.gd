class_name BattleDamage
extends Node2D
## Port of objects/battle_damage (Create_0, Step_0, Alarm_0, Alarm_1, Draw_0): the floating damage
## number, the miss sprite and the enemy HP drain bar.

## GameMaker's c_dkgray (rgb 64,64,64): the backing of the enemy HP bar (Draw_0.gml).
const BarBackColor : Color = Color(64.0 / 255.0, 64.0 / 255.0, 64.0 / 255.0)

## GameMaker's c_lime (rgb 0,255,0): the drained portion of the enemy HP bar (Draw_0.gml).
const BarFillColor : Color = Color(0.0, 1.0, 0.0)

## Reference DAMAGE; negative/zero shows the miss sprite instead of digits.
var damage : int = 0

## Reference COLOR.
var color : Color = Color.RED

## Reference DISPLAY_TIME (60 frames).
var display_time : float = BattleTime.from_frames(60.0)

## Reference BAR_VISIBLE.
var bar_visible : bool = true

## Reference BAR_WIDTH.
var bar_width : float = 100.0

## Reference BAR_HP_MAX.
var bar_hp_max : float = 1.0

## Reference BAR_HP_ORIGINAL.
var bar_hp_original : float = 0.0

## Reference BAR_HP_TARGET.
var bar_hp_target : float = 0.0

## Reference BAR_DURATION (45 frames).
var bar_duration : float = BattleTime.from_frames(45.0)

## Reference _bar_hp, tweened from original to target (public for AnimService).
var bar_hp : float = 0.0

## Reference xstart: the anchor of the HP bar and miss sprite, fixed while the damage number bobs
## with x/y. The reference never initialises them (the object is never instantiated there), so
## the port defaults them to the creation position.
var start_x : float = NAN

## Reference ystart; see start_x.
var start_y : float = NAN

var _delay : float = BattleTime.from_frames(1.0)
var _life : float = 0.0
# battle_damage/Alarm_0.gml: vspeed = -4/1.5 and gravity = 0.5/2 (per frame and per frame^2).
var _vspeed : float = -4.0 / 1.5 * GameConstants.FramesPerSecond
var _gravity : float = 0.5 / 2.0 * GameConstants.FramesPerSecond * GameConstants.FramesPerSecond
var _started : bool = false


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.UI, visible=false, alarm[0]=1, vspeed=-4, gravity=0.5.
	# GameMaker skips the Draw event while visible is false, so the popup stays hidden until
	# Alarm_0 flips visible back on after the one-frame delay.
	z_index = 300  # -(DEPTH_BATTLE.UI)
	visible = false
	if is_nan(start_x):
		start_x = position.x
	if is_nan(start_y):
		start_y = position.y


func _process(delta : float) -> void:
	if not _started:
		_delay -= delta
		if _delay > 0.0:
			return

		_started = true
		visible = true
		# Alarm_0.gml: alarm[1] = display_time + 1 frames, counted after the one-frame delay.
		_life = display_time + BattleTime.from_frames(1.0)
		var boot : GameBootstrap = GameBootstrap.instance
		if boot != null and boot.anim != null:
			boot.anim.tween(self, "bar_hp", AnimTween.Linear, AnimEase.In, bar_hp_original, bar_hp_target - bar_hp_original, bar_duration)

	_life -= delta

	# Step_0.gml: rise then fall until the number is back at its start height.
	if position.y > start_y:
		_gravity = 0.0
		_vspeed = 0.0
		position = Vector2(position.x, start_y)
	elif _gravity > 0.0:
		_vspeed += _gravity * delta
		position += Vector2(0.0, _vspeed * delta)

	# Alarm_1.gml: display_time + 1 -> destroy.
	if _life <= 0.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if bar_visible and damage > 0 and bar_hp_max > 0.0:
		# Draw_0.gml: draw_sprite_ext(spr_pixel, 0, xstart - bar_width/2, ystart + 18,
		# bar_width, 13, 0, c_dkgray, 1) then the same rect scaled by bar_width/bar_hp_max*_bar_hp
		# in c_lime. spr_pixel has a top-left origin, so the rect starts at those coordinates.
		var bar_left : float = start_x - position.x - bar_width / 2.0
		var bar_top : float = start_y - position.y + 18.0
		draw_rect(Rect2(bar_left, bar_top, bar_width, 13.0), BarBackColor)
		draw_rect(Rect2(bar_left, bar_top, bar_width * (bar_hp / bar_hp_max), 13.0), BarFillColor)

	if damage <= 0:
		var miss : Texture2D = BattleSprites.frame_texture("spr_battle_damage_miss", 0)
		# Draw_0.gml: draw_sprite_ext(spr_battle_damage_miss, 0, xstart, y, 1, 1, 0, c_gray, 1);
		# spr_battle_damage_miss has a middle-centre origin, so it is centred on (xstart, y).
		if miss != null:
			draw_texture(miss,
				Vector2(start_x - position.x - miss.get_width() / 2.0, -miss.get_height() / 2.0),
				Color(128.0 / 255.0, 128.0 / 255.0, 128.0 / 255.0, 1.0))
		return

	# Draw_0.gml: spr_battle_damage has a middle-centre origin (30x30); the first digit is
	# centred on x - (LEN-1)*((SPR_W+1)/2) for odd lengths and x - (SPR_W/2 + (LEN/2-1)*(SPR_W+1))
	# for even ones, then every digit is drawn at (draw_x, y) with a stride of SPR_W + 1.
	var text_value : String = str(damage)
	var sample : Texture2D = BattleSprites.frame_texture("spr_battle_damage", 0)
	var sprite_width : float = float(sample.get_width()) if sample != null else 30.0
	var length : int = text_value.length()
	var draw_x : float = 0.0
	if length % 2 != 0:
		draw_x -= (length - 1) * ((sprite_width + 1.0) / 2.0)
	else:
		draw_x -= (sprite_width / 2.0) + (length / 2 - 1) * (sprite_width + 1.0)

	for i in range(length):
		var character : String = text_value.substr(i, 1)
		var frame : int = character.unicode_at(0) - "0".unicode_at(0)
		var digit : Texture2D = BattleSprites.frame_texture("spr_battle_damage", frame)
		if digit != null:
			draw_texture(digit, Vector2(draw_x - digit.get_width() / 2.0, -digit.get_height() / 2.0), color)
		draw_x += sprite_width + 1.0
