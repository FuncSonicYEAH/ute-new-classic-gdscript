class_name GameFonts
extends RefCounted
## The two global GameMaker bitmap fonts of the reference (they live in the .yyp, not in the locale
## font list): <c>font_crypt_of_tomorrow</c> is used by the logo prompt, the menu copyright block and
## the ui_menu LV/HP/G block; <c>font_mars_needs_cunnilingus</c> is used by the battle HUD.
## TextServer cannot read GameMaker bitmap sheets, so the port draws the same text with the
## matching TTF at the metric-equivalent size:
## - crypt: reference size 6, drawn at scale 2 -> size 10 here (advance 10, height 12, ascent 10).
## - mars: reference shift 15 with 25 px glyph cells -> size 24 here (advance 15, height 24, ascent 18).
## Both .import files disable antialiasing/hinting/subpixel positioning so the pixel-font look of the
## reference sheet survives.

## Horizontal anchor for GameFonts drawing (GameMaker halign). Values match the C# enum FontAlignX.
enum FontAlignX {
	Left,
	Center,
	Right,
}

## Vertical anchor for GameFonts drawing (GameMaker valign). Values match the C# enum FontAlignY.
enum FontAlignY {
	Top,
	Middle,
	Bottom,
}

## Reference resource name, also the asset file name.
const CryptAsset : String = "font_crypt_of_tomorrow"

## Reference resource name, also the asset file name.
const MarsAsset : String = "font_mars_needs_cunnilingus"

## Folder holding the two TTF copies.
const FontFolder : String = "res://assets/fonts"

## crypt: reference size 6 x scale 2.
const CryptSize : int = 10

## mars: the size whose advance (15) matches the reference font's shift.
const MarsSize : int = 24

## draw_text_ext_transformed sep 9 x yscale 2, only used by the ui_menu status block.
const CryptLineSep : float = 18.0

static var _loaded : bool = false
static var _crypt : Font = null
static var _mars : Font = null

## font_crypt_of_tomorrow (null when the asset is missing or not imported).
static var crypt : Font:
	get:
		_ensure_loaded()
		return _crypt

## font_mars_needs_cunnilingus (null when the asset is missing or not imported).
static var mars : Font:
	get:
		_ensure_loaded()
		return _mars

## True when both fonts loaded.
static var ready : bool:
	get:
		_ensure_loaded()
		return _crypt != null and _mars != null


## Lazy loader. A missing asset warns once and falls back to the theme font at draw time instead
## of throwing, so a checkout that never ran "godot --headless --import" still shows a UI.
static func _ensure_loaded() -> void:
	if _loaded:
		return

	_loaded = true
	_crypt = _load_font(CryptAsset)
	_mars = _load_font(MarsAsset)


static func _load_font(asset : String) -> Font:
	var path : String = font_path(asset)
	if not ResourceLoader.exists(path):
		push_warning("GameFonts: %s is missing (run: godot --headless --path . --import)" % path)
		return null

	var font : Font = load(path) as Font
	if font == null:
		push_warning("GameFonts: could not load " + path)

	return font


## res:// path of one of the two global fonts.
static func font_path(asset : String) -> String:
	return "%s/%s.ttf" % [FontFolder, asset]


## Draws text for a crypt-of-tomorrow target. The anchor is the reference
## draw_text/draw_text_ext_transformed position: Top means "top edge at anchor.y", Bottom means
## "descender of the last line at anchor.y" (GameMaker valign semantics).
static func draw_crypt(canvas : CanvasItem, text : String, anchor : Vector2, align_x : int,
		align_y : int, color : Color, alpha : float = 1.0, line_sep : float = -1.0) -> void:
	draw(canvas, crypt, CryptSize, text, anchor, align_x, align_y, color, alpha, line_sep)


## Same as draw_crypt() for the battle HUD font (mars).
static func draw_mars(canvas : CanvasItem, text : String, anchor : Vector2, align_x : int,
		align_y : int, color : Color, alpha : float = 1.0, line_sep : float = -1.0) -> void:
	draw(canvas, mars, MarsSize, text, anchor, align_x, align_y, color, alpha, line_sep)


## Baseline drawing with GameMaker alignment semantics. Lines are split on '&amp;' (the port's
## TextTyper line marker, used by the reference strings) and on '\n'. A negative line_sep means
## "the font's own line height", which is what draw_text uses.
static func draw(canvas : CanvasItem, font : Font, size : int, text : String, anchor : Vector2,
		align_x : int, align_y : int, color : Color, alpha : float = 1.0, line_sep : float = -1.0) -> void:
	if canvas == null or text.is_empty():
		return

	var face : Font = font if font != null else ThemeDB.fallback_font
	if font == null:
		# Keep the block visible (and legible) when the asset was never imported.
		size = maxi(size, 16)

	var sep : float = line_sep if line_sep >= 0.0 else face.get_height(size)
	var lines : PackedStringArray = split_lines(text)
	var ascent : float = face.get_ascent(size)
	var descent : float = face.get_descent(size)
	var first_baseline : float
	match align_y:
		FontAlignY.Top:
			first_baseline = anchor.y + ascent
		FontAlignY.Middle:
			first_baseline = anchor.y - (ascent + descent + sep * (lines.size() - 1)) * 0.5 + ascent
		_:
			first_baseline = anchor.y - descent - sep * (lines.size() - 1)

	var tint : Color = Color(color.r, color.g, color.b, color.a * alpha)
	for index : int in range(lines.size()):
		var line : String = lines[index]
		if line.is_empty():
			continue

		var width : float = face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
		var x : float = anchor.x
		match align_x:
			FontAlignX.Center:
				x = anchor.x - width * 0.5
			FontAlignX.Right:
				x = anchor.x - width
			_:
				x = anchor.x
		canvas.draw_string(face, Vector2(x, first_baseline + sep * index), line,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, tint, 3, 0, 0, FontMetrics.draw_oversampling(face))


## Screen size of a crypt block (used by tests).
static func measure_crypt(text : String) -> Vector2:
	return measure(crypt, CryptSize, text)


## Size of a multi-line block: max line width x (ascent + descent + sep * (lines - 1)).
static func measure(font : Font, size : int, text : String, line_sep : float = -1.0) -> Vector2:
	var face : Font = font if font != null else ThemeDB.fallback_font
	if font == null:
		size = maxi(size, 16)

	var sep : float = line_sep if line_sep >= 0.0 else face.get_height(size)
	var lines : PackedStringArray = split_lines(text)
	var width : float = 0.0
	for line : String in lines:
		width = maxf(width, face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x)

	var height : float = face.get_ascent(size) + face.get_descent(size) + sep * maxi(0, lines.size() - 1)
	return Vector2(width, height)


## Splits reference strings: '&amp;' is the port's newline marker, '\n' also accepted.
static func split_lines(text : String) -> PackedStringArray:
	return text.replace("&", "\n").split("\n", true)
