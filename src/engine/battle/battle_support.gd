class_name BattleTime
extends RefCounted
## Time helpers for the battle port. The reference is a 60 fps GameMaker project; every frame count
## in scripts/Battle_* and objects/battle* is converted to seconds here.

## GameMaker room speed (GameConstants.FramesPerSecond).
const FramesPerSecond : float = GameConstants.FramesPerSecond


## Converts a reference frame count to seconds (60 frames == 1 s).
static func from_frames(frames: float) -> float:
	return frames / FramesPerSecond


## Converts seconds back to the reference frame count (used by tween speed maths).
static func to_frames(seconds: float) -> float:
	return seconds * FramesPerSecond
