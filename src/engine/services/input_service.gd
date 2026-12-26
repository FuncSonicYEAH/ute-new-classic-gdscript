class_name InputService
extends GameService
## Port of GMU_Input (reference scripts/Input_*). Each input is an ordered list of device bindings,
## as built by Input_Bind at boot (objects/world/Other_2.gml). Input_GetState walks that list in
## order and lets the last binding that is active decide the state, so two keys bound to the same
## input do not merge into one "any pressed" edge the way a Godot InputMap action would.
##
## To reproduce that per-binding walk on top of Godot's per-action edge tracking, every binding is
## mirrored into a hidden single-event action ("__ut_<serial>_<action>_<n>"); the base action keeps
## all of its events in sync for callers that still query InputMap directly.

const ActionNames : Dictionary = {
	UtInput.Up: "up",
	UtInput.Down: "down",
	UtInput.Left: "left",
	UtInput.Right: "right",
	UtInput.Confirm: "confirm",
	UtInput.Cancel: "cancel",
	UtInput.Menu: "menu",
}

## Binding order of the boot bindings in objects/world/Other_2.gml (Enter before Z, Shift before
## X, Ctrl before C). project.godot lists the same keys in the opposite order, so the events are
## re-ordered through this table when the per-binding actions are built.
const ReferenceKeyOrder : Dictionary = {
	UtInput.Confirm: [KEY_ENTER, KEY_Z],
	UtInput.Cancel: [KEY_SHIFT, KEY_X],
	UtInput.Menu: [KEY_CTRL, KEY_C],
	UtInput.Up: [KEY_UP],
	UtInput.Down: [KEY_DOWN],
	UtInput.Left: [KEY_LEFT],
	UtInput.Right: [KEY_RIGHT],
}

static var _service_serial : int = 0

var _serial : int = 0
var _sub_counter : int = 0
var _state_override : Dictionary = {}  # int (UtInput) -> int (UtInputState)

## Bindings added at runtime through bind(), in reference argument order.
## Each entry: {"input": int, "type": int, "device": int, "button": int}.
var _bindings : Array[Dictionary] = []

## The events each action had before any runtime unbind(), restored by reset().
var _default_events : Dictionary = {}  # int (UtInput) -> Array[InputEvent]

## Hidden single-event actions mirroring each binding, in reference binding order.
var _sub_actions : Dictionary = {}  # int (UtInput) -> Array[String]


func _init() -> void:
	_service_serial += 1
	_serial = _service_serial


func init() -> void:
	for input : Variant in ActionNames.keys():
		var action : String = ActionNames[input]
		if not InputMap.has_action(action):
			push_warning("InputService: action '%s' is missing from the InputMap" % action)
			continue

		# project.godot carries the bindings that world/Other_2.gml performs at boot (Z/Enter,
		# X/Shift, C/Ctrl, arrows); snapshot them so a runtime unbind can be undone by reset().
		_default_events[input] = InputMap.action_get_events(action).duplicate()
		_rebuild_sub_actions(int(input))


func reset() -> void:
	_state_override.clear()

	# Restore the project.godot bindings a test or a demo may have cleared with unbind().
	for input : Variant in _default_events.keys():
		if not ActionNames.has(input):
			continue
		var action : String = ActionNames[input]
		if not InputMap.has_action(action):
			continue

		InputMap.action_erase_events(action)
		for event : InputEvent in _default_events[input]:
			InputMap.action_add_event(action, event)

	for input : Variant in ActionNames.keys():
		_rebuild_sub_actions(int(input))

	_bindings.clear()


## Port of Input_GetState: HELD / PRESSED / RELEASED / NULL for one identifier.
func get_state(input : int) -> int:
	if _state_override.has(input):
		return int(_state_override[input])
	if not _sub_actions.has(input) or (_sub_actions[input] as Array).is_empty():
		return UtInputState.Null

	# Reference walk: for each binding held sets HELD, pressed overrides with PRESSED, released
	# overrides with RELEASED; later bindings overwrite whatever earlier ones decided.
	var result : int = UtInputState.Null
	for action : String in _sub_actions[input]:
		if Input.is_action_just_released(action):
			result = UtInputState.Released
		elif Input.is_action_just_pressed(action):
			result = UtInputState.Pressed
		elif Input.is_action_pressed(action):
			result = UtInputState.Held

	return result


## Port of Input_IsHeld (held or pressed in this frame).
func is_held(input : int) -> bool:
	var state : int = get_state(input)
	return state == UtInputState.Held or state == UtInputState.Pressed


func is_pressed(input : int) -> bool:
	return get_state(input) == UtInputState.Pressed


func is_released(input : int) -> bool:
	return get_state(input) == UtInputState.Released


