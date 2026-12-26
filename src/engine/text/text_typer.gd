class_name TextTyper
extends Node2D
## Port of objects/text_typer (Create_0, Draw_0, Draw_64, Other_10 - New Char -, Other_11 - New Line -,
## Other_12, Other_13 - Clear -, Other_15 - Group &amp; Macro -, Other_25 - Update Immediately -,
## Step_0..Step_2) plus objects/text_single: a typewriter that reveals a string one
## character at a time and understands the engine inline markup ({speed 3}, {color yellow},
## {pause}, &amp; for a line break, ...).
##
## The GameMaker version spawned one text_single instance per character; this port keeps the
## glyphs in a list and draws them itself, which keeps the same behaviour with one draw owner.
## GameMaker frame counts are seconds here (frames / 60).

signal choice_confirmed(choice : int)
signal custom_command(typer : TextTyper, command : String, tokens : Array)
signal completed

const FontGroupDialog : int = 0
const FontGroupMenu : int = 1
const FontGroupBattle : int = 2

## Locale key roots for the three font groups (reference event_user(5)).
const GroupKey : Array[String] = ["dialog", "menu", "battle"]

const SoulTexturePath : String = "res://assets/sprites/spr_battle_soul_red/f0.png"

## Room a face occupies beside the text (reference literals 58 * _scale_x in Other_12.gml).
const FaceShift : float = 58.0

## Line height GameMaker's <c>string_height(" ")</c> reported for the reference locale fonts
## (size 10 bold=1, scale 1): the TTF line box is 12 px and GameMaker adds 4 px of padding,
## i.e. 16. Every reference layout token ({space_y -7}, {space_y 2}, the 32/36 px menu rows
## matched to their soul cursors) is tuned against that 16 px step. The port keeps this
## reference step regardless of the locale ini's size so the composition (32/36 px pitch,
## cursors aligned to rows) stays exactly the reference one; only the glyphs grow.
const ReferenceLineHeight : float = 16.0

var _tokens : Array = []
var _macros : Dictionary = {}
var _glyphs : Array[TextGlyph] = []
var _glyph_colors : Dictionary = {}  # int -> Color

var _fonts : Dictionary = {}  # String "group,index" -> EngineFont
var _font_scale_x : Array[float] = []
var _font_scale_y : Array[float] = []
var _font_space_x : Array[float] = []
var _font_space_y : Array[float] = [0.0, 0.0, 0.0]
var _group_ready : Array[bool] = [false, false, false]

var _text : String = ""
var _char_proc : int = 1
var _speed_frames : float = 0.0
var _char_per_frame : int = 1
var _char_remain : float = 0.0
var _sleep : float = 0.0
var _paused : bool = false
var _skipping : bool = false
var _instant : bool = false

# Reassigning the text restarts the typewriter: markup (including {instant}) is re-evaluated from
# the beginning, so the reveal state falls back to whatever the caller set through instant.
var _instant_requested : bool = false
var _skippable : bool = true
var _voice_played : bool = false
var _voice : int = 0
var _voice_single : int = -1
var _skip_space : bool = true
var _font_group : int = 0
var _char_x : float = 0.0
var _char_y : float = 0.0
var _char_sprite : Texture2D = null
var _char_sprite_name : String = ""
var _char_sprite_image : int = 0
var _char_linked : int = -1
var _choice : int = -1
var _choice_x : Array[float] = [0.0, 0.0]
var _choice_y : Array[float] = [0.0, 0.0]
var _choice_macro : Variant = null
var _face : Face = null
var _face_linked : int = -1
var _linked_faces : Array[Face] = []
var _last_position : Vector2 = Vector2.ZERO
var _soul : Texture2D = null
var _completed_raised : bool = false
var _text_width : float = 0.0
var _text_height : float = 0.0

## The string being typed. Assigning it restarts typing from the first character.
var text_value : String:
	get:
		return _text
	set(value):
		_text = value if value != null else ""
		restart()

## Frames between characters (reference _speed); 0 reveals one character per frame.
var speed_frames : float:
	get:
		return _speed_frames
	set(value):
		_speed_frames = maxf(0.0, value)

## Characters revealed per frame (reference _char_per_frame).
var char_per_frame : int:
	get:
		return _char_per_frame
	set(value):
		_char_per_frame = maxi(1, value)

var skippable : bool:
	get:
		return _skippable
	set(value):
		_skippable = value

var skip_space : bool:
	get:
		return _skip_space
	set(value):
		_skip_space = value

var instant : bool:
	get:
		return _instant
	set(value):
		_instant = value
		_instant_requested = value

var paused : bool:
	get:
		return _paused

var skipping : bool:
	get:
		return _skipping

var is_done : bool:
	get:
		return _char_proc > _text.length()

## Voice group: -1 none, 0 default, 1 typer (reference _group_voice).
var voice : int:
	get:
		return _voice
	set(value):
		if value == -1 or value == 0 or value == 1:
			_voice = value

var voice_single : int:
	get:
		return _voice_single
	set(value):
		_voice_single = value

## Font group: 0 dialog, 1 menu, 2 battle (reference FONT constants).
var font_group : int:
	get:
		return _font_group
	set(value):
		_font_group = clampi(value, 0, 2)

## When set, characters are drawn as this sprite instead of as text.
var char_sprite : Texture2D:
	get:
		return _char_sprite
	set(value):
		_char_sprite = value

var char_sprite_image : int:
	get:
		return _char_sprite_image
	set(value):
		_char_sprite_image = value

## Four-corner text colours (TL, TR, BL, BR - reference _color_text).
var text_color : Array[Color] = []
var shadow_color : Array[Color] = []
var outline_color : Array[Color] = []

var shadow : bool = false
var outline : bool = false
var shadow_x : float = 0.5
var shadow_y : float = 0.5
var scale_x : float = 1.0
var scale_y : float = 1.0
var angle : float = 0.0
var alpha : float = 1.0
var alpha_text : float = 1.0
var alpha_shadow : float = 1.0
var alpha_outline : float = 1.0
var space_x : float = 0.0
var space_y : float = 0.0

## -1 none, 0 shake (reference text_single effect). text_typer/Create_0.gml:62 sets _effect=-1.
var effect : int = -1

## Draw in GUI space (reference _gui); only meaningful inside a CanvasLayer.
var gui : bool = false

## GameMaker depth, mapped onto Godot z_index with the sign inverted.
var depth : int:
	get:
		return -z_index
	set(value):
		z_index = -value

## Sprite name per face index (reference _group_face, which the reference game filled with face
## object types). An empty entry - or an index outside the array - draws nothing, which is the
## port equivalent of the reference's spr_default fallback: a missing sprite.
var face_sprites : Array[String] = []

## Offset from the typer to the face, multiplied by scale_x/scale_y. Other_12.gml created the face
## at x - 35 * _scale_x, y + 25 * _scale_y, hence the default (-35, 25).
var face_offset : Vector2 = Vector2(-35.0, 25.0)

## The live face created by {face ...} markup, or null when none exists (reference _face).
var face_node : Face:
	get:
		if _face != null and is_instance_valid(_face):
			return _face
		return null

