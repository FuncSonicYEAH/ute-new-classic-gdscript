class_name BattleResultFlee
extends Node2D
## Port of objects/battle_result_flee (Create_0, Step_0, Alarm_0): the soul icon that flies off the
## left side of the screen after a successful flee.

## Reference movement speed: 1.5 px per frame at 60 fps.
const Speed : float = 1.5 * GameConstants.FramesPerSecond

## Reference alarm[0] = 20 frames: clears the dialog so the RESULT state ends the battle.
const AlarmSeconds : float = 20.0 / GameConstants.FramesPerSecond

## Reference Fader_Fade(-1, 1, 18) / BGM_SetVolume(5, 0, 18).
const FadeSeconds : float = 18.0 / GameConstants.FramesPerSecond

## Owning battle.
var battle : Battle = null

## True once the soul left the room (reference Other_0 fires once).
var ended : bool = false

var _alarm : float = -1.0


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.SOUL, image_speed=1/2, x=soul.x, y=soul.y, snd_flee.
	z_index = 900  # -(DEPTH_BATTLE.SOUL)
	var body : AnimatedSprite2D = BattleSprites.create(self, "spr_battle_menu_flee")
	if body.sprite_frames != null and body.sprite_frames.get_frame_count(BattleSprites.DefaultAnimation) > 1:
		body.play()
		body.speed_scale = 0.5  # image_speed = 1/2
	if battle != null and battle.soul != null:
		position = battle.soul.position
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.audio != null:
		boot.audio.play_sound("snd_flee")


func _process(delta : float) -> void:
	# Step_0.gml: x -= 1.5 per frame.
	position -= Vector2(Speed * delta, 0.0)

	# Other_0.gml (Outside Room): the event fires once the whole bounding box is outside the
	# room. spr_battle_menu_flee is 16 px (origin 8,8, bbox 0..15), so the right edge is at
	# x + 15 and the soul is fully out when x + 15 < 0 (not merely when its centre passes 0).
	if not ended and position.x + 15.0 < 0.0:
		ended = true
		_alarm = AlarmSeconds

		var boot : GameBootstrap = GameBootstrap.instance
		if boot != null:
			if battle != null and battle.fader != null and boot.anim != null:
				var fader : BattleFader = battle.fader
				boot.anim.tween(fader, "alpha", AnimTween.Linear, AnimEase.Out, fader.alpha, 1.0 - fader.alpha, FadeSeconds)
			if boot.audio != null:
				boot.audio.set_bgm_volume(5, 0.0, FadeSeconds)

	if _alarm < 0.0:
		return

	_alarm -= delta
	if _alarm > 0.0:
		return

	_alarm = -1.0
	if battle != null:
		battle.notify_flee_finished()
