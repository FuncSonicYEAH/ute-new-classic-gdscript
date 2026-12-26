class_name LangFontInfo
extends RefCounted
## One localised font loaded by LangService (port of the font_add branch of
## scripts/Lang_LoadFont/Lang_LoadFont.gml). The .ini metrics are kept verbatim so the text layer
## can reproduce GameMaker's font_add(size, bold, italic, first, last) parameters, which Godot's
## dynamic TTF rendering takes at draw time instead of at load time.

## Port of the "key" entry of the font .ini (the lookup name).
var key : String = ""

## Port of the font handle returned by font_add (ttf, or a bold FontVariation).
var font : EngineFont = null

## Port of the "italic" entry passed to font_add.
var italic : bool = false

## Port of the "first" entry passed to font_add.
var first : int = 32

## Port of the "last" entry passed to font_add.
var last : int = 128

## Port of the "string_map" entry used by font_add_sprite_ext.
var string_map : String = ""

## Port of the "is_proportional" entry used by font_add_sprite.
var is_proportional : bool = false

## Port of the "separation" entry used by font_add_sprite.
var separation : int = 0

## Port of the "size" entry passed to font_add.
var size : int:
	get:
		return font.size

## Port of the "bold" entry passed to font_add.
var bold : bool:
	get:
		return font.bold


## Port of the font_add result keyed by the "key" entry read in Lang_LoadFont.
func _init(p_key : String = "", p_font : EngineFont = null, p_italic : bool = false, p_first : int = 32,
		p_last : int = 128, p_string_map : String = "", p_is_proportional : bool = false, p_separation : int = 0) -> void:
	key = p_key
	font = p_font
	italic = p_italic
	first = p_first
	last = p_last
	string_map = p_string_map
	is_proportional = p_is_proportional
	separation = p_separation
