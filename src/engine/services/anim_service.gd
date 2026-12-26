class_name AnimService
extends GameService
## Port of GMU_Anim v3.0.0: reference <c>scripts/Anim_Init</c>, <c>Anim_Create</c>, <c>Anim_Destroy</c>,
## <c>Anim_Step</c>, <c>Anim_GetValue</c>, <c>Anim_IsExists</c> and <c>Anim_Uninit</c>.
## Tweens one numeric member (property or field) of an object over time.
##
## Callers pass durations and delays in SECONDS (a reference duration of 90 frames becomes 1.5 s);
## tween() rounds them to whole frames once, and step() advances the stored frame counters by
## <c>delta * 60</c>. The stepping rule is the reference one: a tween with DURATION = D advances
## TIME on D frames (writing the interpolated value, the endpoint on the D-th frame) and is only written
## with <c>START+CHANGE</c> and removed on the following frame, so it lives D + 1 steps; a delay of Y frames
## is counted down on Y frames before the first advance (first advance on step Y + 1).
##
## Reference <c>variable_instance_exists</c>/<c>variable_instance_set</c> are replaced by GDScript
## Object.get() / Object.set() on the member name. Members that already exist on the object can be
## tweened; the numeric member may be a script variable (including a private <c>_foo</c>) or a Godot
## built-in property (e.g. a CanvasItem's <c>modulate</c>, though built-in float properties are rare).
## A member that does not exist is rejected at tween() time (C# resolved it by reflection).
## The name passed as <c>property</c> must be the GDScript member name as it exists on the target
## (snake_case; C# call sites that passed "AimX"/"BarHp"/"_confirmNameX"/"OverrideAlpha" use the
## GDScript names "aim_x"/"bar_hp"/"_confirm_name_x"/"override_alpha").

## Number of tweens currently running (addition over the reference, used by tests and tooling).
var active_tween_count : int:
	get:
		return _tweens.size()

## Port of the <c>global._gmu_anim_list</c> order: tweens are stepped in creation order, exactly like
## <c>ds_list_add</c> in <c>scripts/Anim_Create/Anim_Create.gml:47</c>. No de-duplication is performed, so two
## tweens on the same (target, member) both write every frame - behaviour the battle board relies upon.
var _tweens : Array[TweenEntry] = []

## Port of <c>global._gmu_anim_id</c> (<c>scripts/Anim_Init/Anim_Init.gml:6</c>): starts at -10 and decrements
## per created tween, so every returned id is &lt;= -10.
var _next_id : int = -10

## Target/member pairs whose setter already failed once, so the warning is not repeated every frame.
static var _warned_write_failures : Dictionary = {}


## Port of scripts/Anim_Init/Anim_Init.gml (creates the tween containers and resets the id counter).
func init() -> void:
	reset()


## Port of scripts/Anim_Init/Anim_Init.gml (<c>global._gmu_anim_list</c>, <c>global._gmu_anim_data</c> and
## <c>global._gmu_anim_id</c> are recreated). Running tweens are dropped without writing their end value,
## exactly like the reference.
func reset() -> void:
	_tweens.clear()
	_next_id = -10


## Port of scripts/Anim_Uninit/Anim_Uninit.gml (destroys the tween list and every tween map).
func uninit() -> void:
	reset()


