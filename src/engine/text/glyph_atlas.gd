class_name GlyphAtlas
extends RefCounted
## Resolves a dynamic-font glyph into a textured quad so one character can carry four different
## corner colours - the port of <c>draw_text_transformed_color</c>, whose four-corner gradient has
## no single-colour equivalent in Godot's CanvasItem.draw_string().
##
## The reference draws each character with <c>draw_text_transformed_color(x, y, ch, sx, sy, angle,
## color_text[0], color_text[1], color_text[3], color_text[2], alpha)</c>, i.e. TL / TR / BR / BL.
## Godot's CanvasItem.draw_polygon() accepts per-vertex colours, so drawing the glyph bitmap as a quad
## reproduces that gradient exactly.
##
## The bitmap comes from TextServer: after <c>font_render_glyph</c>,
## <c>font_get_glyph_uv_rect</c> / <c>font_get_glyph_offset</c> / <c>font_get_glyph_size</c> report
## where the glyph landed and <c>font_get_texture_image</c> returns the whole font atlas page as an
## L8 luminance image. The page is converted once to white RGB with the luminance as alpha, because a
## plain L8 ImageTexture would draw empty atlas space as opaque black.
##
## A page that was already converted is refreshed in place (one texture per font/size/page);
## every quad keeps pointing at that texture, so all previously drawn glyphs stay correct.


## Diagnostics: number of glyphs resolved successfully.
static var resolved_glyphs : int = 0

## Diagnostics: number of atlas pages converted to RGBA.
static var converted_pages : int = 0

## Number of times a converted page was refreshed for a newly packed glyph.
static var page_refreshes : int = 0


## One rasterised glyph: its atlas page, the page-space UV rect and its baseline offset.
class Quad:
	extends RefCounted
	## Atlas page (white RGB, coverage in alpha).
	var texture : Texture2D = null
	## Region of texture holding this glyph, in 0..1 UV space.
	var uv : Rect2 = Rect2()
	## Top-left of the glyph relative to the text baseline pen position.
	var offset : Vector2 = Vector2.ZERO
	## Glyph bitmap size in pixels.
	var size : Vector2 = Vector2.ZERO

	func _init(p_texture : Texture2D = null, p_uv : Rect2 = Rect2(), p_offset : Vector2 = Vector2.ZERO, p_size : Vector2 = Vector2.ZERO) -> void:
		texture = p_texture
		uv = p_uv
		offset = p_offset
		size = p_size


static var _pages : Dictionary = {}  # "rid|size|page" -> {"texture": Texture2D, "size": Vector2}
static var _quads : Dictionary = {}  # "rid|size|glyph" -> Quad or null (miss)


