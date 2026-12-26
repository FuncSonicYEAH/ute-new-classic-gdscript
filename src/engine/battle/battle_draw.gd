class_name BattleDraw
extends RefCounted
## Small drawing helpers shared by the hand-drawn battle nodes (spr_pixel rectangles).
## Port of the C# static class BattleDraw (src/engine/battle/BattleSupport.cs).


## draw_sprite_ext(spr_pixel, 0, x, y, w, h, 0, color, alpha) equivalent.
static func pixel_rect(canvas : CanvasItem, rect : Rect2, color : Color, alpha : float = 1.0) -> void:
	if canvas == null or rect.size.x <= 0.0 or rect.size.y <= 0.0 or alpha <= 0.0:
		return
	canvas.draw_rect(rect, Color(color.r, color.g, color.b, alpha))


## draw_text equivalent using an EngineFont (falls back to the theme font).
static func text(canvas : CanvasItem, font : EngineFont, position : Vector2, text_value : String,
		color : Color, alpha : float = 1.0) -> void:
	if canvas == null:
		return
	var file : Font = font.file if font != null and font.file != null else ThemeDB.fallback_font
	var size : int = font.size if font != null else 16
	canvas.draw_string(file, position, text_value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size,
		Color(color.r, color.g, color.b, alpha), 3, 0, 0, FontMetrics.draw_oversampling(file))
