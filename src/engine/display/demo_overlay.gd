class_name DemoOverlay
extends Node2D
## Port of objects/demo_recorder/Draw_64.gml + Step_0.gml and objects/demo_player/Draw_64.gml +
## Step_0.gml: while a demo is recorded or replayed, draws the blinking icon at (320, 80) scaled 2x,
## the frame counter at y = 100 and (while playing) the current fps at (5, 5), all in dotumche red.
## The reference spawned these two objects from Demo_StartRecording/Demo_StartPlaying, so the demo
## service owns this overlay's lifetime the same way.

## _icon_show_tick counts frames in the fixed 60 Hz reference.
const FramesPerSecond : float = 60.0

## Draw_64 draws the icon while _icon_show_tick &lt;= 45.
const IconShowFrames : float = 45.0

## Step_0 resets _icon_show_tick once it passes 60, which makes the icon blink.
const IconResetFrames : float = 60.0

var _icon_tick : float = 0.0

## Reference <c>_icon_show_tick</c> (60 Hz frames); zero once playback reached its last frame.
var icon_tick : float:
	get:
		return _icon_tick

## The fps text the HUD draws: the fps recorded with the played frame, not the engine's.
var fps_text : String:
	get:
		var demo : DemoService = _demo()
		return str(demo.current_playback_fps if demo != null else 0)


## Reference depth was DEPTH_UI.FADER - 100, i.e. one layer above the fader.
func _init() -> void:
	z_index = -int(DepthUi.Fader - 100)


static func _demo() -> DemoService:
	if GameBootstrap.instance != null:
		return GameBootstrap.instance.demo
	return null


static func _lang() -> LangService:
	if GameBootstrap.instance != null:
		return GameBootstrap.instance.lang
	return null


func _process(delta : float) -> void:
	var demo : DemoService = _demo()
	# demo_player/Step_0.gml: the icon tick only advances while !_paused && _frame_current < _frame_number.
	# Once the last recorded frame is applied the icon stays at tick 0 (always drawn, no blinking).
	var running : bool = demo != null \
		and ((demo.is_recording and not demo.is_recording_paused) \
			or (demo.is_playing and not demo.is_playing_paused and demo.played_frame_count < demo.playback_frame_count))

	if not running:
		# Both Step_0 bodies zero the tick when nothing is being recorded or replayed. The
		# reference Draw_64 still runs every step, so the icon is drawn at tick 0 while paused
		# (and the final frame counter stays on screen after playback ends).
		_icon_tick = 0.0
		queue_redraw()
		return

	_icon_tick += delta * FramesPerSecond
	if _icon_tick > IconResetFrames:
		_icon_tick = 0.0

	queue_redraw()


func _draw() -> void:
	var demo : DemoService = _demo()
	if demo == null or (not demo.is_recording and not demo.is_playing):
		return

	var red : Color = Color.RED
	var lang : LangService = _lang()
	var font : EngineFont = lang.get_font("dotumche") if lang != null else null
	var file : Font = font.file if font != null and font.file != null else ThemeDB.fallback_font
	var size : int = font.size if font != null else 12

	if _icon_tick <= IconShowFrames:
		var sprite_name : String = "spr_demo_recording" if demo.is_recording else "spr_demo_playing"
		var icon : Texture2D = _frame(sprite_name)
		if icon != null:
			# draw_sprite_ext(sprite, 0, 320, 80, 2, 2, 0, c_white, 1): GameMaker places the
			# sprite's own origin at x/y, so shift the texture rectangle by that origin.
			var origin : Vector2 = SpriteLibrary.origin(sprite_name)
			draw_set_transform(Vector2(320.0, 80.0), 0.0, Vector2(2.0, 2.0))
			draw_texture(icon, -origin, Color.WHITE)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if demo.is_recording:
		# draw_set_halign(fa_center); draw_text(320, 100, string(_frame_number)).
		_text(file, size, Vector2(320.0, 100.0), str(demo.recorded_frame_count), red, HORIZONTAL_ALIGNMENT_CENTER)
		return

	# demo_player/Draw_64.gml: "/" centred, the played frame right aligned 5 px to its left and
	# the total left aligned 5 px to its right, then the fps at the top-left corner.
	_text(file, size, Vector2(320.0, 100.0), "/", red, HORIZONTAL_ALIGNMENT_CENTER)
	_text(file, size, Vector2(315.0, 100.0), str(demo.played_frame_count), red, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(file, size, Vector2(325.0, 100.0), str(demo.playback_frame_count), red, HORIZONTAL_ALIGNMENT_LEFT)
	# demo_player/Draw_64.gml: draw_text(5, 5, string(_fps)) - the fps recorded with each frame.
	_text(file, size, Vector2(5.0, 5.0), fps_text, red, HORIZONTAL_ALIGNMENT_LEFT)


## draw_set_halign + draw_text (top-left y) equivalent; draw_string wants a baseline.
func _text(file : Font, size : int, position : Vector2, text : String, color : Color, alignment : HorizontalAlignment) -> void:
	if text.is_empty():
		return

	var width : float = file.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	var x : float = position.x
	match alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x = position.x - width / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT:
			x = position.x - width
		_:
			x = position.x
	draw_string(file, Vector2(x, position.y + file.get_ascent(size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size,
		color, 3, 0, 0, FontMetrics.draw_oversampling(file))


static func _frame(sprite_name : String) -> Texture2D:
	var frames : SpriteFrames = SpriteLibrary.frames(sprite_name)
	if frames == null or not frames.has_animation("default") or frames.get_frame_count("default") == 0:
		return null

	return frames.get_frame_texture("default", 0)
