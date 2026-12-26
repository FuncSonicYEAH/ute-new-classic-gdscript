class_name ClosedCaptions
extends Node2D
## Port of objects/closed_captions (Create_0, Step_0, Draw_64, Other_3): a subtitle bar that queues
## typewriter lines, grows upward, fades the whole panel in/out and draws the reference's four
## corner sprites plus pixel fills (reference DEPTH_UI.PANEL).

## Reference DEPTH_UI.PANEL.
const Depth : int = -100

## Seconds the panel fade takes at 60 fps (reference 10 frames).
const FadeSeconds : float = 10.0 / 60.0

## Seconds a caption waits before it fades out (reference 10 frames).
const DestroySeconds : float = 10.0 / 60.0

var _entries : Array[EntryRow] = []
var _destroying : Array[DestroyEntry] = []
var _pending : Array = []  # entries: [text : String, duration : float]

var _up_previous : float = 20.0
var _showed : bool = false

## Number of active lines (reference _list_inst; fading lines live in the destroy list).
var entry_count : int:
	get:
		return _entries.size()

## Number of faded lines waiting for their 10-frame destroy timer.
var fading_count : int:
	get:
		return _destroying.size()

## True while the panel is faded in (reference <c>_showed</c>).
var showing : bool:
	get:
		return _showed

var x : float = 320.0
var y : float = 400.0
var up : float = 20.0
var down : float = 0.0
var left : float = 250.0
var right : float = 250.0
var color : Color = Color.BLACK
var alpha : float = 0.0
var alpha_base : float = 0.6


func _init() -> void:
	z_index = -Depth


## Queue one line; duration is in seconds (reference frame count / 60).
## scripts/CC_Add/CC_Add.gml only enqueues text + duration; the text_typer instance is created
## at the start of the next Step_0 (see the _pending draining in _process).
func queue(text : String, duration : float) -> void:
	_pending.append([text, duration])


## Step_0.gml: first block - pop every queued caption and spawn its text_typer.
func _spawn_queued() -> void:
	while not _pending.is_empty():
		var item : Array = _pending.pop_front()
		var caption_text : String = item[0]
		var duration : float = item[1]
		# Step_0.gml: {instant true}{alpha 1}{gui true}{scale 2}{depth TEXT} + text + "&".
		var typer : TextTyper = TextTyper.new()
		typer.name = "Caption"
		typer.instant = true
		typer.scale_x = 2.0
		typer.scale_y = 2.0
		typer.override_alpha_enabled = true
		typer.override_alpha = 0.0
		typer.text_value = "{instant true}{alpha 1}{gui true}{scale 2}{depth %d}%s&" % [int(DepthUi.Text), caption_text]

		add_child(typer)
		# Step_0.gml: Anim_Destroy(inst,"override_alpha"); Anim_Create(inst,"override_alpha",0,0,0,1,10,5) -> linear, 10 frames, 5-frame delay.
		var anim : AnimService = _anim()
		if anim != null:
			anim.destroy(typer, "override_alpha")
			anim.tween(typer, "override_alpha", AnimTween.Linear, AnimEase.In, 0.0, 1.0, FadeSeconds, 5.0 / 60.0)

		_entries.append(EntryRow.new(typer, duration))


## Port of scripts/CC_Add: queue a caption for frames frames (the reference default is 60 frames =
## one second) and return true. CC_Add wrote into the object's queues with <c>with(closed_captions)</c>;
## the panel is passed in here instead.
func add(text : String, frames : float = 60.0) -> bool:
	queue(text, frames / GameConstants.FramesPerSecond)
	return true


## Other_3.gml + clear(): drop every caption and hide the panel again.
func clear() -> void:
	for entry : EntryRow in _entries:
		if entry.typer.is_inside_tree():
			entry.typer.queue_free()

	for entry : DestroyEntry in _destroying:
		if entry.typer.is_inside_tree():
			entry.typer.queue_free()

	_destroying.clear()
	_entries.clear()
	_pending.clear()
	_showed = false
	alpha = 0.0
	up = _up_previous
	queue_redraw()


