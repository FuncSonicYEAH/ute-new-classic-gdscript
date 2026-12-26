class_name BattleMenuFightAnimKnife
extends Node2D
## Port of objects/battle_menu_fight_anim_knife (Create_0, Other_7): the 12 frame slash played on
## the enemy when the fight animation starts.

## Owning battle.
var battle : Battle = null

var _body : AnimatedSprite2D = null
var _frame : int = 0
var _elapsed : float = 0.0
var _speed : float = 10.0


func _ready() -> void:
	# Create_0.gml: depth=UI_HIGH, image_speed=1, position from the enemy centre, snd_slice.
	# The sprite advances at its own playbackSpeed (10 fps for the 6 frame slash: 0.6 s in
	# total); image_speed=1 is a multiplier on that speed, not "one frame per game frame".
	# Create_0.gml: depth=DEPTH_BATTLE.UI (the slash plays over the board, under the buttons).
	z_index = 300  # -(DEPTH_BATTLE.UI)
	_body = BattleSprites.create(self, "spr_battle_menu_fight_anim_knife")
	var playback : float = 0.0
	if _body != null and _body.sprite_frames != null:
		playback = _body.sprite_frames.get_animation_speed(BattleSprites.DefaultAnimation)
	_speed = playback if playback > 0.0 else 10.0
	BattleSprites.set_frame(_body, 0)
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.audio != null:
		boot.audio.play_sound("snd_slice")


func _process(delta : float) -> void:
	if _body == null or _body.sprite_frames == null:
		queue_free()
		return

	var count : int = _body.sprite_frames.get_frame_count(BattleSprites.DefaultAnimation)
	_elapsed += delta
	var frame : int = int(floor(_elapsed * _speed))

	# Other_7.gml: Animation End -> instance_destroy().
	if frame >= count:
		queue_free()
		return

	if frame != _frame:
		_frame = frame
		BattleSprites.set_frame(_body, _frame)