## Measured text width in pixels (reference width).
var text_width : float:
	get:
		return _text_width

## Measured text height in pixels (reference height).
var text_height : float:
	get:
		return _text_height

var override_alpha_enabled : bool = false
var override_alpha : float = 1.0
var override_color_text_enabled : bool = false
var override_color_text : Array[Color] = []

## Revealed glyph count (reference ds_list_size(_list_inst)).
var glyph_count : int:
	get:
		return _glyphs.size()

## Reference _char_linked: char_id that mirrors this typer's talking state, or -1.
var char_linked : int:
	get:
		return _char_linked

## Active choice cursor (reference _choice): -1 none.
var choice : int:
	get:
		return _choice

## Active choice macro name (reference _choice_macro); null after a bare {choice}.
var choice_macro : Variant:
	get:
		return _choice_macro

## Centre of the choice heart in local coordinates (the reference draws spr_battle_soul_red at
## x + _choice_x[_choice], y + _choice_y[_choice]; that sprite's origin is (8, 8), middle centre).
## Returns Vector2, or null when no choice is active.
var choice_cursor_center : Variant:
	get:
		if _choice >= 0 and _choice <= 1:
			return Vector2(_choice_x[_choice], _choice_y[_choice])
		return null

## Rectangle the choice heart is drawn in, in the typer's local coordinates: the unscaled
## 16x16 spr_battle_soul_red centred on choice_cursor_center. Returns Rect2 or null.
var choice_soul_rect : Variant:
	get:
		if _choice < 0 or _choice > 1 or _soul == null:
			return null
		var soul_size : Vector2 = Vector2(_soul.get_width(), _soul.get_height())
		return Rect2(Vector2(_choice_x[_choice], _choice_y[_choice]) - soul_size * 0.5, soul_size)