## Port of scripts/Anim_Create/Anim_Create.gml: creates one tween per call and returns its id in a one-element
## array (the reference returned an array of ids because it looped over every instance of the target object;
## the port has no instance enumeration, so callers that used to affect "all instances of obj_x" must loop).
## Returns an empty array when duration is negative (reference <c>if (DURATION &gt;= 0)</c>)
## or when the target/member cannot be written (the reference returned -1 silently; here a warning is logged).
## target: object owning the member; a Godot node, a service or a plain RefCounted script object.
## property: GDScript member name to write, e.g. <c>"aim_x"</c> or <c>"_confirm_name_x"</c>.
## tween: easing family (reference <c>ANIM_TWEEN</c>). ease: easing direction (reference <c>ANIM_EASE</c>).
## start: value at t=0; nothing is written until the first step(). change: delta applied over the duration;
## the completion value is exactly start+change. duration: seconds; 0 completes on the next step, negative
## creates nothing. delay: seconds to wait before the first advance (reference frame count / 60).
## arg0: reference <c>ARG_0</c>: Back overshoot (default 1.70158) or Elastic amplitude.
## arg1: reference <c>ARG_1</c>: Elastic period (0 = 0.3 x duration).
func tween(target : Object, property : String, tween_type : int, ease : int,
		start : float, change : float, duration : float, delay : float = 0.0, arg0 : float = 0.0, arg1 : float = 0.0) -> Array[int]:
	# scripts/Anim_Create/Anim_Create.gml:35 - the entire body is wrapped in if(DURATION>=0).
	if duration < 0.0:
		return []

	if property.is_empty():
		push_warning("AnimService.tween: property name is empty")
		return []

	# scripts/Anim_Create/Anim_Create.gml:36 - instance_exists(TARGET).
	if target == null:
		push_warning("AnimService.tween: target is null ('%s')" % property)
		return []

	if not is_instance_valid(target):
		push_warning("AnimService.tween: target has been freed ('%s')" % property)
		return []

	# scripts/Anim_Create/Anim_Create.gml:44 - variable_instance_exists(inst_find, VAR_NAME).
	# A property must be readable and settable; Object.set() fails silently for an unknown member,
	# so probe it here (twice with a no-op write of its own value is avoided: only the existence is
	# checked; a non-numeric or read-only member fails on the first write and drops the tween).
	if not _has_writable_member(target, property):
		push_warning("AnimService.tween: '%s.%s' is not a writable numeric member" % [_type_name(target), property])
		return []

	# Reference DURATION / DELAY are whole frame counts. Store frames, not seconds, so the stepping
	# rule (TIME += 1 per step, extra finishing step when TIME reaches DURATION) holds exactly.
	var fps : float = GameConstants.FramesPerSecond
	var entry : TweenEntry = TweenEntry.new()
	entry.id = _next_id
	_next_id -= 1
	entry.target = target
	entry.var_name = property
	entry.tween_type = tween_type
	entry.ease = ease
	entry.start = start
	entry.change = change
	entry.duration = round(duration * fps)
	entry.delay = round(delay * fps)
	entry.arg0 = arg0
	entry.arg1 = arg1
	entry.time = 0.0
	_tweens.append(entry)
	return [entry.id]


## Port of scripts/Anim_Destroy/Anim_Destroy.gml: removes matching tweens and reports whether anything was
## removed. With skip the reference writes <c>START+CHANGE</c> (finish instantly) before removal.
## target may be a tween id (&lt;= -10, passed as int), a Script (the GDScript stand-in for the reference's
## <c>object_index</c> comparison: matches targets that are instances of that script) or the tweened
## instance itself. property: member name filter; empty means every member of the target.
func destroy(target : Variant, property : String = "", skip : bool = false) -> bool:
	# scripts/Anim_Destroy/Anim_Destroy.gml:17 - if(TARGET<=-10) resolves the argument as a tween id.
	if typeof(target) == TYPE_INT and int(target) <= -10:
		return _destroy_by_id(int(target), property, skip)
	if target == null:
		return false

	var removed : bool = false
	for i : int in range(_tweens.size()):
		if i >= _tweens.size():
			break
		var entry : TweenEntry = _tweens[i]

		# scripts/Anim_Destroy/Anim_Destroy.gml:38/63 - dead targets are skipped and left for Anim_Step.
		if not _is_target_alive(entry.target):
			continue
		if not _matches_target(entry, target):
			continue
		if not _matches_property(entry, property):
			continue

		if skip:
			_try_write(entry, entry.start + entry.change)
		_tweens.remove_at(i)
		i -= 1
		removed = true

	return removed


## Port of scripts/Anim_IsExists/Anim_IsExists.gml: true when a tween exists for the target (and member, when
## property is given). Accepts the same id / Script / instance forms as destroy().
func exists(target : Variant, property : String = "") -> bool:
	# scripts/Anim_IsExists/Anim_IsExists.gml:12 - id form.
	if typeof(target) == TYPE_INT and int(target) <= -10:
		var id : int = int(target)
		for entry : TweenEntry in _tweens:
			if entry.id == id and _matches_property(entry, property):
				return true
		return false

	if target == null:
		return false

	for entry : TweenEntry in _tweens:
		# scripts/Anim_IsExists/Anim_IsExists.gml:24 - instance_exists(map.TARGET).
		if not _is_target_alive(entry.target):
			continue
		if not _matches_target(entry, target):
			continue
		if _matches_property(entry, property):
			return true

	return false


