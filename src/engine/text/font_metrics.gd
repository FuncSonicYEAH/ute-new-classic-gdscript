class_name FontMetrics
extends RefCounted
## Re-implements the metrics GameMaker's <c>font_add(ttf, size, bold, ...)</c> produces, so the port
## lays text out on the same whole-pixel advances as the reference:
## - the advance comes from the TTF's own hmtx table: <c>advanceUnits * size / unitsPerEm</c>.
##   Godot's Font.get_string_size() rounds that value first (determination_sans at size 10
##   reports 5 for the raw 5.25) and does not reflect bold at all.
## - bold is FreeType's synthetic embolden (FT_GlyphSlot_Embolden), which widens the glyph and
##   adds <c>size / 24</c> pixels to its advance. Every locale font in the reference declares
##   <c>bold=1</c>; for determination_sans that turns 5.25 + 0.4167 into 6 whole pixels, the 1 px gap
##   between the 5 px-wide bold pixel glyphs.
## - GameMaker stores an advance as a whole pixel count, rounding half up.

static var _cache : Dictionary = {}  # FontFile (instance id) -> TtfData or null


## GameMaker's <c>string_width(text)</c> for a font loaded with <c>font_add</c> (no kerning,
## whole-pixel glyph advances).
static func advance(font : EngineFont, text : String) -> int:
	if font == null or text.is_empty():
		return 0

	var data : TtfData = _get_data(font.file)
	if data == null:
		return int(round(font.file.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font.size).x))

	# FreeType's embolden strength is em / 24, i.e. size / 24 pixels.
	var bold : float = float(font.size) / 24.0 if font.bold else 0.0
	var per_unit : float = float(font.size) / float(data.units_per_em)
	var total : int = 0
	var length : int = text.length()
	var i : int = 0
	while i < length:
		var codepoint : int = text.unicode_at(i)
		# C# char is UTF-16: a surrogate pair forms one codepoint (GDScript iterates by codepoint).
		var units : int = 0
		if data.cmap.has(codepoint) and int(data.cmap[codepoint]) < data.advance_units.size():
			units = data.advance_units[int(data.cmap[codepoint])]
		elif data.advance_units.size() > 0:
			units = data.advance_units[0]

		total += int(floor(float(units) * per_unit + bold + 0.5))
		i += 1

	return total


## Returns the `draw_*` oversampling factor for [param font]: pixel fonts (imported with
## antialiasing disabled) must stay rasterized at their base size so fractional canvas scaling
## enlarges their texels with the nearest filter instead of re-rasterizing the glyphs at a
## fractional size (which breaks their pixel grid). Antialiased fonts keep the viewport's
## automatic oversampling.
static func draw_oversampling(font : Font) -> float:
	var file : FontFile = _unwrap(font)
	if file != null and file.antialiasing == TextServer.FONT_ANTIALIASING_NONE:
		return 1.0
	return 0.0


static func _unwrap(font : Font) -> FontFile:
	var current : Font = font
	while current is FontVariation:
		current = (current as FontVariation).base_font

	return current as FontFile


static func _get_data(font : Font) -> TtfData:
	var file : FontFile = _unwrap(font)
	if file == null:
		return null

	var key : int = file.get_instance_id()
	if _cache.has(key):
		return _cache[key] as TtfData

	var bytes : PackedByteArray = PackedByteArray()
	# The imported FontFile keeps the original font data; fall back to the source file.
	if file.data != null:
		bytes = file.data
	if bytes.size() < 12:
		var path : String = file.resource_path
		if not path.is_empty() and FileAccess.file_exists(path):
			bytes = FileAccess.get_file_as_bytes(path)

	var data : TtfData = _parse(bytes) if bytes.size() >= 12 else null
	_cache[key] = data
	return data