func _init() -> void:
	text_color = [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
	shadow_color = [
		Color(49.0 / 255.0, 49.0 / 255.0, 79.0 / 255.0),
		Color(49.0 / 255.0, 49.0 / 255.0, 79.0 / 255.0),
		Color(15.0 / 255.0, 15.0 / 255.0, 115.0 / 255.0),
		Color(15.0 / 255.0, 15.0 / 255.0, 115.0 / 255.0),
	]
	outline_color = [
		Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
		Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
		Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
		Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
	]
	override_color_text = [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]

	for i : int in range(6):
		_font_scale_x.append(1.0)
		_font_scale_y.append(1.0)
		_font_space_x.append(0.0)

	_macros["true"] = true
	_macros["false"] = false
	_macros["DIR.UP"] = 90.0
	_macros["DIR.DOWN"] = 270.0
	_macros["DIR.LEFT"] = 180.0
	_macros["DIR.RIGHT"] = 0.0
	_macros["FONT.DIALOG"] = float(FontGroupDialog)
	_macros["FONT.MENU"] = float(FontGroupMenu)
	_macros["FONT.BATTLE"] = float(FontGroupBattle)
	_macros["VOICE.NULL"] = -1.0
	_macros["VOICE.DEFAULT"] = 0.0
	_macros["VOICE.TYPER"] = 1.0


# ------------------------------------------------------------- glyph accessors

## Glyph at index (null when out of range); exposed for assertions.
func get_glyph(index : int) -> TextGlyph:
	return _glyphs[index] if index >= 0 and index < _glyphs.size() else null


## Per-glyph text colour override by revealed-glyph index, the equivalent of Other_11.gml writing
## color_text on one entry of text_typer._list_inst. Passing null clears the entry.
func set_glyph_color(index : int, color : Variant) -> void:
	if color != null:
		_glyph_colors[index] = color as Color
	else:
		_glyph_colors.erase(index)

	queue_redraw()


## Colour override of one revealed glyph, or null when it draws with the typer colour.
func get_glyph_color(index : int) -> Variant:
	return _glyph_colors.get(index)


## Layout position of the glyph at index in the typer's local coordinates.
func get_glyph_position(index : int) -> Vector2:
	return _glyphs[index].position if index >= 0 and index < _glyphs.size() else Vector2.ZERO


## Bottom edge of the line box of the glyph at index, in the typer's local coordinates (layout top
## plus the line height times the vertical glyph scale). Returns 0 when out of range. Used by the
## layout checks that keep panels inside their frames.
func get_glyph_bottom(index : int) -> float:
	if index < 0 or index >= _glyphs.size():
		return 0.0

	var glyph : TextGlyph = _glyphs[index]
	var height : float = glyph.font.get_height(glyph.font_size) if glyph.font != null else 0.0
	return glyph.position.y + height * absf(glyph.scale_y)


## Clears every per-glyph colour override.
func clear_glyph_colors() -> void:
	_glyph_colors.clear()
	queue_redraw()


# ------------------------------------------------------------- lifecycle

func _ready() -> void:
	_last_position = position
	_soul = load(SoulTexturePath) as Texture2D


func _process(delta : float) -> void:
	_voice_played = false

	_update_position()
	_handle_input()

	if not _paused:
		_advance(delta)

	_update_face()
	_update_linked_chars()
	_apply_overrides()
	queue_redraw()

	if is_done and not _completed_raised:
		_completed_raised = true
		completed.emit()


func _exit_tree() -> void:
	# CleanUp_0.gml: destroying the typer destroys its face.
	_destroy_face()


## Restarts typing from the first character, keeping the current style state.
func restart() -> void:
	_char_proc = 1
	_char_x = 0.0
	_char_y = 0.0
	_char_remain = 0.0
	_sleep = 0.0
	_instant = _instant_requested
	_paused = false
	_skipping = false
	_voice_played = false
	_choice = -1
	_completed_raised = false
	_text_width = 0.0
	_text_height = 0.0
	_glyphs.clear()
	queue_redraw()


## Clears revealed characters (reference event_user(3), Other_13.gml). The reference only
## resets _char_x/_char_y and destroys the glyph instances; text_width/text_height stay at their
## monotonic maximum (they are only reset when the typer restarts).
func clear() -> void:
	_char_x = 0.0
	_char_y = 0.0
	_glyphs.clear()
	queue_redraw()


## Alias of clear() named after the reference script event_user(3) / Other_13.
func clear_glyphs() -> void:
	clear()


## Reveals everything instantly.
func finish() -> void:
	var restore : bool = _instant
	_instant = true
	_paused = false
	_sleep = 0.0
	_char_remain = 0.0
	var guard : int = 0
	while guard < 100000 and not is_done:
		_advance(0.0)
		guard += 1

	_instant = restore
	queue_redraw()


## Runs one 1/60 s step (reference event_user(15) -> Other_25.gml: event_perform(ev_step, ev_step_end)),
## i.e. the complete Step_2: voice reset, move, input, Advance, face/link update, overrides and completion.
func update_immediately() -> void:
	_process(1.0 / 60.0)


## Alias of update_immediately() named after Other_25.gml.
func update_immediate() -> void:
	update_immediately()


## Creates a typer under the given parent.
static func create(parent : Node, text : String, position_value : Vector2, font_group_value : int = FontGroupDialog) -> TextTyper:
	var typer : TextTyper = TextTyper.new()
	typer.name = "TextTyper"
	typer.position = position_value
	typer.font_group = font_group_value
	typer.text_value = text
	parent.add_child(typer)
	return typer


# ------------------------------------------------------------- typing

func _handle_input() -> void:
	var input_service : InputService = null
	if GameBootstrap.instance != null:
		input_service = GameBootstrap.instance.input
	if input_service == null:
		return

	if _paused and input_service.is_pressed(UtInput.Confirm):
		_paused = false

	if _skippable and not _paused and input_service.is_pressed(UtInput.Cancel):
		_skipping = true
		_sleep = 0.0
		_char_remain = 0.0

	if _choice == -1:
		return

	if (_choice == 0 and input_service.is_pressed(UtInput.Right)) or (_choice == 1 and input_service.is_pressed(UtInput.Left)):
		_choice = 1 - _choice
		_play_sound_name("snd_menu_switch")

	if not input_service.is_pressed(UtInput.Confirm):
		return

	if _choice_macro is String:
		_macros[_choice_macro] = float(_choice)

	var confirmed : int = _choice
	# Step_2.gml:23: the confirmed index goes into TempGeneral's FLAG_TEMP_TEXT_TYPER_CHOICE
	# before _choice is reset, so Player_GetTextTyperChoice and char_box can read it.
	if GameBootstrap.instance != null and GameBootstrap.instance.player != null:
		GameBootstrap.instance.player.set_text_typer_choice(confirmed)
	OverworldBridge.temp_set(Flags.TempTextTyperChoice, float(confirmed))
	_choice = -1
	_play_sound_name("snd_menu_confirm")
	choice_confirmed.emit(confirmed)


var _gate_open : bool:
	get:
		return not _paused and (_sleep <= 0.0 or _skipping or _instant)


func _advance(delta : float) -> void:
	if _char_proc > _text.length():
		return

	if _paused:
		return

	# Step_2.gml:29-50: while not paused, the sleep timer ticks down first, then the per-character
	# interval; the frame that decrements a timer never emits, so {speed N} is N+1 frames per glyph
	# and {sleep N} waits N+1 frames. Skipping / instant only widen the emit loop below (and skippable
	# Cancel clears both timers), they never freeze a timer that is already counting down.
	if _sleep > 0.0:
		_sleep -= delta
		if _sleep <= 0.0001:
			_sleep = 0.0
		return

	if _char_remain > 0.0:
		_char_remain -= delta
		if _char_remain <= 0.0001:
			_char_remain = 0.0
		return

	for _guard : int in range(100000):
		for _n : int in range(_char_per_frame):
			if not _consume_markup():
				break

			var ch : String = _char_at(_char_proc)
			if ch == "\\":
				_char_proc += 1
				ch = _char_at(_char_proc)

			_new_char(ch)
			_char_remain = _speed_frames / GameConstants.FramesPerSecond
			_char_proc += 1

		if not (_skipping or _instant) or not _gate_open or _char_proc > _text.length():
			break


## Consumes markup; true when a character can be emitted.
func _consume_markup() -> bool:
	while _gate_open and _char_proc <= _text.length():
		var c : String = _char_at(_char_proc)
		if c == "{":
			_parse_command()
			continue

		if c == "&":
			_new_line()
			_char_proc += 1
			continue

		if _skip_space and (c == " " or c == "\u3000"):
			_new_char(" ")
			_char_proc += 1
			continue

		break

	return _gate_open and _char_proc <= _text.length()


## C# CharAt returns '\0' out of range; GDScript returns "" (a zero-length char).
func _char_at(index : int) -> String:
	return _text.substr(index - 1, 1) if index >= 1 and index <= _text.length() else ""


func _parse_command() -> void:
	_char_proc += 1
	_tokens.clear()
	var current : String = ""
	var string_mode : bool = false
	var string_input : bool = false
	var closed : bool = false

	while _char_proc <= _text.length():
		var c : String = _char_at(_char_proc)

		if (c == " " or c == "}") and not string_input:
			_tokens.append(_convert_token(current, _tokens.is_empty(), string_mode))
			current = ""
			string_mode = false
			string_input = false
		elif c == "`":  # C# (char)96 is the backtick, U+0060.
			string_mode = true
			string_input = not string_input
		elif not string_mode or string_input:
			if c == "\\":
				_char_proc += 1
				c = _char_at(_char_proc)

			current += c

		if c == "}" and not string_input:
			closed = true
			_char_proc += 1
			break

		_char_proc += 1

	if not closed:
		push_warning("Text typer command is not terminated near: " + _text)
		return

	if not _tokens.is_empty():
		_execute_command()


func _convert_token(raw : String, first : bool, quoted : bool) -> Variant:
	# Other_10 Step_2.gml: the first token is the command name; backtick-quoted
	# tokens (str_mode) skip macro lookup / real() conversion and stay strings.
	if first or quoted:
		return raw

	if _macros.has(raw):
		return _macros[raw]

	# double.TryParse(raw, NumberStyles.Float, InvariantCulture).
	var parsed : Dictionary = SaveZone.try_parse_float(raw)
	if parsed["ok"]:
		return float(parsed["value"])

	# Step_2.gml: non-first, unquoted, non-macro tokens go through real(cmd); an unknown
	# identifier (e.g. {color red} without backticks) becomes the number 0, not a string.
	return 0.0


func _new_char(ch : String) -> void:
	var font_index : int = 0 if not ch.is_empty() and ch.unicode_at(0) < 128 else 1
	_ensure_group(_font_group)

	var main : EngineFont = _fonts.get(_group_key(_font_group, 0)) as EngineFont
	var glyph_font : EngineFont = _fonts.get(_group_key(_font_group, font_index)) as EngineFont

	var offset : float = 0.0
	if main != null and glyph_font != null:
		var h1 : float = main.file.get_height(main.size)
		var h2 : float = glyph_font.file.get_height(glyph_font.size)
		offset = (h1 - h2) / 2.0 * scale_y

	if ch != " " and ch != "\u3000":
		var glyph : TextGlyph = TextGlyph.new()
		glyph.text = ch
		glyph.position = Vector2(_char_x, _char_y + offset)
		glyph.angle = angle
		glyph.shadow = shadow
		glyph.outline = outline
		glyph.shadow_x = shadow_x
		glyph.shadow_y = shadow_y
		glyph.alpha = alpha
		glyph.alpha_text = alpha_text
		glyph.alpha_shadow = alpha_shadow
		glyph.alpha_outline = alpha_outline
		glyph.effect = effect
		glyph.color_text = text_color.duplicate()
		glyph.color_shadow = shadow_color.duplicate()
		glyph.color_outline = outline_color.duplicate()

		if _char_sprite != null:
			# Other_10.gml: sprite glyphs still take the group font scale (INST.scale_x =
			# _scale_x * _group_font_scale_x), and New Char adds sprite_get_xoffset/yoffset *
			# _scale_x/y to the instance position so draw_sprite_ext anchors at the origin.
			glyph.sprite = _char_sprite
			glyph.sprite_image = _char_sprite_image
			glyph.sprite_origin = SpriteLibrary.origin(_char_sprite_name) if not _char_sprite_name.is_empty() else Vector2.ZERO
			glyph.scale_x = scale_x * _font_scale_x[_font_group * 2 + font_index]
			glyph.scale_y = scale_y * _font_scale_y[_font_group * 2 + font_index]
			glyph.position += Vector2(glyph.sprite_origin.x * scale_x, glyph.sprite_origin.y * scale_y)
		elif glyph_font != null:
			glyph.font = glyph_font.file
			glyph.font_size = glyph_font.size
			glyph.scale_x = scale_x * _font_scale_x[_font_group * 2 + font_index]
			glyph.scale_y = scale_y * _font_scale_y[_font_group * 2 + font_index]

		_glyphs.append(glyph)
		_play_voice()

	# GameMaker's string_width()/string_height() are whole pixels; the reference adds those integer
	# advances before scaling. FontMetrics reproduces the TTF's raw advance plus FreeType's
	# synthetic bold embolden (the reference loads every locale font with bold=1), which Godot's
	# already-rounded GetStringSize() cannot express.
	var width : float = 0.0
	if _char_sprite != null:
		width = float(_char_sprite.get_width())
	elif glyph_font != null:
		width = float(FontMetrics.advance(glyph_font, ch))

	# Other_10.gml: the advance uses sprite_get_width when a sprite glyph is active, and is
	# always scaled by the group font scale (the raw sprite width, not its origin offset).
	if glyph_font != null or _char_sprite != null:
		width = (width + _font_space_x[_font_group * 2 + font_index] + space_x) \
			* _font_scale_x[_font_group * 2 + font_index] * scale_x

	_char_x += width
	if _text_width < _char_x:
		_text_width = _char_x


func _new_line() -> void:
	_char_x = 0.0

	_ensure_group(_font_group)
	if _fonts.has(_group_key(_font_group, 0)):
		_char_y += (ReferenceLineHeight + _font_space_y[_font_group] + space_y) \
			* _font_scale_y[_font_group * 2] * scale_y

	if _text_height < _char_y:
		_text_height = _char_y


static func _average(colors : Array[Color]) -> Color:
	var top : Color = colors[0].lerp(colors[1], 0.5)
	var bottom : Color = colors[2].lerp(colors[3], 0.5)
	return top.lerp(bottom, 0.5)


# ------------------------------------------------------------- fonts

static func _group_key(group : int, index : int) -> String:
	return "%d,%d" % [group, index]


static func _resources() -> LangService:
	if GameBootstrap.instance != null:
		return GameBootstrap.instance.lang
	return null


func _ensure_group(group : int) -> void:
	if _group_ready[group]:
		return

	_group_ready[group] = true

	var res : LangService = _resources()
	if res == null:
		push_warning("[TextTyper] LangService is not available (ITextResources); text will not render.")
		return

	for i : int in range(2):
		var prefix : String = "font." + GroupKey[group] + "." + str(i)
		var key : String = res.get_string(prefix)
		if key.is_empty():
			continue

		var loaded_font : EngineFont = res.get_font(key)
		if loaded_font != null:
			_fonts[_group_key(group, i)] = loaded_font
		_font_scale_x[group * 2 + i] = _parse_float(res.get_string(prefix + ".scale.x", "1"), 1.0)
		_font_scale_y[group * 2 + i] = _parse_float(res.get_string(prefix + ".scale.y", "1"), 1.0)
		_font_space_x[group * 2 + i] = _parse_float(res.get_string(prefix + ".space.x", "0"), 0.0)

	_font_space_y[group] = _parse_float(res.get_string("font." + GroupKey[group] + ".space.y", "0"), 0.0)


static func _parse_float(value : String, fallback : float) -> float:
	var parsed : Dictionary = SaveZone.try_parse_float(value)
	return float(parsed["value"]) if parsed["ok"] else fallback


# ------------------------------------------------------------- commands

func _execute_command() -> void:
	var command : String = _tokens[0] as String if _tokens[0] is String else ""
	match command:
		"speed":
			var speed_value : Variant = _num(1)
			if speed_value != null and float(speed_value) >= 0.0:
				_speed_frames = float(speed_value)

		"color":
			if _tokens.size() > 1 and _tokens[1] is String:
				_apply_color_preset(_tokens[1])

		"color_text":
			_apply_color_command(text_color)
		"color_shadow":
			_apply_color_command(shadow_color)
		"color_outline":
			_apply_color_command(outline_color)

		"shadow":
			var shadow_value : Variant = _bool(1)
			if shadow_value != null:
				shadow = shadow_value

		"outline":
			var outline_value : Variant = _bool(1)
			if outline_value != null:
				outline = outline_value

		"shadow_pos":
			var shadow_pos : Variant = _num(1)
			if shadow_pos != null:
				shadow_x = float(shadow_pos)
				shadow_y = float(shadow_pos)

		"shadow_x":
			var shadow_x_value : Variant = _num(1)
			if shadow_x_value != null:
				shadow_x = float(shadow_x_value)

		"shadow_y":
			var shadow_y_value : Variant = _num(1)
			if shadow_y_value != null:
				shadow_y = float(shadow_y_value)

		"alpha":
			var alpha_value : Variant = _num(1)
			if alpha_value != null:
				alpha = float(alpha_value)

		"alpha_text":
			var alpha_text_value : Variant = _num(1)
			if alpha_text_value != null:
				alpha_text = float(alpha_text_value)

		"alpha_shadow":
			var alpha_shadow_value : Variant = _num(1)
			if alpha_shadow_value != null:
				alpha_shadow = float(alpha_shadow_value)

		"alpha_outline":
			var alpha_outline_value : Variant = _num(1)
			if alpha_outline_value != null:
				alpha_outline = float(alpha_outline_value)

		"sleep":
			var sleep_value : Variant = _num(1)
			if sleep_value != null and float(sleep_value) >= 0.0 and not _skipping and not _instant:
				_sleep = float(sleep_value) / GameConstants.FramesPerSecond

		"pause":
			_paused = true
			_skipping = false
			_sleep = 0.0
			_char_remain = 0.0

		"instant":
			var instant_value : Variant = _bool(1)
			if instant_value != null:
				_instant = instant_value

		"skippable":
			var skippable_value : Variant = _bool(1)
			if skippable_value != null:
				_skippable = skippable_value

		"voice":
			var voice_value : Variant = _num(1)
			if voice_value != null and float(voice_value) >= -1.0 and float(voice_value) <= 1.0:
				_voice = int(voice_value)

		"voice_single":
			# Other_12.gml:215-220 indexes the voice group at the given position; each group
			# holds exactly one sound (Other_15.gml:48-49), so only -1 or 0 are valid indices.
			var voice_single_value : Variant = _num(1)
			if voice_single_value != null and (float(voice_single_value) == -1.0 \
					or (float(voice_single_value) >= 0.0 and float(voice_single_value) < 1.0)):
				_voice_single = int(voice_single_value)

		"font":
			var font_value : Variant = _num(1)
			if font_value != null and float(font_value) >= 0.0 and float(font_value) <= 2.0:
				_font_group = int(font_value)

		"clear":
			clear()

		"end":
			# Other_12.gml:235-237: instance_destroy() takes the typer out of the room at once.
			visible = false
			queue_free()

		"scale":
			var scale_value : Variant = _num(1)
			if scale_value != null:
				scale_x = float(scale_value)
				scale_y = float(scale_value)

		"scale_x":
			var scale_x_value : Variant = _num(1)
			if scale_x_value != null:
				scale_x = float(scale_x_value)

		"scale_y":
			var scale_y_value : Variant = _num(1)
			if scale_y_value != null:
				scale_y = float(scale_y_value)

		"space_x":
			var space_x_value : Variant = _num(1)
			if space_x_value != null:
				space_x = float(space_x_value)

		"space_y":
			var space_y_value : Variant = _num(1)
			if space_y_value != null:
				space_y = float(space_y_value)

		"define":
			if _tokens.size() > 2 and _tokens[1] is String and (_tokens[2] is float or _tokens[2] is String):
				_macros[_tokens[1]] = _tokens[2]

		"undefine":
			if _tokens.size() > 1 and _tokens[1] is String:
				_macros.erase(_tokens[1])

		"insert":
			if _tokens.size() > 1 and (_tokens[1] is float or _tokens[1] is String):
				_insert_at_cursor(_token_text(_tokens[1]))

		"choice":
			_handle_choice_command()

		"if":
			_handle_if_command()

		"effect":
			var effect_value : Variant = _num(1)
			if effect_value != null and float(effect_value) >= -1.0:
				effect = int(effect_value)

		"depth":
			var depth_value : Variant = _num(1)
			if depth_value != null:
				depth = int(depth_value)

		"gui":
			var gui_value : Variant = _bool(1)
			if gui_value != null:
				gui = gui_value

		"skip_space":
			var skip_space_value : Variant = _bool(1)
			if skip_space_value != null:
				_skip_space = skip_space_value

		"face":
			_handle_face_command()

		"face_emotion":
			_handle_face_emotion_command()

		"face_link":
			var face_link_value : Variant = _num(1)
			if face_link_value != null:
				_face_linked = int(face_link_value)

		"face_unlink":
			_face_linked = -1

		# Other_12.gml:429-556 implements sprite / script / char_* natively in the reference.
		# char_link / char_unlink / char_dir / char_move / char_player_moveable / sprite are
		# implemented here; "script" (a GML script_execute by asset name) has no GML script
		# registry in this port, so it stays a custom_command extension hook.
		"char_link":
			var char_link_value : Variant = _num(1)
			if char_link_value != null:
				_char_linked = int(char_link_value)

		"char_unlink":
			_char_linked = -1

		"char_dir":
			var dir_char_id : Variant = _num(1)
			var dir_value : Variant = _num(2)
			if dir_char_id != null and dir_value != null:
				for c : Char in _all_chars():
					if c.char_id == int(dir_char_id):
						# dir = cdir verbatim (reference with(char) if(char_id==cid) dir=cdir).
						c.dir = int(dir_value)

		"char_move":
			var move_char_id : Variant = _num(1)
			var move_dir : Variant = _num(2)
			var move_value : Variant = _num(3)
			if move_char_id != null and move_dir != null and move_value != null:
				for c : Char in _all_chars():
					if c.char_id == int(move_char_id):
						# move[cdir] = cmove; valid DIR values only (0/90/180/270).
						c.set_move(int(move_dir), int(move_value))

		"char_player_moveable":
			var moveable : Variant = _num(1)
			if moveable != null:
				var player_char : Char = Char.find_player()
				if player_char is CharPlayer:
					# char_player.moveable = cmd[1]; GML reals are truthy when non-zero.
					(player_char as CharPlayer).moveable = float(moveable) != 0.0

		"sprite":
			_execute_sprite_command()

		"script":
			custom_command.emit(self, command, _tokens)

		"sound":
			if _tokens.size() > 1 and _tokens[1] is String:
				_play_sound_name(_tokens[1])


static func _token_text(token : Variant) -> String:
	# Other_12.gml uses string(cmd): whole reals print without a decimal point, fractional
	# reals keep their decimals (1.5 -> "1.5", 2 -> "2").
	if typeof(token) == TYPE_FLOAT:
		var d : float = float(token)
		if d == floor(d) and absf(d) < 1e15:
			return str(int(d))
		return "%.15g" % d
	if token is String:
		return token
	if token is bool:
		return "1" if token else "0"
	return ""


func _insert_at_cursor(insert : String) -> void:
	# Other_12.gml inserts at string_insert(..., _char_proc+1) while _char_proc is the
	# 1-based index of the closing '}'. ParseCommand has already advanced _char_proc past
	# the brace, so the matching string index is _char_proc - 1.
	var at : int = clampi(_char_proc - 1, 0, _text.length())
	_text = _text.substr(0, at) + insert + _text.substr(at)


func _apply_color_command(target : Array[Color]) -> void:
	var argc : int = _tokens.size() - 1
	if argc != 1 and argc != 4:
		return

	for i : int in range(argc):
		var token : Variant = _tokens[i + 1]
		var color : Color
		if token is String:
			color = _color_from_string(token)
		elif token is float:
			color = _color_from_gamemaker_number(token)
		else:
			color = Color.WHITE

		if argc == 1:
			for k : int in range(4):
				target[k] = color
		else:
			target[i] = color


## Numeric {color_text}/{color_shadow}/{color_outline} arguments are GameMaker colour integers
## (objects/text_typer/Other_12.gml:61-63): ABGR with red in the low byte. The stock colour
## constants such as c_white ($FFFFFF) leave the alpha byte at zero, which GameMaker draws opaque,
## so a zero alpha byte maps to 1.0 here.
static func _color_from_gamemaker_number(number : float) -> Color:
	if is_nan(number) or is_inf(number):
		return Color.WHITE

	# C# unchecked((uint)(long)number).
	var v : int = int(number) & 0xFF
	var v32 : int = v
	var r : float = float(v32 & 0xFF) / 255.0
	var g : float = float((v32 >> 8) & 0xFF) / 255.0
	var b : float = float((v32 >> 16) & 0xFF) / 255.0
	var a : int = (v32 >> 24) & 0xFF
	return Color(r, g, b, 1.0 if a == 0 else float(a) / 255.0)


func _apply_color_preset(preset_name : String) -> void:
	match preset_name:
		"white":
			for i : int in range(4):
				text_color[i] = Color.WHITE

			shadow_color[0] = Color(49.0 / 255.0, 49.0 / 255.0, 79.0 / 255.0)
			shadow_color[1] = Color(49.0 / 255.0, 49.0 / 255.0, 79.0 / 255.0)
			shadow_color[2] = Color(15.0 / 255.0, 15.0 / 255.0, 115.0 / 255.0)
			shadow_color[3] = Color(15.0 / 255.0, 15.0 / 255.0, 115.0 / 255.0)

		"yellow":
			text_color[0] = Color(1.0, 1.0, 195.0 / 255.0)
			text_color[1] = Color(1.0, 1.0, 195.0 / 255.0)
			text_color[2] = Color(1.0, 1.0, 60.0 / 255.0)
			text_color[3] = Color(1.0, 1.0, 60.0 / 255.0)
			for i : int in range(4):
				shadow_color[i] = Color(76.0 / 255.0, 76.0 / 255.0, 0.0)

		"red":
			text_color[0] = Color(1.0, 195.0 / 255.0, 195.0 / 255.0)
			text_color[1] = Color(1.0, 195.0 / 255.0, 195.0 / 255.0)
			text_color[2] = Color(1.0, 60.0 / 255.0, 60.0 / 255.0)
			text_color[3] = Color(1.0, 60.0 / 255.0, 60.0 / 255.0)
			for i : int in range(4):
				shadow_color[i] = Color(76.0 / 255.0, 0.0, 0.0)


static func _color_from_string(value : String) -> Color:
	match value:
		"black":
			return Color.BLACK
		"red":
			return Color.RED
		"yellow":
			return Color.YELLOW
		"gray":
			return Color(128.0 / 255.0, 128.0 / 255.0, 128.0 / 255.0)
		"gray_dark":
			return Color(64.0 / 255.0, 64.0 / 255.0, 64.0 / 255.0)
		"gray_light":
			return Color(192.0 / 255.0, 192.0 / 255.0, 192.0 / 255.0)
		_:
			return Color.WHITE


func _handle_choice_command() -> void:
	# Other_12.gml: choice with a real positions the heart; a string OR an undefined (bare
	# {choice}) sets _choice_macro and shows the heart at index 0. A bare {choice} therefore
	# clears a previously set macro name.
	var argument : Variant = _tokens[1] if _tokens.size() > 1 else null
	if argument is float:
		var index_value : float = argument
		if index_value >= 0.0 and index_value <= 1.0:
			var i : int = int(index_value)
			_ensure_group(_font_group)
			var main : EngineFont = _fonts.get(_group_key(_font_group, 0)) as EngineFont
			if main != null:
				var space : float = float(FontMetrics.advance(main, " "))
				_choice_x[i] = _char_x - space * _font_scale_x[_font_group * 2] * scale_x
				# Other_12.gml: _choice_y = _char_y + string_height(" ") / 2 * font_scale_y * scale_y.
				# GameMaker's string_height(" ") is 16 for the reference size-10 fonts; larger
				# locale fonts (the shipped size 14) grow the rendered line box, and the heart has
				# to stay centred on that box (half the font's own height) rather than ride up.
				var choice_line_height : float = maxf(ReferenceLineHeight, main.file.get_height(main.size))
				_choice_y[i] = _char_y + choice_line_height / 2.0 * _font_scale_y[_font_group * 2] * scale_y
	elif argument is String or argument == null:
		_choice_macro = argument
		_choice = 0


func _handle_if_command() -> void:
	if _tokens.size() < 5:
		return

	var target0 : Variant = _tokens[1]
	var target1 : Variant = _tokens[3]
	var insert0 : Variant = _tokens[4]
	var else_token : Variant = _tokens[5] if _tokens.size() > 5 else null
	var else_indicator : Variant = else_token if else_token is String else null
	var insert1 : Variant = _tokens[6] if _tokens.size() > 6 else null

	if target0 is bool:
		target0 = 1.0 if target0 else 0.0

	if target1 is bool:
		target1 = 1.0 if target1 else 0.0

	var comparable : bool = (target0 is String and target1 is String) or (target0 is float and target1 is float)
	if not comparable or not (insert0 is String or insert0 is float):
		return

	# Other_12.gml:314: else_indicator must be undefined, or a string with insert_1 being a
	# string/real. The whole command is skipped otherwise, even when the condition is true
	# (a non-string token in slot 5 is not undefined).
	if else_token != null and (else_indicator == null or not (insert1 is String or insert1 is float)):
		return

	# Other_12.gml:270-339: both numbers and strings support all six comparisons; an unknown
	# operator is ignored (the switch's default breaks out without inserting anything).
	var op : String = _tokens[2] as String if _tokens[2] is String else ""
	var compared : Variant = null  # bool or null
	if target0 is float and target1 is float:
		var d0 : float = target0
		var d1 : float = target1
		match op:
			"==": compared = d0 == d1
			"!=": compared = d0 != d1
			">": compared = d0 > d1
			">=": compared = d0 >= d1
			"<": compared = d0 < d1
			"<=": compared = d0 <= d1
	elif target0 is String and target1 is String:
		var s0 : String = target0
		var s1 : String = target1
		# string.CompareOrdinal: compare UTF-16 code units (GDScript < compares by code point,
		# which only differs for supplementary characters; ASCII strings compare identically).
		var order : int = 0
		if s0 < s1:
			order = -1
		elif s0 > s1:
			order = 1
		match op:
			"==": compared = order == 0
			"!=": compared = order != 0
			">": compared = order > 0
			">=": compared = order >= 0
			"<": compared = order < 0
			"<=": compared = order <= 0

	if compared == null:
		return

	var result : bool = compared
	var insert : Variant = null
	if result:
		insert = insert0
	elif else_indicator == "else":
		insert = insert1

	if insert == null:
		return

	_insert_at_cursor(_token_text(insert))


## Returns float or null.
func _num(index : int) -> Variant:
	if index >= _tokens.size():
		return null

	# Other_12.gml types every numeric argument with is_real(): booleans and strings
	# (including "true" or numeric text) are not numbers and the argument is ignored.
	return _tokens[index] if _tokens[index] is float else null


## Returns bool or null.
func _bool(index : int) -> Variant:
	if index >= _tokens.size():
		return null

	# Other_12.gml types boolean arguments with is_bool(): 0/1 and "true" are rejected.
	return _tokens[index] if _tokens[index] is bool else null


# ------------------------------------------------------------- face

## Ports the "face" command of Other_12.gml (lines 341-373): -1 removes the face and pulls the
## text back, any other valid index creates it (moving the text right when there was none) at
## x - 35 * _scale_x, y + 25 * _scale_y with the typer's gui, depth and scale.
func _handle_face_command() -> void:
	var value : Variant = _num(1)
	if value == null:
		return

	var index : int = int(value)

	if index == -1:
		if face_node == null:
			return

		_destroy_face()
		_move_by(Vector2(-FaceShift * scale_x, 0.0))
		return

	# Other_12.gml: fface >= 0 && fface < array_length_1d(_group_face).
	if index < 0 or index >= face_sprites.size():
		return

	var existed : bool = face_node != null
	_destroy_face()

	if not existed:
		_move_by(Vector2(FaceShift * scale_x, 0.0))

	_create_face(index)


## Ports the "face_emotion" command of Other_12.gml (lines 375-385): the typer's own face, plus
## every face whose face_id matches an active {face_link id}.
func _handle_face_emotion_command() -> void:
	var value : Variant = _num(1)
	if value == null:
		return

	var emotion_value : int = int(value)

	var face : Face = face_node
	if face != null:
		face.emotion = emotion_value

	if _face_linked == -1:
		return

	_collect_linked_faces()
	for linked : Face in _linked_faces:
		linked.emotion = emotion_value


## Ports Step_2.gml (lines 115-131): the face mirrors the typer's gui, depth and talking state
## every frame, and linked faces mirror the talking state of the same face_id.
func _update_face() -> void:
	var talking_now : bool = _face_talking

	var face : Face = face_node
	if face != null:
		face.gui = gui
		face.depth = depth
		face.talking = talking_now

	if _face_linked == -1:
		return

	_collect_linked_faces()
	for linked : Face in _linked_faces:
		linked.talking = talking_now


## Step_2.gml:133-144: a typer linked with `{char_link id}` mirrors its talking state onto the
## char instance whose char_id matches. talking = !_sleep && !_paused && _char_proc &lt;= len(text).
func _update_linked_chars() -> void:
	if _char_linked == -1:
		return

	var tree : SceneTree = get_tree()
	if tree == null:
		return

	var talking_now : bool = _sleep <= 0.0 and not _paused and _char_proc <= _text.length()
	for node : Node in tree.get_nodes_in_group(Char.GroupName):
		var c : Char = node as Char
		if c != null and c.char_id == _char_linked:
			c.talking = talking_now


## All char instances in the scene (the reference's "with(char)" iterate).
func _all_chars() -> Array[Char]:
	var result : Array[Char] = []
	var tree : SceneTree = get_tree()
	if tree == null:
		return result

	for node : Node in tree.get_nodes_in_group(Char.GroupName):
		var c : Char = node as Char
		if c != null:
			result.append(c)
	return result


## Other_12.gml:537-556 `{sprite spr [image]}`: one glyph is generated from the sprite. The first
## argument is either a sprite name (quoted/backticked string) or a real resource index; an unknown
## name or out-of-range/non-integer index is ignored (asset_get_index + sprite_exists). The sprite is
## only active for that single NewChar call; text glyphs revert to the font afterwards.
func _execute_sprite_command() -> void:
	if _tokens.size() < 2:
		return

	var sprite_name : String = ""
	if _tokens[1] is String:
		var given_name : String = _tokens[1]
		if given_name.is_empty():
			return
		sprite_name = given_name
	elif _tokens[1] is float:
		var number : float = _tokens[1]
		if not is_finite(number) or number != floor(number) or number < -2147483648.0 or number > 2147483647.0:
			return
		var by_index : SpriteMeta = SpriteLibrary.get_by_index(int(number))
		if by_index == null:
			return
		sprite_name = by_index.name
	else:
		return

	if SpriteLibrary.lookup(sprite_name) == null:
		return

	var image : int = int(_tokens[2]) if _tokens.size() > 2 and _tokens[2] is float else 0
	_char_sprite = _frame_texture(sprite_name, image)
	_char_sprite_name = sprite_name
	_char_sprite_image = image
	_new_char("")
	_char_sprite = null
	_char_sprite_name = ""
	_char_sprite_image = 0


## Step_2.gml: !_sleep && !_paused && _char_proc &lt;= string_length(text).
var _face_talking : bool:
	get:
		return _sleep <= 0.0 and not _paused and _char_proc <= _text.length()


## Ports instance_create_depth(...) plus the gui/scale copies of Other_12.gml (lines 357-362).
## The face is a sibling of the typer so it shares its coordinate space (and therefore its
## CanvasLayer when the typer draws on the GUI layer).
func _create_face(index : int) -> void:
	var parent : Node = get_parent()
	if parent == null:
		return

	# _group_face[index] names a face object type in the reference; here one face type is
	# described by a single sprite name, reused for every emotion. An empty name draws nothing,
	# which is this port's equivalent of the missing spr_default fallback.
	var sprite_name : String = face_sprites[index] if index < face_sprites.size() else ""
	var new_face : Face = Face.new()
	new_face.name = "Face"
	new_face.position = position + Vector2(face_offset.x * scale_x, face_offset.y * scale_y)
	new_face.scale = Vector2(scale_x, scale_y)
	new_face.gui = gui
	new_face.depth = depth

	if not sprite_name.is_empty():
		new_face.idle_sprites[0] = sprite_name
		new_face.talk_sprites[0] = sprite_name

	parent.add_child(new_face)
	_face = new_face


## Ports instance_destroy(_face) + _face = noone from Other_12.gml and CleanUp_0.gml.
func _destroy_face() -> void:
	var face : Face = _face
	_face = null
	if face == null or not is_instance_valid(face):
		return

	# The reference destroys immediately; hiding first keeps the old portrait from being drawn
	# once between this command and the end of the frame, then the node is freed.
	face.visible = false
	face.queue_free()


## Ports the with(face) if(face_id == _face_linked) loops of Other_12.gml and Step_2.gml. This
## engine has no per-object-type instance list, so the faces are collected from the scene tree;
## the walk only happens while a {face_link} is active.
func _collect_linked_faces() -> void:
	_linked_faces.clear()

	var tree : SceneTree = get_tree()
	if tree == null:
		return

	# owned: false - the faces are created at runtime and have no scene owner.
	for node : Node in tree.root.find_children("*", "Node2D", true, false):
		var face : Face = node as Face
		if face != null and face.face_id == _face_linked:
			_linked_faces.append(face)


## Moves the typer the way the reference moves its glyph instances (event_user(4) / Other_14.gml).
## Glyph positions here are local to the typer, so moving the node carries them along; storing the
## new position keeps _update_position() from shifting them a second time.
func _move_by(delta : Vector2) -> void:
	position += delta
	_last_position = position


# ------------------------------------------------------------- effects

func _update_position() -> void:
	# Other_14.gml shifts the glyph instances when the typer moves because GML glyphs are
	# independent instances living in room space. Here glyph.position is local to this node:
	# moving the node already carries every glyph along, so shifting them again would double
	# the displacement (menu confirm jitter, closed-caption line scrolling).
	_last_position = position


func _apply_overrides() -> void:
	if not override_alpha_enabled and not override_color_text_enabled:
		return

	for glyph : TextGlyph in _glyphs:
		if override_alpha_enabled:
			glyph.alpha = override_alpha

		if override_color_text_enabled:
			glyph.color_text = override_color_text.duplicate()


func _play_voice() -> void:
	if _voice_played or _skipping or _instant or _voice < 0:
		return

	var sound_name : String = "snd_text_voice_typer" if _voice == 1 else "snd_text_voice_default"
	var audio_service : AudioService = null
	if GameBootstrap.instance != null:
		audio_service = GameBootstrap.instance.audio
	if audio_service != null:
		# Other_10.gml:56-62: audio_stop_sound(sound); audio_play_sound(sound, 0, false);
		# the voice is a single sound instance restarted per character, never stacked copies.
		if not audio_service.has_sound(sound_name):
			return

		audio_service.stop_sfx(sound_name)
		audio_service.play_sound(sound_name)
		_voice_played = true
		return

	_play_sound_name(sound_name)
	_voice_played = true


func _play_sound_name(sound_name : String) -> void:
	if GameBootstrap.instance != null and GameBootstrap.instance.audio != null:
		GameBootstrap.instance.audio.play_sound(sound_name)


# ------------------------------------------------------------- drawing

func _draw() -> void:
	for i : int in range(_glyphs.size()):
		var glyph : TextGlyph = _glyphs[i]
		var color_override : Variant = _glyph_colors.get(i)
		if color_override != null:
			var c : Color = color_override
			_draw_glyph(glyph, [c, c, c, c] as Array[Color])
		else:
			_draw_glyph(glyph, null)

	var soul_rect : Variant = choice_soul_rect
	if soul_rect != null and _soul != null:
		# Draw_0/Draw_64: draw_sprite(spr_battle_soul_red, 0, x+_choice_x, y+_choice_y) with sprite
		# origin (8, 8) - the 16x16 heart is centred on the choice point, not top-left aligned.
		draw_texture(_soul, (soul_rect as Rect2).position)


func _draw_glyph(glyph : TextGlyph, color_text_override : Variant) -> void:
	var glyph_colors : Array[Color] = glyph.color_text if color_text_override == null else color_text_override
	var offset : Vector2 = Vector2.ZERO
	if glyph.effect == 0:
		if glyph.effect_shook:
			offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))

		glyph.effect_shook = not glyph.effect_shook

	if glyph.sprite != null:
		# text_single/Other_10.gml: sprite glyphs draw with color_text[0] (not the averaged
		# gradient) and draw_sprite_ext aligns the sprite's origin with the instance position.
		var modulate_color : Color = glyph_colors[0] if glyph_colors.size() > 0 else Color.WHITE
		modulate_color.a = glyph.alpha * glyph.alpha_text
		draw_set_transform(glyph.position + offset, glyph.angle, Vector2(glyph.scale_x, glyph.scale_y))
		draw_texture(glyph.sprite, -glyph.sprite_origin, modulate_color)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	if glyph.font == null:
		return

	var glyph_font : Font = glyph.font
	var size : int = glyph.font_size
	var baseline : Vector2 = Vector2(0.0, glyph_font.get_ascent(size))

	# draw_text_transformed_color has four corner colours; a glyph quad carries them natively.
	# When the font has no such glyph (fallback font, private-use char) _draw_pass falls back to
	# draw_string with the averaged colour.
	var quad_result : Array = GlyphAtlas.try_get_quad(glyph_font, size, glyph.text)
	var has_quad : bool = not quad_result.is_empty()
	var quad : GlyphAtlas.Quad = quad_result[0] if has_quad else null

	draw_set_transform(glyph.position + offset, glyph.angle, Vector2(glyph.scale_x, glyph.scale_y))

	if glyph.shadow:
		_draw_pass(glyph_font, size, glyph.text, baseline, Vector2(glyph.shadow_x, glyph.shadow_y),
			glyph.color_shadow, glyph.alpha * glyph.alpha_shadow, has_quad, quad)

	if glyph.outline:
		# text_single/Other_10.gml shifts the draw position by whole screen pixels
		# (x + proc, x - proc for repeat(scale_x) steps, then y +/- proc for repeat(scale_y)).
		# _draw_pass applies its shift before draw_set_transform's scale, so divide by the glyph
		# scale to keep the outline offsets at +/-1..floor(scale) screen pixels per axis.
		var steps_x : int = int(floor(glyph.scale_x))
		var steps_y : int = int(floor(glyph.scale_y))
		var inv_x : float = 1.0 / glyph.scale_x if absf(glyph.scale_x) > 0.0001 else 0.0
		var inv_y : float = 1.0 / glyph.scale_y if absf(glyph.scale_y) > 0.0001 else 0.0
		for i : int in range(1, steps_x + 1):
			_draw_pass(glyph_font, size, glyph.text, baseline, Vector2(i * inv_x, 0.0), glyph.color_outline,
				glyph.alpha * glyph.alpha_outline, has_quad, quad)
			_draw_pass(glyph_font, size, glyph.text, baseline, Vector2(-i * inv_x, 0.0), glyph.color_outline,
				glyph.alpha * glyph.alpha_outline, has_quad, quad)

		for i : int in range(1, steps_y + 1):
			_draw_pass(glyph_font, size, glyph.text, baseline, Vector2(0.0, i * inv_y), glyph.color_outline,
				glyph.alpha * glyph.alpha_outline, has_quad, quad)
			_draw_pass(glyph_font, size, glyph.text, baseline, Vector2(0.0, -i * inv_y), glyph.color_outline,
				glyph.alpha * glyph.alpha_outline, has_quad, quad)

	_draw_pass(glyph_font, size, glyph.text, baseline, Vector2.ZERO, glyph_colors,
		glyph.alpha * glyph.alpha_text, has_quad, quad)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## One text pass (shadow, outline or text) either as a four-corner quad or, when the glyph is
