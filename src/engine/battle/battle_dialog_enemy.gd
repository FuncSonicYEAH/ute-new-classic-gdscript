class_name BattleDialogEnemy
extends Node2D
## Port of objects/battle_dialog_enemy (Create_0, Alarm_0, Step_0, Draw_0, CleanUp_0): the enemy
## speech bubble. Template 0 is plain text, 1 a dialogue box, 2 text with a spike, 3 text with a
## wide spike and 4 a box with a spike. The text is typed by a TextTyper child with the reference
## prefix {shadow false}{color_text black}{speed 2}{font 2}.
##
## Like the reference, nothing creates this object: Battle's DIALOG state only checks
## instance_exists(battle_dialog_enemy), and no GML file ever calls instance_create for it. The
## class is kept so the port still owns every event file of the object, and it can be spawned by
## hand.

static var _live : Array[BattleDialogEnemy] = []

## Reference TEMPLATE.
var template : int = 0

## Reference DIR (Create_0 default DIR.LEFT).
var direction : int = Dir.Left

## Reference SHOW_SPIKE (Create_0 default true).
var show_spike : bool = true

## Reference WIDE_SPIKE (Create_0 default true).
var wide_spike : bool = true

## Reference UP (Create_0 default 0; Alarm_0 sets it per template).
var up : float = 0.0

## Reference DOWN.
var down : float = 0.0

## Reference LEFT.
var left : float = 0.0

## Reference RIGHT.
var right : float = 0.0

## Reference TEXT (string form of the dialog body).
var text : String = ""

## Reference FAST: the confirm key destroys the bubble immediately.
var fast : bool = false

## Reference text_offset_x (added to the text origin).
var text_offset_x : float = 0.0

## Reference text_offset_y (added to the text origin).
var text_offset_y : float = 0.0

## The typing child (reference TEXT_OBJECT).
var text_object : TextTyper = null

## True once the text object was created.
var started : bool = false

var _delay : float = BattleTime.from_frames(1.0)

## True once the typing child finished (Battle destroys the bubble).
var is_done : bool:
	get:
		return text_object == null or text_object.is_done


## True while any battle_dialog_enemy exists in the tree (instance_exists(battle_dialog_enemy)).
static func is_any_alive() -> bool:
	for i in range(_live.size() - 1, -1, -1):
		var enemy : BattleDialogEnemy = _live[i]
		if not is_instance_valid(enemy) or not enemy.is_inside_tree():
			_live.remove_at(i)
	return _live.size() > 0


static func any_alive() -> bool:
	return is_any_alive()


func _exit_tree() -> void:
	# CleanUp_0.gml destroys TEXT_OBJECT; the port keeps the typer as a child, so Godot frees it here.
	_live.erase(self)
	text_object = null


func _enter_tree() -> void:
	if not _live.has(self):
		_live.append(self)


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.UI_HIGH, visible=false, alarm[0]=1.
	z_index = 700  # -(DEPTH_BATTLE.UI_HIGH)
	visible = false


func _process(delta : float) -> void:
	if not started:
		_delay -= delta
		if _delay <= 0.0:
			_build_text()
		return

	# Step_0.gml: keeps the typer glued to x-left+text_offset_x, y-up+text_offset_y.
	var boot : GameBootstrap = GameBootstrap.instance
	if fast and boot != null and boot.input != null and boot.input.is_pressed(UtInput.Confirm):
		queue_free()
		return

	if text_object != null and is_instance_valid(text_object) and text_object.is_inside_tree():
		text_object.position = _text_position()
	else:
		# Step_0.gml: else if(instance_exists(_inst)) ... else instance_destroy().
		queue_free()


## Alarm_0.gml: applies the template geometry, becomes visible and creates the TextTyper.
func _build_text() -> void:
	started = true
	_apply_template()
	visible = true

	# Create_0.gml:19 creates the text_typer unconditionally; Alarm_0 only assigns its text, so
	# the bubble stays alive even for an empty body until its typer reaches {end}.
	# Reference: "{depth " + ((int)DepthBattle.UiHigh - 10) + "}" = {depth -710} -> z_index 710.
	var prefix : String = "{shadow false}{color_text `black`}{speed 2}{font " + str(TextTyper.FontGroupBattle) \
		+ "}{depth " + str(int(DepthBattle.UiHigh) - 10) + "}"
	text_object = TextTyper.create(self, prefix + text + "{pause}{end}", _text_position(), TextTyper.FontGroupBattle)


