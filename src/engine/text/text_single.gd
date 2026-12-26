class_name TextSingle
extends Node2D
## Port of <c>objects/text_single</c> (Create_0, Draw_76, Draw_0, Draw_64, Other_10): one piece of
## text that owns its own style - font, shadow, outline, four-corner colours and the shake effect.
## The reference typer spawned one instance per character; TextTyper draws its own
## glyphs with the same conventions, so this object stays available as a standalone node.
##
## Like draw_text_transformed_color, the text is drawn from the node origin with
## scale_x/scale_y/angle applied by the draw call rather than by Node2D.scale.
##
## draw_text_transformed_color takes four corner colours in one call (TL, TR, BR, BL). Godot's
## draw_string takes a single colour, so the four corners are approximated per character with the
## colour at the glyph centre, interpolated TL->TR and BL->BR; the reference argument order
## color[0], color[1], color[3], color[2] is preserved. The reference also draws multi-line text,
## while this port draws a single line from the node origin.

const DefaultAnimation : String = "default"

## GameMaker room speed: draw events run 60 times per second.
const StepSeconds : float = 1.0 / 60.0

## text: the string to draw (reference text).
var text : String = ""

## sprite: sprite name drawn instead of (or next to) the text; "" is the reference -1 (none).
var sprite : String = ""

## sprite_image: frame index inside sprite (reference sprite_image).
var sprite_image : int = 0

## font: reference font asset id (reference font, -1 = font_exists(font) is false).
var font_id : int = -1

## Resolved font used for drawing (reference draw_set_font(font)); null means font_exists(font)
## is false, so no text is drawn while the sprite still is.
var text_font : EngineFont = null

## scale_x (reference scale_x).
var scale_x : float = 1.0

## scale_y (reference scale_y).
var scale_y : float = 1.0

## angle in radians (reference angle).
var angle : float = 0.0

## shadow: draw the shadow pass first (reference shadow).
var shadow : bool = false

## outline: draw the outline passes around the text (reference outline).
var outline : bool = false

## Four-corner text colours, TL, TR, BL, BR (reference color_text); passed to the draw call as color[0], color[1], color[3], color[2].
var color_text : Array[Color] = []

## Four-corner shadow colours (reference color_shadow, default (41,41,87) top and (3,3,125) bottom).
var color_shadow : Array[Color] = []

## Four-corner outline colours (reference color_outline, default (110,110,110)).
var color_outline : Array[Color] = []

## shadow_x (reference shadow_x).
var shadow_x : float = 1.0

## shadow_y (reference shadow_y).
var shadow_y : float = 1.0

## alpha of the whole object (reference alpha).
var alpha : float = 1.0

## alpha of the text pass (reference alpha_text).
var alpha_text : float = 1.0

## alpha of the shadow pass (reference alpha_shadow).
var alpha_shadow : float = 1.0

## alpha of the outline pass (reference alpha_outline).
var alpha_outline : float = 1.0

## effect: -1 no offset, 0 shake (reference effect).
var effect : int = -1

## gui: draw on the GUI layer (reference gui); only meaningful inside a CanvasLayer.
var gui : bool = true

var _offset_x : float = 0.0
var _offset_y : float = 0.0
var _effect_shook : bool = false
var _effect_timer : float = 0.0
var _cached_sprite_texture : Texture2D = null
var _cached_sprite_texture_name : String = ""
var _cached_sprite_texture_image : int = -1