## missing from the atlas, as the averaged single-colour draw_string.
func _draw_pass(font : Font, size : int, glyph_text : String, baseline : Vector2, shift : Vector2,
		corners : Array[Color], pass_alpha : float, has_quad : bool, quad : GlyphAtlas.Quad) -> void:
	# A uniform colour has no gradient to reproduce, and draw_string keeps the glyphs crisp
	# (the quad is sampled bilinearly, which thins solid text by a pixel). Only pay the quad
	# path when the four corners actually differ.
	if has_quad and not _is_uniform(corners):
		_draw_quad(quad, baseline + shift, corners, pass_alpha)
		return

	draw_string(font, baseline + shift, glyph_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
		_tint(_average(corners), pass_alpha), 3, 0, 0, FontMetrics.draw_oversampling(font))


## Draws one glyph bitmap with a per-corner colour. draw_text_transformed_color reads the
## reference argument order color[0], color[1], color[3], color[2] as TL, TR, BR, BL, so the
## quad's clockwise winding is TL, TR, BR, BL (TextGlyph stores TL, TR, BL, BR).
func _draw_quad(quad : GlyphAtlas.Quad, origin : Vector2, corners : Array[Color], quad_alpha : float) -> void:
	var top_left : Vector2 = origin + quad.offset
	var top_right : Vector2 = top_left + Vector2(quad.size.x, 0.0)
	var bottom_left : Vector2 = top_left + Vector2(0.0, quad.size.y)
	var bottom_right : Vector2 = top_left + quad.size

	var uv : Vector2 = quad.uv.position
	var uv_size : Vector2 = quad.uv.size

	draw_polygon(
		PackedVector2Array([top_left, top_right, bottom_right, bottom_left]),
		PackedColorArray([_tint(corners[0], quad_alpha), _tint(corners[1], quad_alpha), _tint(corners[3], quad_alpha), _tint(corners[2], quad_alpha)]),
		PackedVector2Array([uv, uv + Vector2(uv_size.x, 0.0), uv + uv_size, uv + Vector2(0.0, uv_size.y)]),
		quad.texture)


static func _is_uniform(corners : Array[Color]) -> bool:
	return corners[0].is_equal_approx(corners[1]) \
		and corners[0].is_equal_approx(corners[2]) \
		and corners[0].is_equal_approx(corners[3])


static func _tint(color : Color, tint_alpha : float) -> Color:
	var result : Color = color
	result.a = tint_alpha
	return result


## One frame of a sprite as a texture (battle BattleSprites.frame_texture helper, using SpriteLibrary).
static func _frame_texture(sprite_name : String, frame : int = 0) -> Texture2D:
	var frames : SpriteFrames = SpriteLibrary.frames(sprite_name)
	if frames == null or not frames.has_animation("default"):
		return null

	var count : int = frames.get_frame_count("default")
	if count <= 0:
		return null

	return frames.get_frame_texture("default", clampi(frame, 0, count - 1))
