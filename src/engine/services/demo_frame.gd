class_name DemoFrame
extends RefCounted
## One recorded sample: the states of every tracked input at <c>time</c>. GameMaker stored
## one such row per rendered step with an fps byte; the port stores the time in seconds instead and
## keeps the fps byte for the debug overlay.

## Seconds since the recording started.
var time : float = 0.0

## Port of the buffer_u8 fps byte written by demo_recorder Step_1.
var fps : int = 0

## Port of the per-input state bytes, in DemoRecording.inputs order (values of the UtInputState enum).
var states : Array[int] = []


func _init(p_time : float = 0.0, p_fps : int = 0, p_states : Array[int] = []) -> void:
	time = p_time
	fps = p_fps
	states = p_states
