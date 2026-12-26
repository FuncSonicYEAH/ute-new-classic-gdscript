class_name DemoRecording
extends RefCounted
## Timestamped input capture produced by DemoService, replacing the per-frame byte buffer that
## objects/demo_recorder/Destroy_0.gml wrote (buffer_u32 seed, buffer_u8 input count, input ids,
## buffer_u32 frame count, then one state byte per input per frame).

## Port of the buffer_u32 seed header field (random_get_seed after randomize).
var seed : int = 0

## Port of the recorded input id list header (document order). Values of the UtInput enum.
var inputs : Array[int] = []

## Recorded samples ordered by DemoFrame.time.
var frames : Array[DemoFrame] = []

## Port of the buffer_u32 frame count header field.
var frame_count : int:
	get:
		return frames.size()

## Time of the last sample in seconds (0 for an empty capture).
var duration : float:
	get:
		return 0.0 if frames.is_empty() else frames[frames.size() - 1].time


func _init(p_seed : int = 0, p_inputs : Array[int] = [], p_frames : Array[DemoFrame] = []) -> void:
	seed = p_seed
	inputs = p_inputs
	frames = p_frames