## Alarm_0.gml: the per-template geometry table (dir / spike / box extents / text offset).
func _apply_template() -> void:
	match template:
		0:
			direction = Dir.Left
			show_spike = true
			wide_spike = true
			up = 20.0
			down = 65.0
			left = 0.0
			right = 190.0
		1:
			direction = Dir.Right
			show_spike = true
			wide_spike = true
			up = 20.0
			down = 65.0
			left = 190.0
			right = 0.0
		2:
			direction = Dir.Left
			show_spike = true
			wide_spike = false
			up = 42.0
			down = 42.0
			left = 0.0
			right = 65.0
		3:
			direction = Dir.Right
			show_spike = true
			wide_spike = false
			up = 42.0
			down = 42.0
			left = 65.0
			right = 0.0
		4:
			direction = Dir.Left
			show_spike = false
			wide_spike = false
			up = 2.0
			down = 2.0
			left = 24.0
			right = 24.0
			text_offset_y = -6.0


## Reference text origin: Create_0 does instance_create_depth(x-left+text_offset_x, y-up+text_offset_y, ...)
## on the text_typer child, so the offset is relative to this node (not added to a room position).
func _text_position() -> Vector2:
	return Vector2(text_offset_x - left, text_offset_y - up)


func _draw() -> void:
	# Draw_0 draws the frame unconditionally; the template only changes the extents (Alarm_0).
	var width : float = left + right
	var height : float = up + down
	var x : float = -left
	var y : float = -up

	_draw_box(x, y, width, height)
	if show_spike:
		_draw_spike()


## Port of the Draw_0 box: four corner accents placed outside the frame, a one pixel black border and the
## two white fill rects. The reference draws every part with draw_sprite_ext(spr_pixel, ...) so the extents
## are whole pixels; the corner sprite is 11x11 and is mirrored into each quadrant with a negative scale.
func _draw_box(x : float, y : float, width : float, height : float) -> void:
	var corner : Texture2D = BattleSprites.frame_texture("spr_battle_dialog_enemy_corner", 0)
	var cw : float = float(corner.get_width()) if corner != null else 11.0
	var ch : float = float(corner.get_height()) if corner != null else 11.0

	if corner != null:
		# 左上 / 左下 / 右上 / 右下: each accent sits outside the frame and is mirrored into its quadrant.
		draw_set_transform(Vector2(x - cw, y - ch), 0.0, Vector2.ONE)
		draw_texture(corner, Vector2.ZERO, Color.WHITE)
		draw_set_transform(Vector2(x - cw, y + height + ch), 0.0, Vector2(1.0, -1.0))
		draw_texture(corner, Vector2.ZERO, Color.WHITE)
		draw_set_transform(Vector2(x + width + cw, y - ch), 0.0, Vector2(-1.0, 1.0))
		draw_texture(corner, Vector2.ZERO, Color.WHITE)
		draw_set_transform(Vector2(x + width + cw, y + height + ch), 0.0, Vector2(-1.0, -1.0))
		draw_texture(corner, Vector2.ZERO, Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 边框: one pixel per edge, spanning the gap between the corner accents.
	BattleDraw.pixel_rect(self, Rect2(x, y - ch, width, 1.0), Color.BLACK)
	BattleDraw.pixel_rect(self, Rect2(x - cw, y, 1.0, height), Color.BLACK)
	BattleDraw.pixel_rect(self, Rect2(x, y + height + ch - 1.0, width, 1.0), Color.BLACK)
	BattleDraw.pixel_rect(self, Rect2(x + width + cw - 1.0, y, 1.0, height), Color.BLACK)

	# 填充: the reference fills one pixel short of the border on every side.
	BattleDraw.pixel_rect(self, Rect2(x - cw + 1.0, y, cw - 1.0 + width + cw - 1.0, height), Color.WHITE)
	BattleDraw.pixel_rect(self, Rect2(x, y - ch + 1.0, width, ch - 1.0 + height + ch - 1.0), Color.WHITE)


## Port of the Draw_0 spike: the imported triangle sprite, rotated 90 degrees for the vertical directions and
## mirrored for the left/right ones, anchored against the corner accent exactly as the reference does.
func _draw_spike() -> void:
	var sprite_name : String = "spr_battle_dialog_enemy_spike_wide" if wide_spike else "spr_battle_dialog_enemy_spike"
	var spike : Texture2D = BattleSprites.frame_texture(sprite_name, 0)
	if spike == null:
		return

	var corner : Texture2D = BattleSprites.frame_texture("spr_battle_dialog_enemy_corner", 0)
	var cw : float = float(corner.get_width()) if corner != null else 11.0
	var ch : float = float(corner.get_height()) if corner != null else 11.0
	var quarter : float = PI / 2.0

	match direction:
		Dir.Left:
			draw_set_transform(Vector2(-left - cw, 0.0), 0.0, Vector2.ONE)
		Dir.Right:
			draw_set_transform(Vector2(right + cw, 0.0), 0.0, Vector2(-1.0, 1.0))
		Dir.Up:
			# GML image_angle = +90 (counter-clockwise); Godot rotations are clockwise, hence -quarter.
			draw_set_transform(Vector2(0.0, -up - ch), -quarter, Vector2(-1.0, 1.0))
		_:
			draw_set_transform(Vector2(0.0, down + ch), -quarter, Vector2.ONE)

	draw_texture(spike, Vector2.ZERO, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
