class_name BattleBullet
extends Node2D
## Port of objects/battle_bullet (Create_0, Step_0, Draw_0, Other_10, Other_11).
##
## The reference draws itself onto the board surface and destroys itself on the TURN_END bullet
## event. Content subclasses/instances reuse this class and add their own movement; the port ticks
## every bullet from Battle so collisions do not depend on Godot physics.

## Owning battle.
var battle : Battle = null

## Reference depth before Battle redirects it into the board canvas.
var destroyed : bool = false


## Half size used for the soul overlap test (sprite size / 2).
func get_half_size() -> Vector2:
	return Vector2(8.0, 8.0)


## Sprite name for the hand-drawn bullet; empty means no visual.
func get_sprite_name() -> String:
	return ""


## Collision rectangle in world space.
var bullet_rect : Rect2:
	get:
		return Rect2(position - get_half_size(), get_half_size() * 2.0)


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.BULLET (drawn into the board surface by Battle).
	z_index = 500  # -(DEPTH_BATTLE.BULLET)
	var sprite_name : String = get_sprite_name()
	if not sprite_name.is_empty():
		# battle_bullet/Create_0.gml only sets depth, so image_speed keeps GameMaker's default 1
		# and multi-frame bullet sprites animate at their playback speed.
		var body : AnimatedSprite2D = BattleSprites.create(self, sprite_name)
		if body.sprite_frames != null and body.sprite_frames.get_frame_count(BattleSprites.DefaultAnimation) > 1:
			body.play()


## Called once per frame by Battle while a turn is running.
func step(_delta : float) -> void:
	if destroyed:
		return

	# Step_0.gml: place_meeting(x, y, battle_soul) -> Battle_CallSoulEventBulletCollision().
	if battle == null:
		return
	var soul : BattleSoul = battle.soul
	if soul != null and bullet_rect.intersects(soul.soul_rect):
		battle.call_soul_event_bullet_collision(self)


## Other_10.gml (Soul collision): the bullet hurts the soul through Battle.
func on_soul_collision() -> void:
	if battle != null:
		battle.call_soul_event_hurt()


## Other_11.gml (Turn end): instance_destroy().
func on_turn_end() -> void:
	if destroyed:
		return
	destroyed = true
	queue_free()