func _init() -> void:
	# Create_0.gml colours: white text, (41,41,87) shadow with a (3,3,125) bottom row and a
	# (110,110,110) outline.
	color_text = [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
	color_shadow = [
		Color(41.0 / 255.0, 41.0 / 255.0, 87.0 / 255.0),
		Color(41.0 / 255.0, 41.0 / 255.0, 87.0 / 255.0),
		Color(3.0 / 255.0, 3.0 / 255.0, 125.0 / 255.0),
		Color(3.0 / 255.0, 3.0 / 255.0, 125.0 / 255.0),
	]
	color_outline = [
		Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
		Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
		Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
		Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
	]


## Number of outline passes on one axis. Other_10.gml uses repeat(scale_x)/repeat(scale_y):
## GameMaker's repeat count is an integer, so fractional scales truncate toward zero.
static func outline_steps(scale_value : float) -> int:
	return int(floor(scale_value)) if scale_value > 0.0 else 0


func _process(delta : float) -> void:
	# Draw_76.gml: the pre-draw event updates the shake offsets before the draw event runs.
	match effect:
		-1:
			_offset_x = 0.0
			_offset_y = 0.0
			_effect_timer = 0.0
		0:
			# Draw_76.gml: every step flips _effect_shook, and the offsets are re-rolled on the
			# steps where it was still set, i.e. random_range(-1, 1) 30 times per second. The
			# timer converts that 60 Hz step count into delta seconds.
			_effect_timer += delta
			while _effect_timer >= StepSeconds:
				_effect_timer -= StepSeconds

				if _effect_shook:
					_offset_x = randf_range(-1.0, 1.0)
					_offset_y = randf_range(-1.0, 1.0)

				_effect_shook = not _effect_shook

	queue_redraw()


func _draw() -> void:
	# Draw_0.gml (gui false) and Draw_64.gml (gui true) both end in event_user(0) -> Other_10,
	# so both cases share this single draw path.
	var offset : Vector2 = Vector2(_offset_x, _offset_y)

	if text_font != null and not text.is_empty():
		if shadow:
			# Other_10.gml: shadow first, shifted by shadow_x * scale_x, shadow_y * scale_y.
			_draw_text_line(offset + Vector2(shadow_x * scale_x, shadow_y * scale_y), color_shadow, alpha_shadow * alpha)

		if outline:
			# Other_10.gml: repeat(scale_x) passes left and right, then repeat(scale_y) up and down.
			# repeat truncates fractional scales toward zero (same convention as TextTyper's outline).
			var steps_x : int = outline_steps(scale_x)
			for i : int in range(1, steps_x + 1):
				_draw_text_line(offset + Vector2(i, 0.0), color_outline, alpha_outline * alpha)
				_draw_text_line(offset + Vector2(-i, 0.0), color_outline, alpha_outline * alpha)

			var steps_y : int = outline_steps(scale_y)
			for i : int in range(1, steps_y + 1):
				_draw_text_line(offset + Vector2(0.0, i), color_outline, alpha_outline * alpha)
				_draw_text_line(offset + Vector2(0.0, -i), color_outline, alpha_outline * alpha)

		_draw_text_line(offset, color_text, alpha_text * alpha)

	if not sprite.is_empty():
		# Other_10.gml: draw_sprite_ext(sprite, sprite_image, ..., color_text[0], alpha_text*alpha).
		_draw_sprite(offset, alpha_text * alpha)


func _draw_text_line(offset : Vector2, colors : Array[Color], line_alpha : float) -> void:
	if text_font == null:
		return

	var font : EngineFont = text_font
	var size : int = font.size
	draw_set_transform(offset, angle, Vector2(scale_x, scale_y))

	# Other_10.gml passes the corners as color[0], color[1], color[3], color[2], which
	# draw_text_transformed_color reads as TL, TR, BR, BL.
	_draw_gradient_string(font.file, Vector2(0.0, font.file.get_ascent(size)), text, size,
		colors[0], colors[1], colors[3], colors[2], line_alpha)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Draws one line the way draw_text_transformed_color does: the four corner colours span the
## whole string's bounding box, so each glyph quad samples its own horizontal slice of the
## TL -> TR (top) and BL -> BR (bottom) edges. Glyphs the atlas cannot resolve fall back to
## draw_string with the averaged colour of that slice.
func _draw_gradient_string(font : Font, baseline : Vector2, line_text : String, size : int,
		top_left : Color, top_right : Color, bottom_right : Color, bottom_left : Color, line_alpha : float) -> void:
	# Uniform corners carry no gradient, and draw_string keeps those glyphs crisp; the quad path
	# is only needed when the four corners differ.
	if top_left.is_equal_approx(top_right) and top_left.is_equal_approx(bottom_right) \
			and top_left.is_equal_approx(bottom_left):
		var uniform_color : Color = top_left
		uniform_color.a = line_alpha
		draw_string(font, baseline, line_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, uniform_color,
			3, 0, 0, FontMetrics.draw_oversampling(font))
		return

	var width : float = font.get_string_size(line_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pen : float = 0.0
	for i : int in range(line_text.length()):
		var glyph : String = line_text.substr(i, 1)
		var advance : float = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		if glyph != " " and glyph != "\u3000":
			var u0 : float = clampf(pen / width, 0.0, 1.0) if width > 0.0 else 0.0
			var u1 : float = clampf((pen + advance) / width, 0.0, 1.0) if width > 0.0 else 1.0

			var left_top : Color = top_left.lerp(top_right, u0)
			var right_top : Color = top_left.lerp(top_right, u1)
			var left_bottom : Color = bottom_left.lerp(bottom_right, u0)
			var right_bottom : Color = bottom_left.lerp(bottom_right, u1)

			var quad_result : Array = GlyphAtlas.try_get_quad(font, size, glyph)
			if not quad_result.is_empty():
				var quad : GlyphAtlas.Quad = quad_result[0]
				var origin : Vector2 = baseline + Vector2(pen, 0.0) + quad.offset
				var uv : Vector2 = quad.uv.position
				var uv_size : Vector2 = quad.uv.size

				draw_polygon(
					PackedVector2Array([
						origin,
						origin + Vector2(quad.size.x, 0.0),
						origin + quad.size,
						origin + Vector2(0.0, quad.size.y),
					]),
					PackedColorArray([
						_with_alpha(left_top, line_alpha),
						_with_alpha(right_top, line_alpha),
						_with_alpha(right_bottom, line_alpha),
						_with_alpha(left_bottom, line_alpha),
					]),
					PackedVector2Array([uv, uv + Vector2(uv_size.x, 0.0), uv + uv_size, uv + Vector2(0.0, uv_size.y)]),
					quad.texture)
			else:
				var fallback_color : Color = left_top.lerp(right_top, 0.5).lerp(left_bottom.lerp(right_bottom, 0.5), 0.5)
				fallback_color.a = line_alpha
				draw_string(font, baseline + Vector2(pen, 0.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, size, fallback_color,
					3, 0, 0, FontMetrics.draw_oversampling(font))

		pen += advance


static func _with_alpha(color : Color, a : float) -> Color:
	var result : Color = color
	result.a = a
	return result


func _draw_sprite(offset : Vector2, sprite_alpha : float) -> void:
	var texture : Texture2D = _sprite_texture()
	if texture == null:
		return

	var tint : Color = color_text[0]
	tint.a = sprite_alpha
	draw_set_transform(offset, angle, Vector2(scale_x, scale_y))
	draw_texture(texture, -SpriteLibrary.origin(sprite), tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Frame texture of sprite, cached until the sprite name or frame changes.
func _sprite_texture() -> Texture2D:
	if _cached_sprite_texture_name == sprite and _cached_sprite_texture_image == sprite_image:
		return _cached_sprite_texture

	_cached_sprite_texture_name = sprite
	_cached_sprite_texture_image = sprite_image
	_cached_sprite_texture = null
	if not sprite.is_empty():
		var frames : SpriteFrames = SpriteLibrary.frames(sprite)
		if frames != null:
			_cached_sprite_texture = frames.get_frame_texture(DefaultAnimation, sprite_image)
	return _cached_sprite_texture
