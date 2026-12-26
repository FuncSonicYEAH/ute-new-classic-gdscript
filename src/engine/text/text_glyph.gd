class_name TextGlyph
extends RefCounted
## One typed character (port of <c>objects/text_single</c>). The typewriter owns the glyphs and
## draws them itself instead of spawning one node per character like the GameMaker version did.

var text : String = ""

## Font used for this glyph (null for a sprite glyph).
var font : Font = null

var font_size : int = 10
var position : Vector2 = Vector2.ZERO
var scale_x : float = 1.0
var scale_y : float = 1.0
var angle : float = 0.0

## Four-corner colours, top-left / top-right / bottom-left / bottom-right (reference color_text).
## draw_glyph passes them to the quad as TL, TR, BR, BL, matching draw_text_transformed_color.
var color_text : Array[Color] = [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]

## Four-corner shadow colours (reference color_shadow).
var color_shadow : Array[Color] = [
	Color(41.0 / 255.0, 41.0 / 255.0, 87.0 / 255.0),
	Color(41.0 / 255.0, 41.0 / 255.0, 87.0 / 255.0),
	Color(3.0 / 255.0, 3.0 / 255.0, 125.0 / 255.0),
	Color(3.0 / 255.0, 3.0 / 255.0, 125.0 / 255.0),
]

## Four-corner outline colours (reference color_outline).
var color_outline : Array[Color] = [
	Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
	Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
	Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
	Color(110.0 / 255.0, 110.0 / 255.0, 110.0 / 255.0),
]

var shadow : bool = false
var outline : bool = false
var shadow_x : float = 1.0
var shadow_y : float = 1.0

var alpha : float = 1.0
var alpha_text : float = 1.0
var alpha_shadow : float = 1.0
var alpha_outline : float = 1.0

## -1 = none, 0 = shake (reference text_single Draw_76).
var effect : int = -1

## Optional sprite rendered instead of a glyph of text.
var sprite : Texture2D = null

var sprite_image : int = 0

## sprite_get_xoffset / sprite_get_yoffset of the sprite glyph (zero for text glyphs).
var sprite_origin : Vector2 = Vector2.ZERO

## Port of the C# internal field <c>EffectShook</c> (the shake flip-flop of Draw_76).
var effect_shook : bool = false