static func _anim() -> AnimService:
	if GameBootstrap.instance != null:
		return GameBootstrap.instance.anim
	return null


func _process(delta : float) -> void:
	# Step_0.gml lines 1-17: queued captions become text_typer instances at the start of the step,
	# then the same step's timing block below already counts them down.
	_spawn_queued()

	# Step_0.gml lines 19-30: every active caption's remaining time ticks down.
	for entry : EntryRow in _entries:
		if entry.remaining > 0.0:
			entry.remaining -= delta
			if entry.remaining < 0.0:
				entry.remaining = 0.0

	# Step_0.gml lines 32-49: head-of-line blocking. Only the leading captions whose time is up
	# leave the active list (and start their fade/destroy timer); the first one still waiting
	# stops the loop, so a shorter caption queued later never fades before the ones ahead of it.
	while not _entries.is_empty() and _entries[0].remaining <= 0.0:
		var head : EntryRow = _entries[0]
		_entries.remove_at(0)

		# Fades the typer linearly over 10 frames and is destroyed 10 frames later.
		# Step_0.gml: Anim_Destroy(id,"override_alpha") first, so an in-flight fade-in never finishes after this fade-out.
		_destroying.append(DestroyEntry.new(head.typer, DestroySeconds))
		var anim : AnimService = _anim()
		if anim != null:
			anim.destroy(head.typer, "override_alpha")
			anim.tween(head.typer, "override_alpha", AnimTween.Linear, AnimEase.In, 1.0, -1.0, FadeSeconds)

	# Step_0.gml lines 96-113: the destroy list.
	for i : int in range(_destroying.size() - 1, -1, -1):
		var entry : DestroyEntry = _destroying[i]
		if entry.destroy_in > 0.0:
			# Step_0.gml: if(time<=0){ destroy } else { time -= 1 } -- a caption inserted this
			# frame with time 10 is only destroyed once the timer has already reached 0 on
			# entry to a later frame (10 further frames after insertion).
			entry.destroy_in -= delta
			if entry.destroy_in < 1e-6:
				entry.destroy_in = 0.0
			continue

		if entry.typer.is_inside_tree():
			entry.typer.queue_free()

		_destroying.remove_at(i)

	# Step_0.gml checks _showed against the active list every frame (the alpha tween itself is linear).
	_refresh_alpha()
	_layout()
	queue_redraw()


## Step_0.gml's "process caption height/position" block.
func _layout() -> void:
	var height : float = 0.0
	for entry : EntryRow in _entries:
		height += entry.typer.text_height

	if absf(height - _up_previous) > 0.01:
		var delay : float = 10.0 / 60.0 if height < _up_previous else 0.0
		# Step_0.gml: Anim_Destroy(id,"_up") before Anim_Create, otherwise a stale growth/shrink tween
		# keeps writing up after the newer one has finished.
		var anim : AnimService = _anim()
		if anim != null:
			anim.destroy(self, "up")
			anim.tween(self, "up", AnimTween.Cubic, AnimEase.Out, up, height - up, FadeSeconds, delay)
		_up_previous = height

	var up_show : float = minf(up, height)
	var yy : float = y - up_show

	var live : int = _entries.size()
	var index : int = 0
	for entry : EntryRow in _entries:
		entry.typer.position = Vector2(
			x - left,
			y - entry.typer.text_height if index == live - 1 else yy)
		yy += entry.typer.text_height
		index += 1