## Finds text in font at size and returns its quad in a one-element array ([Quad]), or an empty array
## when the font has no such glyph (the C# out-parameter form: <c>TryGetQuad(font, size, text, out quad)</c>).
## Callers keep using CanvasItem.draw_string() on failure.
static func try_get_quad(font : Font, size : int, text : String) -> Array:
	if font == null or text.is_empty() or size <= 0:
		return []

	var server : TextServer = TextServerManager.get_primary_interface()
	if server == null:
		return []

	var size_vector : Vector2i = Vector2i(size, 0)
	var glyph_char : String = text.substr(0, 1)

	for rid : RID in font.get_rids():
		var glyph : int = server.font_get_glyph_index(rid, size, glyph_char.unicode_at(0), 0)
		if glyph == 0:
			continue

		var quad_key : String = "%s|%d|%d" % [str(rid), size, glyph]
		if _quads.has(quad_key):
			var cached : Quad = _quads[quad_key] as Quad
			return [cached] if cached != null else []

		# Rendering first is what populates the atlas and the glyph metrics; reading them
		# before this call reports zeros.
		server.font_render_glyph(rid, size_vector, glyph)

		var glyph_size : Vector2 = server.font_get_glyph_size(rid, size_vector, glyph)
		if glyph_size.x <= 0.0 or glyph_size.y <= 0.0:
			_quads[quad_key] = null
			continue

		var page : int = server.font_get_glyph_texture_idx(rid, size_vector, glyph)
		var page_key : String = "%s|%d|%d" % [str(rid), size, page]

		# A new glyph may have been packed into a page that was converted earlier, so the
		# cached texture for that page no longer contains it. Refresh that texture in place
		# instead of replacing it: every quad already handed out keeps pointing at the same
		# ImageTexture, and the project holds one texture per (font, size, page).
		if _pages.has(page_key):
			_refresh_page(server, rid, size, page)

		var page_entry : Dictionary = _get_page(server, rid, size, page)
		var texture : Texture2D = page_entry["texture"] as Texture2D
		var page_size : Vector2 = page_entry["size"]
		if texture == null:
			_quads[quad_key] = null
			continue

		# font_get_glyph_uv_rect reports pixels inside the atlas page; draw polygons want
		# 0..1 UVs, so divide by the page size.
		var pixel_uv : Rect2 = server.font_get_glyph_uv_rect(rid, size_vector, glyph)
		var uv : Rect2 = Rect2(pixel_uv.position / page_size, pixel_uv.size / page_size)

		var quad : Quad = Quad.new(texture, uv, server.font_get_glyph_offset(rid, size_vector, glyph), glyph_size)
		_quads[quad_key] = quad
		resolved_glyphs += 1
		return [quad]

	return []


## Clears every cached page and glyph; used by tests that reload fonts.
static func reset() -> void:
	_pages.clear()
	_quads.clear()
	resolved_glyphs = 0
	converted_pages = 0
	page_refreshes = 0


## Re-uploads an already converted page after a new glyph was packed into it.
static func _refresh_page(server : TextServer, font_rid : RID, size : int, page : int) -> void:
	var page_key : String = "%s|%d|%d" % [str(font_rid), size, page]
	if not _pages.has(page_key):
		return

	var cached : Dictionary = _pages[page_key]
	var atlas : Image = server.font_get_texture_image(font_rid, Vector2i(size, 0), page)
	var texture : ImageTexture = cached["texture"] as ImageTexture
	if atlas == null or texture == null:
		return

	texture.update(_to_coverage_image(atlas))
	page_refreshes += 1


static func _get_page(server : TextServer, font_rid : RID, size : int, page : int) -> Dictionary:
	var page_key : String = "%s|%d|%d" % [str(font_rid), size, page]
	if _pages.has(page_key):
		return _pages[page_key]

	var atlas : Image = server.font_get_texture_image(font_rid, Vector2i(size, 0), page)
	var texture : Texture2D = null if atlas == null else ImageTexture.create_from_image(_to_coverage_image(atlas))
	var page_size : Vector2 = Vector2.ONE if atlas == null else Vector2(atlas.get_width(), atlas.get_height())
	var entry : Dictionary = {"texture": texture, "size": page_size}
	_pages[page_key] = entry
	if texture != null:
		converted_pages += 1

	return entry


## Font atlas pages are L8 luminance (glyph coverage, black background). Textures drawn through
## a quad have no font special-casing, so the luminance becomes the alpha of a white image.
static func _to_coverage_image(atlas : Image) -> Image:
	if atlas.get_format() != Image.FORMAT_L8:
		return atlas

	var luminance : PackedByteArray = atlas.get_data()
	var width : int = atlas.get_width()
	var height : int = atlas.get_height()
	var pixels : int = width * height
	var rgba : PackedByteArray = PackedByteArray()
	rgba.resize(pixels * 4)
	var o : int = 0
	for i : int in range(pixels):
		rgba[o] = 255
		rgba[o + 1] = 255
		rgba[o + 2] = 255
		rgba[o + 3] = luminance[i] if i < luminance.size() else 0
		o += 4

	return Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, rgba)
