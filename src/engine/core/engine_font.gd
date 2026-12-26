class_name EngineFont
extends RefCounted
## A loaded locale font (reference scripts/Lang_LoadFont + the locale .ini): the ttf/variation
## plus the pixel size and bold flag declared in the .ini.
## Port of the C# <c>readonly record struct EngineFont(Font File, int Size, bool Bold)</c>.

var file : Font = null
var size : int = 0
var bold : bool = false


func _init(p_file : Font = null, p_size : int = 0, p_bold : bool = false) -> void:
	file = p_file
	size = p_size
	bold = p_bold


static func make(p_file : Font, p_size : int, p_bold : bool) -> EngineFont:
	return EngineFont.new(p_file, p_size, p_bold)