## Port of scripts/Anim_Step/Anim_Step.gml: advances every tween in creation order.
## A tween whose target disappeared is dropped; a tween still in its delay is only counted down
## (DELAY -= 1, clamped at 0); otherwise, while TIME &lt; DURATION, TIME += 1 and the interpolated value
## at TIME/DURATION is written; on the next step TIME == DURATION, so the exact <c>START+CHANGE</c> is
## written and the tween is removed. One step is <c>delta * 60</c> frames, so a tween lives for
## DURATION + 1 steps after its delay, exactly like the reference.
func step(delta : float) -> void:
	if delta <= 0.0 or is_nan(delta) or is_inf(delta):
		return

	var frames : float = delta * GameConstants.FramesPerSecond
	var i : int = 0
	while i < _tweens.size():
		var entry : TweenEntry = _tweens[i]

		# scripts/Anim_Step/Anim_Step.gml:6 - instance_exists(map.TARGET) || TARGET==global.
		if not _is_target_alive(entry.target):
			_tweens.remove_at(i)
			continue

		# scripts/Anim_Step/Anim_Step.gml:28-30 - else { DELAY -= 1; }: the delay is consumed before any
		# TIME advance, and the first advance happens on the step after DELAY reached 0.
		if entry.delay > 0.0:
			entry.delay -= frames
			if entry.delay < 0.0:
				entry.delay = 0.0
			i += 1
			continue

		# scripts/Anim_Step/Anim_Step.gml:8-27 - if(TIME < DURATION){ TIME += 1; write interpolated value; }
		# else { START+CHANGE; destroy }. The else branch runs on the step AFTER TIME reached DURATION,
		# which is why the reference tween lives one frame longer than its duration.
		if entry.time < entry.duration:
			entry.time += frames
			if entry.time > entry.duration:
				entry.time = entry.duration
			var value : float = entry.start + entry.change * get_value(entry.tween_type, entry.ease,
				entry.time / entry.duration, entry.arg0, entry.arg1)

			# scripts/Anim_Step/Anim_Step.gml:11-15 - a failing write cannot be represented in GML; drop the
			# tween rather than throwing out of the frame.
			if not _try_write(entry, value):
				_tweens.remove_at(i)
				continue

			i += 1
			continue

		_try_write(entry, entry.start + entry.change)
		_tweens.remove_at(i)