## Port of Input_Bind(input, type, device, button) in scripts/Input_Bind: appends one device
## binding to an input. The reference keeps an ordered list per input; here the base InputMap
## event array mirrors it and a hidden single-event action tracks this binding's edge by itself.
func bind_input(input : int, type : int, device : int, button : int) -> bool:
	if not ActionNames.has(input) or not InputMap.has_action(ActionNames[input]):
		return false
	var action : String = ActionNames[input]

	var event : InputEvent = null
	match type:
		UtInputType.Keyboard:
			var key : InputEventKey = InputEventKey.new()
			key.keycode = button as Key
			key.device = device
			event = key
		UtInputType.Gamepad:
			var pad : InputEventJoypadButton = InputEventJoypadButton.new()
			pad.button_index = button as JoyButton
			pad.device = device
			event = pad
		UtInputType.Mouse:
			var mouse : InputEventMouseButton = InputEventMouseButton.new()
			mouse.button_index = button as MouseButton
			mouse.device = device
			event = mouse
		_:
			return false

	InputMap.action_add_event(action, event.duplicate())
	if not _sub_actions.has(input):
		_sub_actions[input] = [] as Array[String]

	(_sub_actions[input] as Array).append(_create_sub_action(action, event))
	_bindings.append({"input": input, "type": type, "device": device, "button": button})
	return true


## Port of Input_Unbind(input) in scripts/Input_Unbind: drops every device binding an input has.
## Returns false when the action did not exist, exactly like the reference's ds_map_exists check.
func unbind(input : int) -> bool:
	if not ActionNames.has(input) or not InputMap.has_action(ActionNames[input]):
		return false
	var action : String = ActionNames[input]

	var had_bindings : bool = InputMap.action_get_events(action).size() > 0
	if not had_bindings:
		for binding : Dictionary in _bindings:
			if int(binding["input"]) == input:
				had_bindings = true
				break
	InputMap.action_erase_events(action)
	_clear_sub_actions(input)
	for i : int in range(_bindings.size() - 1, -1, -1):
		if int(_bindings[i]["input"]) == input:
			_bindings.remove_at(i)
	return had_bindings


## Runtime bindings recorded for one input, in reference argument order.
## Each entry: {"type": int, "device": int, "button": int}.
func get_bindings(input : int) -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	for binding : Dictionary in _bindings:
		if int(binding["input"]) == input:
			result.append({"type": binding["type"], "device": binding["device"], "button": binding["button"]})

	return result


## All live bindings of an input (defaults plus runtime ones), in reference binding order.
## Each entry: {"type": int, "device": int, "button": int}.
func get_ordered_bindings(input : int) -> Array[Dictionary]:
	var result : Array[Dictionary] = []
	if not ActionNames.has(input) or not InputMap.has_action(ActionNames[input]):
		return result

	var list : Array = _sub_actions.get(input, [])
	for sub : String in list:
		var events : Array[InputEvent] = InputMap.action_get_events(sub)
		if events.is_empty():
			continue

		var event : InputEvent = events[0]
		if event is InputEventKey:
			result.append({"type": UtInputType.Keyboard, "device": 0, "button": int((event as InputEventKey).keycode)})
		elif event is InputEventJoypadButton:
			var pad : InputEventJoypadButton = event as InputEventJoypadButton
			result.append({"type": UtInputType.Gamepad, "device": pad.device, "button": int(pad.button_index)})
		elif event is InputEventMouseButton:
			var mouse : InputEventMouseButton = event as InputEventMouseButton
			result.append({"type": UtInputType.Mouse, "device": mouse.device, "button": int(mouse.button_index)})

	return result


## Number of live device events for an input, including the project.godot defaults.
func get_binding_count(input : int) -> int:
	if ActionNames.has(input) and InputMap.has_action(ActionNames[input]):
		return InputMap.action_get_events(ActionNames[input]).size()
	return 0


## Port of Input_SetStateOverride, used by demo playback.
func set_state_override(input : int, state : int) -> void:
	_state_override[input] = state


func remove_state_override(input : int) -> void:
	_state_override.erase(input)


func _rebuild_sub_actions(input : int) -> void:
	_clear_sub_actions(input)
	if not ActionNames.has(input) or not InputMap.has_action(ActionNames[input]):
		return
	var action : String = ActionNames[input]

	var list : Array[String] = []
	for event : InputEvent in _order_events(input, InputMap.action_get_events(action)):
		list.append(_create_sub_action(action, event))
	_sub_actions[input] = list


func _create_sub_action(action : String, event : InputEvent) -> String:
	var action_name : String = "__ut_%d_%s_%d" % [_serial, action, _sub_counter]
	_sub_counter += 1
	if InputMap.has_action(action_name):
		InputMap.erase_action(action_name)
	InputMap.add_action(action_name)
	InputMap.action_add_event(action_name, event.duplicate())
	return action_name


func _clear_sub_actions(input : int) -> void:
	if not _sub_actions.has(input):
		return

	var list : Array = _sub_actions[input]
	for action_name : String in list:
		if InputMap.has_action(action_name):
			InputMap.erase_action(action_name)

	list.clear()


static func _order_events(input : int, events : Array[InputEvent]) -> Array[InputEvent]:
	var ordered : Array[InputEvent] = []
	if ReferenceKeyOrder.has(input):
		var keys : Array = ReferenceKeyOrder[input]
		for key : Key in keys:
			for event : InputEvent in events:
				var keyboard : InputEventKey = event as InputEventKey
				if keyboard != null and (keyboard.keycode == key or keyboard.physical_keycode == key) \
						and not ordered.has(event):
					ordered.append(event)

	for event : InputEvent in events:
		if not ordered.has(event):
			ordered.append(event)

	return ordered
