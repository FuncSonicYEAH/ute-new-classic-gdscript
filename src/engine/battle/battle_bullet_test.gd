class_name BattleBulletTest
extends BattleBullet
## Minimal moving bullet used by BattleEnemyDummy and the fallback encounter: it moves at a
## constant velocity in pixels per second and frees itself once it leaves the board.

## Velocity in pixels per second.
var velocity : Vector2 = Vector2.ZERO


func get_half_size() -> Vector2:
	return Vector2(4.0, 4.0)


func get_sprite_name() -> String:
	return "spr_pixel"


func step(delta : float) -> void:
	if destroyed:
		return

	position += velocity * delta
	super.step(delta)

	var bounds : Rect2 = Rect2(0.0, 0.0, 640.0, 480.0)
	if battle != null and battle.board != null:
		bounds = battle.board.board_rect
	if not bounds.grow(32.0).has_point(position):
		on_turn_end()