## Port of scripts/Anim_GetValue/Anim_GetValue.gml: the eased fraction for a normalised time.
## The reference evaluates the Penner equations with <c>b=0, c=1, d=1</c> and returns
## <c>b + c*ease(t/d)</c>; that body is transcribed branch for branch, including its quirks:
## Linear ignores the ease, Expo IN_OUT assigns <c>r=b</c>/<c>r=b+c</c> and then overwrites them (so
## <c>get_value(Expo,InOut,0)</c> is 0.000488..., not 0), and Elastic IN_OUT tests <c>t==2</c> before
## <c>t-=1</c> but branches on <c>t&lt;1</c> after it, which makes the second branch unreachable and the
## curve explode in the second half (e.g. 12.2567 at t=0.75). Those reference results are preserved.
static func get_value(tween_type : int, ease : int, time : float, arg0 : float = 0.0, arg1 : float = 0.0) -> float:
	var r : float = 0.0
	var t : float = time
	var b : float = 0.0  # scripts/Anim_GetValue/Anim_GetValue.gml:21
	var c : float = 1.0
	var d : float = 1.0

	match tween_type:
		AnimTween.Linear:
			# scripts/Anim_GetValue/Anim_GetValue.gml:26-28 - EASE is ignored for Linear.
			r = t / d * c + b

		AnimTween.Sine:
			match ease:
				AnimEase.In:
					r = -c * cos(t / d * (PI / 2.0)) + c + b
				AnimEase.Out:
					r = c * sin(t / d * (PI / 2.0)) + b
				AnimEase.InOut:
					r = -c / 2.0 * (cos(PI * t / d) - 1.0) + b

		AnimTween.Quad:
			match ease:
				AnimEase.In:
					t /= d
					r = c * t * t + b
				AnimEase.Out:
					r = -c * t * (t - 2.0) + b
				AnimEase.InOut:
					t /= d / 2.0
					if t < 1.0:
						r = c / 2.0 * t * t + b
					else:
						t -= 1.0  # (--t) in the reference
						r = -c / 2.0 * (t * (t - 2.0) - 1.0) + b

		AnimTween.Cubic:
			match ease:
				AnimEase.In:
					t /= d
					r = c * t * t * t + b
				AnimEase.Out:
					t = t / d - 1.0
					r = c * (t * t * t + 1.0) + b
				AnimEase.InOut:
					t /= d / 2.0
					if t < 1.0:
						r = c / 2.0 * t * t * t + b
					else:
						t -= 2.0
						r = c / 2.0 * (t * t * t + 2.0) + b

		AnimTween.Quart:
			match ease:
				AnimEase.In:
					t /= d
					r = c * t * t * t * t + b
				AnimEase.Out:
					t = t / d - 1.0
					r = -c * (t * t * t * t - 1.0) + b
				AnimEase.InOut:
					t /= d / 2.0
					if t < 1.0:
						r = c / 2.0 * t * t * t * t + b
					else:
						t -= 2.0
						r = -c / 2.0 * (t * t * t * t - 2.0) + b

		AnimTween.Quint:
			match ease:
				AnimEase.In:
					t /= d
					r = c * t * t * t * t * t + b
				AnimEase.Out:
					t = t / d - 1.0
					r = c * (t * t * t * t * t + 1.0) + b
				AnimEase.InOut:
					t /= d / 2.0
					if t < 1.0:
						r = c / 2.0 * t * t * t * t * t + b
					else:
						t -= 2.0
						r = c / 2.0 * (t * t * t * t * t + 2.0) + b

		AnimTween.Expo:
			match ease:
				AnimEase.In:
					if t == 0.0:
						r = b
					else:
						r = c * pow(2.0, 10.0 * (t / d - 1.0)) + b
				AnimEase.Out:
					if t == d:
						r = b + c
					else:
						r = c * (-pow(2.0, -10.0 * t / d) + 1.0) + b
				AnimEase.InOut:
					# scripts/Anim_GetValue/Anim_GetValue.gml:148-153 - both assignments are dead: the
					# reference does not break and immediately overwrites r below. Kept for fidelity.
					if t == 0.0:
						r = b
					if t == d:
						r = b + c
					t /= d / 2.0
					if t < 1.0:
						r = c / 2.0 * pow(2.0, 10.0 * (t - 1.0)) + b
					else:
						t -= 1.0  # (--t) in the reference
						r = c / 2.0 * (-pow(2.0, -10.0 * t) + 2.0) + b

		AnimTween.Circ:
			match ease:
				AnimEase.In:
					t /= d
					r = -c * (sqrt(1.0 - t * t) - 1.0) + b
				AnimEase.Out:
					t = t / d - 1.0
					r = c * sqrt(1.0 - t * t) + b
				AnimEase.InOut:
					t /= d / 2.0
					if t < 1.0:
						r = -c / 2.0 * (sqrt(1.0 - t * t) - 1.0) + b
					else:
						t -= 2.0
						r = c / 2.0 * (sqrt(1.0 - t * t) + 1.0) + b

		AnimTween.Back:
			# scripts/Anim_GetValue/Anim_GetValue.gml:187-191 - ARG_0 is the overshoot (default 1.70158).
			var s : float = arg0 if arg0 > 0.0 else 1.70158
			match ease:
				AnimEase.In:
					t /= d
					r = c * t * t * ((s + 1.0) * t - s) + b
				AnimEase.Out:
					t = t / d - 1.0
					r = c * (t * t * ((s + 1.0) * t + s) + 1.0) + b
				AnimEase.InOut:
					t /= d / 2.0
					s *= 1.525
					if t < 1.0:
						r = c / 2.0 * (t * t * ((s + 1.0) * t - s)) + b
					else:
						t -= 2.0
						r = c / 2.0 * (t * t * ((s + 1.0) * t + s) + 2.0) + b

		AnimTween.Elastic:
			# scripts/Anim_GetValue/Anim_GetValue.gml:215-216 - ARG_0 amplitude, ARG_1 period.
			var a : float = arg0
			var p : float = arg1
			match ease:
				AnimEase.In:
					if t == 0.0:
						r = b
					else:
						t /= d
						if t == 1.0:
							r = b + c
						else:
							if p == 0.0:
								p = d * 0.3
							var s : float
							if a == 0.0 or a < absf(c):
								a = c
								s = p / 4.0
							else:
								s = p / (2.0 * PI) * asin(c / a)
							t -= 1.0
							r = -(a * pow(2.0, 10.0 * t) * sin((t * d - s) * (2.0 * PI) / p)) + b
				AnimEase.Out:
					if t == 0.0:
						r = b
					else:
						t /= d
						if t == 1.0:
							r = b + c
						else:
							if p == 0.0:
								p = d * 0.3
							var s : float
							if a == 0.0 or a < absf(c):
								a = c
								s = p / 4.0
							else:
								s = p / (2.0 * PI) * asin(c / a)
							r = a * pow(2.0, -10.0 * t) * sin((t * d - s) * (2.0 * PI) / p) + c + b
				AnimEase.InOut:
					if t == 0.0:
						r = b
					else:
						t /= d / 2.0
						if t == 2.0:
							r = b + c
						else:
							if p == 0.0:
								p = d * (0.3 * 1.5)
							var s : float
							if a == 0.0 or a < absf(c):
								a = c
								s = p / 4.0
							else:
								s = p / (2.0 * PI) * asin(c / a)
							# The reference branches on t<1 AFTER t-=1 (scripts/Anim_GetValue/Anim_GetValue.gml:280),
							# which makes the else arm unreachable for a second-half time value. Kept verbatim.
							t -= 1.0
							if t < 1.0:
								r = -0.5 * (a * pow(2.0, 10.0 * t) * sin((t * d - s) * (2.0 * PI) / p)) + b
							else:
								r = a * pow(2.0, -10.0 * t) * sin((t * d - s) * (2.0 * PI) / p) * 0.5 + c + b

		AnimTween.Bounce:
			match ease:
				AnimEase.In:
					t = d - t
					t /= d
					if t < 1.0 / 2.75:
						r = c * (7.5625 * t * t)
					elif t < 2.0 / 2.75:
						t -= 1.5 / 2.75
						r = c * (7.5625 * t * t + 0.75)
					elif t < 2.5 / 2.75:
						t -= 2.25 / 2.75
						r = c * (7.5625 * t * t + 0.9375)
					else:
						t -= 2.625 / 2.75
						r = c * (7.5625 * t * t + 0.984375)
					r = c - r + b
				AnimEase.Out:
					t /= d
					if t < 1.0 / 2.75:
						r = c * (7.5625 * t * t) + b
					elif t < 2.0 / 2.75:
						t -= 1.5 / 2.75
						r = c * (7.5625 * t * t + 0.75) + b
					elif t < 2.5 / 2.75:
						t -= 2.25 / 2.75
						r = c * (7.5625 * t * t + 0.9375) + b
					else:
						t -= 2.625 / 2.75
						r = c * (7.5625 * t * t + 0.984375) + b
				AnimEase.InOut:
					var ease_in : bool
					if t < d / 2.0:
						t *= 2.0
						ease_in = true
					else:
						t *= 2.0
						t -= d
						ease_in = false
					t /= d
					if t < 1.0 / 2.75:
						r = c * (7.5625 * t * t)
					elif t < 2.0 / 2.75:
						t -= 1.5 / 2.75
						r = c * (7.5625 * t * t + 0.75)
					elif t < 2.5 / 2.75:
						t -= 2.25 / 2.75
						r = c * (7.5625 * t * t + 0.9375)
					else:
						t -= 2.625 / 2.75
						r = c * (7.5625 * t * t + 0.984375)
					if ease_in:
						r = r * 0.5 + b
					else:
						r = r * 0.5 + c * 0.5 + b

	return r


