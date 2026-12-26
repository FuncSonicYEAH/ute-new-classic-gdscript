class_name BattleBoardFrame
extends Node2D
## Draws the four thickness_frame border rectangles on top of the surface blit
## (the second half of objects/battle_board/Step_0.gml plus its Draw_0.gml).

## Owning board.
var board : BattleBoard = null


func _process(_delta : float) -> void:
	queue_redraw()


func _draw() -> void:
	# battle_board/Step_0.gml:85-116 and Draw_0.gml:9-12 always compute and draw the four frame
	# rectangles; enable_frame only hides the four collision blocks.
	if board == null:
		return

	var x : float = board.x
	var y : float = board.y
	var left : float = board.left
	var right : float = board.right
	var up : float = board.up
	var down : float = board.down
	var thickness : float = board.thickness_frame
	var width : float = left + right + thickness * 2.0
	var height : float = up + down + thickness * 2.0

	var frames : Array[Rect2] = [
		Rect2(x - left - thickness, y - up - thickness, width, thickness),
		Rect2(x - left - thickness, y - up - thickness, thickness, height),
		Rect2(x - left - thickness, y + down, width, thickness),
		Rect2(x + right, y - up - thickness, thickness, height),
	]

	if board.is_rotated:
		# Draw_0.gml draws each frame sprite at its Other_10-rotated corner with image_angle=_angle.
		var rotation : float = deg_to_rad(-board.angle)
		for frame : Rect2 in frames:
			var corner : Vector2 = board.rotate_point(frame.position)
			draw_set_transform(corner, rotation, Vector2.ONE)
			BattleDraw.pixel_rect(self, Rect2(Vector2.ZERO, frame.size), board.color_frame, board.alpha_frame)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	for frame : Rect2 in frames:
		BattleDraw.pixel_rect(self, frame, board.color_frame, board.alpha_frame)
