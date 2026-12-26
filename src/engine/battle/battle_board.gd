class_name BattleBoard
extends Node2D
## Port of objects/battle_board (Create_0, Step_0, Draw_0, Draw_76, CleanUp_0, Other_10).
## Other_10 is the rotation helper that counter-rotates a point by -angle; angle mirrors the
## reference angle field (Step_0 copies it each frame), and the rotated drawing / surface
## branches of Draw_0 and the rotated border collision clamp are ported as well.
##
## The reference owns a 640x480 GameMaker surface, draws the bullets/menus into it with
## surface_set_target(Battle_GetBoardSurface()) and blits the visible rectangle with
## draw_surface_part_ext. The port uses a SubViewport of the same size as that surface; battle
## content draws as children of board_canvas and the board displays the matching region through a
## Sprite2D with region clipping enabled.

## Reference surface_create(640, 480) width.
const SurfaceWidth : int = GameConstants.ViewWidth

## Reference surface_create(640, 480) height.
const SurfaceHeight : int = GameConstants.ViewHeight

## Board movement of the current frame (reference x - xprevious / y - yprevious).
var delta : Vector2 = Vector2.ZERO

var _x : float = BattleBoardDefault.X
var _y : float = BattleBoardDefault.Y
var _up : float = BattleBoardDefault.Up
var _down : float = BattleBoardDefault.Down
var _left : float = BattleBoardDefault.Left
var _right : float = BattleBoardDefault.Right
var _alpha : float = 1.0
var _alpha_bg : float = 1.0
var _alpha_frame : float = 1.0
var _angle : float = 0.0
var _previous_position : Vector2 = Vector2.ZERO
var _surface_sprite : Sprite2D = null

## Reference x; tweened by Battle.set_state (Anim_Create on "x").
var x : float:
	get:
		return _x
	set(value):
		_x = value

## Reference y; tweened by Battle.set_state.
var y : float:
	get:
		return _y
	set(value):
		_y = value

## Reference up: half-height above the centre; tweened by Battle.set_state.
var up : float:
	get:
		return _up
	set(value):
		_up = value

## Reference down: half-height below the centre; tweened by Battle.set_state.
var down : float:
	get:
		return _down
	set(value):
		_down = value

## Reference left: half-width left of the centre; tweened by Battle.set_state.
var left : float:
	get:
		return _left
	set(value):
		_left = value

## Reference right: half-width right of the centre; tweened by Battle.set_state.
var right : float:
	get:
		return _right
	set(value):
		_right = value

## Reference alpha: alpha of the surface blit.
var alpha : float:
	get:
		return _alpha
	set(value):
		_alpha = clampf(value, 0.0, 1.0)

## Reference alpha_bg.
var alpha_bg : float:
	get:
		return _alpha_bg
	set(value):
		_alpha_bg = clampf(value, 0.0, 1.0)

## Reference alpha_frame.
var alpha_frame : float:
	get:
		return _alpha_frame
	set(value):
		_alpha_frame = clampf(value, 0.0, 1.0)

## Reference color: tint of the surface blit.
var color : Color = Color.WHITE

## Reference color_bg (c_black).
var color_bg : Color = Color.BLACK

## Reference color_frame (c_white).
var color_frame : Color = Color.WHITE

## Reference thickness_frame: width of the drawn border.
var thickness_frame : float = 5.0

## Reference thickness_frame_collision: width of the soul blocking border.
var thickness_frame_collision : float = 5.0

## Reference enable_frame.
var enable_frame : bool = true

## Reference angle in degrees (Step_0: _angle = angle); positive turns counter-clockwise on screen.
var angle : float:
	get:
		return _angle
	set(value):
		_angle = value

## Draw_0.gml / Step_0.gml test angle % 360 != 0 to pick the rotated branches.
var is_rotated : bool:
	get:
		return absf(fmod(fmod(_angle, 360.0) + 360.0, 360.0)) > 1e-4

## The reference _surface: the 640x480 bullet canvas.
var surface : SubViewport = null

## Node that battle content draws into (equivalent of drawing on the surface).
var board_canvas : Node2D = null

## Board rectangle: x-left, y-up, left+right, up+down (reference _bg_* / _surface_*).
var board_rect : Rect2:
	get:
		return Rect2(_x - _left, _y - _up, _left + _right, _up + _down)


## Other_10.gml: turns a point around the board centre. GameMaker's positive angle is
## counter-clockwise on screen, which is Godot's negative rotation.
func rotate_point(point : Vector2) -> Vector2:
	if not is_rotated:
		return point
	var centre : Vector2 = Vector2(_x, _y)
	return centre + (point - centre).rotated(deg_to_rad(-_angle))


## Battle_GetBoardSurface(): the 640x480 canvas the bullets and fight menus draw into.
func get_board_surface() -> SubViewport:
	return surface