## True when the target is non-null and, for Godot objects, still alive (reference <c>instance_exists</c>).
static func _is_target_alive(target : Variant) -> bool:
	# A freed Object is no longer accepted by a typed Object parameter, so take Variant here.
	if target == null:
		return false
	if not (target is Object):
		return false
	return is_instance_valid(target)


## Reference comparison against a tween's target, including the <c>object_index</c> form (a Script).
static func _matches_target(entry : TweenEntry, target : Variant) -> bool:
	if target is Script:
		return entry.target != null and entry.target.get_script() == target
	return entry.target == target


## Reference <c>VAR_NAME=="" || map[VAR_NAME]==VAR_NAME</c> test shared by destroy and exists.
static func _matches_property(entry : TweenEntry, property : String) -> bool:
	return property.is_empty() or entry.var_name == property


## Port of scripts/Anim_Destroy/Anim_Destroy.gml:17-32 - the id form of the function.
func _destroy_by_id(id : int, property : String, skip : bool) -> bool:
	for i : int in range(_tweens.size()):
		var entry : TweenEntry = _tweens[i]
		if entry.id != id:
			continue
		if not _matches_property(entry, property):
			return false

		if skip:
			_try_write(entry, entry.start + entry.change)
		_tweens.remove_at(i)
		return true

	return false