## Step_0.gml's "_showed" alpha transitions (10 frames in, 10 frames out after 5).
func _refresh_alpha() -> void:
	var any : bool = not _entries.is_empty()
	var anim : AnimService = _anim()

	if not _showed and any:
		_showed = true
		# Step_0.gml: Anim_Destroy(id,"_alpha") then Anim_Create from the constant 0 to 1.
		if anim != null:
			anim.destroy(self, "alpha")
			anim.tween(self, "alpha", AnimTween.Linear, AnimEase.In, 0.0, 1.0, FadeSeconds)
	elif _showed and not any:
		_showed = false
		# Step_0.gml: Anim_Destroy(id,"_alpha") then Anim_Create from 1 to 0 after a 5-frame delay.
		if anim != null:
			anim.destroy(self, "alpha")
			anim.tween(self, "alpha", AnimTween.Linear, AnimEase.In, 1.0, -1.0, FadeSeconds, 5.0 / 60.0)


## Draw_64.gml: four mirrored corners plus five pixel fills.
func _draw() -> void:
	var corner : Texture2D = _frame_texture("spr_closed_captions_corner")
	var pixel : Texture2D = _frame_texture("spr_pixel")
	if corner == null or pixel == null:
		# Fallback: a plain rectangle keeps the bar visible if the sprites are missing.
		var rect : Rect2 = Rect2(x - left, y - up, left + right, up + down)
		draw_rect(rect, Color(color.r, color.g, color.b, alpha_base * clampf(alpha, 0.0, 1.0)), true)
		return

	var w : float = corner.get_width()
	var h : float = corner.get_height()
	var tint : Color = color
	tint.a = alpha_base * clampf(alpha, 0.0, 1.0)

	_draw_sprite(corner, Vector2(x - left - w, y - up - h), Vector2(1.0, 1.0), tint)
	_draw_sprite(corner, Vector2(x - left - w, y + down + h), Vector2(1.0, -1.0), tint)
	_draw_sprite(corner, Vector2(x + right + w, y - up - h), Vector2(-1.0, 1.0), tint)
	_draw_sprite(corner, Vector2(x + right + w, y + down + h), Vector2(-1.0, -1.0), tint)

	_draw_pixels(pixel, Rect2(x - left - w, y - up, w, up + down), tint)
	_draw_pixels(pixel, Rect2(x + right, y - up, w, up + down), tint)
	_draw_pixels(pixel, Rect2(x - left, y - up - h, left + right, h), tint)
	_draw_pixels(pixel, Rect2(x - left, y + down, left + right, h), tint)
	_draw_pixels(pixel, Rect2(x - left, y - up, left + right, up + down), tint)


func _draw_sprite(texture : Texture2D, pos : Vector2, sprite_scale : Vector2, tint : Color) -> void:
	draw_set_transform(pos, 0.0, sprite_scale)
	draw_texture(texture, Vector2.ZERO, tint)
	draw_set_transform(Vector2.ZERO)


func _draw_pixels(pixel : Texture2D, rect : Rect2, tint : Color) -> void:
	draw_texture_rect(pixel, rect, false, tint)


## Active caption line (C# nested class Entry): its typer and remaining seconds.
class EntryRow:
	extends RefCounted
	var typer : TextTyper = null
	var remaining : float = 0.0

	func _init(p_typer : TextTyper = null, p_remaining : float = 0.0) -> void:
		typer = p_typer
		remaining = p_remaining


## Faded caption waiting for its destroy timer (C# nested class DestroyEntry).
class DestroyEntry:
	extends RefCounted
	var typer : TextTyper = null
	var destroy_in : float = 0.0

	func _init(p_typer : TextTyper = null, p_destroy_in : float = 0.0) -> void:
		typer = p_typer
		destroy_in = p_destroy_in


## One frame of a sprite as a texture (battle BattleSprites.frame_texture helper, using SpriteLibrary).
static func _frame_texture(sprite_name : String, frame : int = 0) -> Texture2D:
	var frames : SpriteFrames = SpriteLibrary.frames(sprite_name)
	if frames == null or not frames.has_animation("default"):
		return null

	var count : int = frames.get_frame_count("default")
	if count <= 0:
		return null

	return frames.get_frame_texture("default", clampi(frame, 0, count - 1))