## True while a board geometry tween is running (Battle_IsBoardTransforming).
var is_transforming : bool:
	get:
		var boot : GameBootstrap = GameBootstrap.instance
		if boot == null:
			return false
		var anim : AnimService = boot.anim
		if anim == null:
			return false
		return anim.exists(self, "x") or anim.exists(self, "y") or anim.exists(self, "up") \
			or anim.exists(self, "down") or anim.exists(self, "left") or anim.exists(self, "right")


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.BOARD, angle=0.
	z_index = 600  # -(DEPTH_BATTLE.BOARD)

	surface = SubViewport.new()
	surface.name = "SurfaceViewport"
	surface.size = Vector2i(SurfaceWidth, SurfaceHeight)
	surface.transparent_bg = true
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	surface.handle_input_locally = false
	surface.disable_3d = true
	add_child(surface)

	board_canvas = Node2D.new()
	board_canvas.name = "BoardCanvas"
	surface.add_child(board_canvas)

	# Draw_0.gml paints bg, then the surface, then the four frame bars in one Draw event, so the
	# frame must always sit above the surface blit (also when rotated and unclipped).
	# Surface is relative z_index 1; the frame below gets 2.
	_surface_sprite = Sprite2D.new()
	_surface_sprite.name = "Surface"
	_surface_sprite.centered = false
	_surface_sprite.texture = surface.get_texture()
	_surface_sprite.region_enabled = true
	_surface_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_surface_sprite.z_index = 1
	add_child(_surface_sprite)

	var frame : BattleBoardFrame = BattleBoardFrame.new()
	frame.name = "Frame"
	frame.board = self
	frame.z_index = 2
	add_child(frame)

	_previous_position = Vector2(_x, _y)


func _process(_delta : float) -> void:
	# Step_0.gml: recompute the background / surface / frame rectangles from the current geometry.
	var position_value : Vector2 = Vector2(_x, _y)
	delta = position_value - _previous_position
	_previous_position = position_value

	var rect : Rect2 = board_rect
	if _surface_sprite != null:
		if is_rotated:
			# Draw_0.gml: draw_surface(_surface,0,0) blits the whole surface untinted and unclipped.
			_surface_sprite.region_enabled = false
			_surface_sprite.position = Vector2.ZERO
			_surface_sprite.modulate = Color.WHITE
		else:
			_surface_sprite.region_enabled = true
			_surface_sprite.position = rect.position
			_surface_sprite.region_rect = rect
			_surface_sprite.modulate = Color(color.r, color.g, color.b, _alpha)

	queue_redraw()


func _draw() -> void:
	# Draw_0.gml: the background quad (spr_pixel stretched to left+right x up+down).
	var rect : Rect2 = board_rect
	if is_rotated:
		# draw_sprite_ext(spr_pixel, 0, _bg_x, _bg_y, _bg_width, _bg_height, _angle, color_bg, alpha_bg)
		# with _bg_x/_bg_y produced by Other_10: the sprite is rotated around its top-left corner.
		var corner : Vector2 = rotate_point(rect.position)
		draw_set_transform(corner, deg_to_rad(-_angle), Vector2.ONE)
		BattleDraw.pixel_rect(self, Rect2(Vector2.ZERO, rect.size), color_bg, _alpha_bg)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	BattleDraw.pixel_rect(self, rect, color_bg, _alpha_bg)


## Keeps a soul of the given half size inside the board frame, reproducing the reference
## while(position_meeting(x ± sprite_width/2, ..., block)) nudging loops against the
## four border blocks. half is the soul's half size (radius): the reference
## polls position_meeting(x ± sprite_width/2, ...), one point half a sprite outside the centre,
## and the blocks abut the inner edge from outside, so the centre stops half a sprite inside
## the board edge (default board: x in [45, 595], y in [263, 377] for a 16x16 soul).
func clamp_to_interior(center : Vector2, half : Vector2) -> Vector2:
	# battle_soul/Step_0.gml only nudges while a border block exists (enable_frame).
	if not enable_frame:
		return center

	var margin : Vector2 = half
	var centre : Vector2 = Vector2(_x, _y)
	var rotated : bool = is_rotated
	var local : Vector2 = centre + (center - centre).rotated(deg_to_rad(_angle)) if rotated else center

	var min_x : float = _x - _left + margin.x
	var max_x : float = _x + _right - margin.x
	var min_y : float = _y - _up + margin.y
	var max_y : float = _y + _down - margin.y

	if min_x > max_x:
		min_x = (_x - _left + _x + _right) * 0.5
		max_x = min_x
	if min_y > max_y:
		min_y = (_y - _up + _y + _down) * 0.5
		max_y = min_y

	var clamped : Vector2 = Vector2(clampf(local.x, min_x, max_x), clampf(local.y, min_y, max_y))
	return centre + (clamped - centre).rotated(deg_to_rad(-_angle)) if rotated else clamped