## Port of the <c>variable_instance_set</c> call in scripts/Anim_Step/Anim_Step.gml:12/19.
## A failing setter must not break the frame, so it is reported once per member and the tween is dropped.
func _try_write(entry : TweenEntry, value : float) -> bool:
	var raw : Variant = entry.target
	if raw == null or not is_instance_valid(raw):
		return false
	var target : Object = raw

	var current : Variant = target.get(entry.var_name)
	if current == null:
		_warn_write_failure(target, entry.var_name, "member does not exist or is not numeric")
		return false

	# Numeric members only: a String/Object member cannot be tweened (reference variables were numbers).
	# Int and bool members are rounded half away from zero and clamped to the signed 32-bit range.
	match typeof(current):
		TYPE_INT:
			target.set(entry.var_name, int(round(clampf(value, -2147483648.0, 2147483647.0))))
		TYPE_BOOL:
			target.set(entry.var_name, value != 0.0)
		TYPE_FLOAT:
			target.set(entry.var_name, value)
		_:
			_warn_write_failure(target, entry.var_name, "member is not numeric")
			return false
	return true


static func _warn_write_failure(target : Object, var_name : String, reason : String) -> void:
	var key : String = _type_name(target) + "." + var_name
	if _warned_write_failures.has(key):
		return
	_warned_write_failures[key] = true
	push_warning("AnimService.step: writing '%s' failed: %s" % [key, reason])


static func _has_writable_member(target : Object, property : String) -> bool:
	# ClassDB properties (Godot built-ins) are known without a probe; script members are looked up
	# through the object's script. Both are checked with Object.get().
	if ClassDB.class_has_method(target.get_class(), "get_" + property):
		return true
	# Script variable or property: the object returns non-null for declared members (nil default is
	# indistinguishable from missing, so fall back to the script property list).
	var script : Script = target.get_script() as Script
	while script != null:
		for info : Dictionary in script.get_script_property_list():
			if String(info.get("name", "")) == property:
				return true
		script = script.get_base_script()
	return false


static func _type_name(target : Object) -> String:
	var script : Script = target.get_script() as Script
	if script != null and not script.get_global_name().is_empty():
		return String(script.get_global_name())
	return target.get_class()


## Port of the <c>ANIM_DATA</c> ds_map from scripts/Anim_Init/Anim_Init.gml:28-40. One entry per created tween,
## kept in creation order the way <c>global._gmu_anim_list</c> ordered them.
class TweenEntry:
	extends RefCounted
	## Reference tween id (the ds_map key, starting at -10).
	var id : int = 0
	## Reference <c>ANIM_DATA.TARGET</c>.
	var target : Object = null
	## Reference <c>ANIM_DATA.VAR_NAME</c> (a GDScript member name).
	var var_name : String = ""
	## Reference <c>ANIM_DATA.TWEEN</c>.
	var tween_type : int = 0
	## Reference <c>ANIM_DATA.EASE</c>.
	var ease : int = 0
	## Reference <c>ANIM_DATA.START</c>.
	var start : float = 0.0
	## Reference <c>ANIM_DATA.CHANGE</c>.
	var change : float = 0.0
	## Reference <c>ANIM_DATA.DURATION</c>, in frames (converted from seconds by the caller).
	var duration : float = 0.0
	## Reference <c>ANIM_DATA.DELAY</c>, in frames.
	var delay : float = 0.0
	## Reference <c>ANIM_DATA.ARG_0</c>.
	var arg0 : float = 0.0
	## Reference <c>ANIM_DATA.ARG_1</c>.
	var arg1 : float = 0.0
	## Reference <c>ANIM_DATA.TIME</c>, in frames.
	var time : float = 0.0