static func _parse(data : PackedByteArray) -> TtfData:
	var table_count : int = _u16(data, 4)
	var head : int = -1
	var hhea : int = -1
	var maxp : int = -1
	var hmtx : int = -1
	var cmap : int = -1
	var data_length : int = data.size()
	for i : int in range(table_count):
		var record : int = 12 + i * 16
		if record + 16 > data_length:
			break

		var tag : String = data.slice(record, record + 4).get_string_from_ascii()
		var offset : int = _u32(data, record + 8)
		match tag:
			"head":
				head = offset
			"hhea":
				hhea = offset
			"maxp":
				maxp = offset
			"hmtx":
				hmtx = offset
			"cmap":
				cmap = offset

	if head < 0 or hhea < 0 or hmtx < 0:
		return null
	if head + 20 > data_length or hhea + 36 > data_length or hmtx + 2 > data_length:
		return null

	var result : TtfData = TtfData.new()
	result.units_per_em = _u16(data, head + 18)
	if result.units_per_em <= 0:
		return null

	var number_of_h_metrics : int = _u16(data, hhea + 34)
	var num_glyphs : int = _u16(data, maxp + 4) if maxp >= 0 and maxp + 6 <= data_length else number_of_h_metrics
	if number_of_h_metrics <= 0:
		return null

	var glyph_total : int = maxi(num_glyphs, number_of_h_metrics)
	result.advance_units.resize(glyph_total)
	var last : int = 0
	for glyph : int in range(glyph_total):
		if glyph < number_of_h_metrics:
			var address : int = hmtx + glyph * 4
			if address + 2 <= data_length:
				last = _u16(data, address)
		result.advance_units[glyph] = last

	if cmap >= 0 and cmap + 4 <= data_length:
		_parse_cmap(data, cmap, result)

	return result


static func _parse_cmap(data : PackedByteArray, cmap : int, result : TtfData) -> void:
	var data_length : int = data.size()
	var count : int = _u16(data, cmap + 2)
	var best4 : int = -1
	var best12 : int = -1
	for i : int in range(count):
		var record : int = cmap + 4 + i * 8
		if record + 8 > data_length:
			break
		var platform : int = _u16(data, record)
		var encoding : int = _u16(data, record + 2)
		var subtable : int = cmap + _u32(data, record + 4)
		var is_unicode : bool = platform == 0 or (platform == 3 and (encoding == 1 or encoding == 10))
		if not is_unicode or subtable + 2 > data_length:
			continue

		var format : int = _u16(data, subtable)
		if format == 12:
			best12 = subtable
		elif format == 4 and best4 < 0:
			best4 = subtable

	if best4 >= 0 and best4 + 14 <= data_length:
		var segment_count : int = _u16(data, best4 + 6) / 2
		var end_codes : int = best4 + 14
		var start_codes : int = end_codes + segment_count * 2 + 2
		var deltas : int = start_codes + segment_count * 2
		var range_offsets : int = deltas + segment_count * 2
		for i : int in range(segment_count):
			if range_offsets + i * 2 + 2 > data_length:
				break
			var start : int = _u16(data, start_codes + i * 2)
			var end : int = _u16(data, end_codes + i * 2)
			var delta : int = _u16(data, deltas + i * 2)
			var range_offset : int = _u16(data, range_offsets + i * 2)
			var codepoint : int = start
			while codepoint <= end and codepoint != 0xFFFF:
				var glyph : int = 0
				if range_offset == 0:
					glyph = (codepoint + delta) & 0xFFFF
				else:
					var address : int = range_offsets + i * 2 + range_offset + (codepoint - start) * 2
					if address + 2 <= data_length:
						var raw : int = _u16(data, address)
						glyph = 0 if raw == 0 else ((raw + delta) & 0xFFFF)

				if glyph != 0:
					result.cmap[codepoint] = glyph
				codepoint += 1

	if best12 >= 0 and best12 + 16 <= data_length:
		var groups : int = _u32(data, best12 + 12)
		for i : int in range(groups):
			var group : int = best12 + 16 + i * 12
			if group + 12 > data_length:
				break
			var start : int = _u32(data, group)
			var end : int = _u32(data, group + 4)
			var start_glyph : int = _u32(data, group + 8)
			var codepoint : int = start
			while codepoint <= end and codepoint - start < 65536:
				result.cmap[codepoint] = (start_glyph + (codepoint - start)) & 0xFFFF
				codepoint += 1


static func _u16(data : PackedByteArray, offset : int) -> int:
	if offset < 0 or offset + 2 > data.size():
		return 0
	return (data[offset] << 8) | data[offset + 1]


static func _u32(data : PackedByteArray, offset : int) -> int:
	if offset < 0 or offset + 4 > data.size():
		return 0
	return (data[offset] << 24) | (data[offset + 1] << 16) | (data[offset + 2] << 8) | data[offset + 3]


## Parsed TTF metric tables (C# nested class TtfData).
class TtfData:
	extends RefCounted
	var units_per_em : int = 1000
	var advance_units : PackedInt32Array = PackedInt32Array()
	var cmap : Dictionary = {}  # int codepoint -> int glyph index
