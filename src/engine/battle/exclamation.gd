class_name Exclamation
extends Node2D
## Port of objects/exclamation (Create_0, Step_0): the "!" marker shown before a battle.

## Reference time (60 frames).
var time : float = BattleTime.from_frames(60.0)


func _ready() -> void:
	# Create_0.gml: depth=-1600, image_speed=0.
	z_index = 1600
	BattleSprites.create(self, "spr_exclamation")
	BattleSprites.set_frame(get_node_or_null("Sprite") as AnimatedSprite2D, 0)


func _process(delta : float) -> void:
	time -= delta
	if time <= 0.0:
		queue_free()
