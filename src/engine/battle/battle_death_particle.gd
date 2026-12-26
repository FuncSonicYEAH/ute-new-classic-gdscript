class_name BattleDeathParticle
extends Node2D
## Port of objects/battle_death_particle (Create_0, Alarm_0, Step_0, Draw_0): a scan line travels
## down the dying enemy's sprite, emits white pixel particles where it overlaps the sprite mask and
## leaves the part below the line visible until the dissolve finishes.


## One particle of the reference particle system (part_type_* settings of Alarm_0.gml).
class PixelParticle:
	var position : Vector2 = Vector2.ZERO
	var direction : Vector2 = Vector2.ZERO
	var speed : float = 0.0
	var life : float = 0.0
	var max_life : float = 0.0


## Owning battle.
var battle : Battle = null

## Sprite of the dying enemy (reference sprite_index); empty means no body.
var sprite_name : String = ""

## Reference image_xscale / image_yscale.
var sprite_scale : Vector2 = Vector2.ONE

var _particles : Array[PixelParticle] = []
var _collision : BattleDeathParticleCollision = null
var _particle_layer : BattleDeathParticleLayer = null
var _body_texture : Texture2D = null
var _body_origin : Vector2 = Vector2.ZERO
var _body_size : Vector2 = Vector2.ZERO
var _line : float = 0.0
var _alarm_frames : float = 1.0
var _accumulator : float = 0.0
var _initialised : bool = false

## Reference _line (room pixels).
var scan_line : float:
	get:
		return _line

## Reference part_particles_count(_ps).
var particle_count : int:
	get:
		return _particles.size()

## True once alarm[0] ran (Alarm_0.gml).
var armed : bool:
	get:
		return _initialised

## Particle-system layer created by alarm[0] at the reference enemy depth.
var particle_layer : Node2D:
	get:
		return _particle_layer if _particle_layer != null and is_instance_valid(_particle_layer) else null


func _ready() -> void:
	# Create_0.gml: sprite=-1, scale 1, alarm[0]=1. It never sets depth: the object itself
	# keeps the caller's z_index. The separate particle system gets DEPTH_BATTLE.ENEMY in Alarm_0.
	_body_texture = BattleSprites.frame_texture(sprite_name, 0)
	if _body_texture == null:
		# Alarm_0.gml: if(!sprite_exists(sprite)) instance_destroy(); nothing is ever drawn.
		queue_free()
		return
	_body_origin = BattleSprites.origin(sprite_name) * sprite_scale
	_body_size = BattleSprites.size(sprite_name) * sprite_scale


func _process(delta : float) -> void:
	if _body_texture == null:
		return

	var frames : float = delta * GameConstants.FramesPerSecond
	if not _initialised:
		_alarm_frames -= frames
		if _alarm_frames > 0.0:
			return

		# Alarm_0.gml: particle type (alpha 1->0, white, pixel, life 20..60, scale 2, direction
		# 70..110, speed 0.1..0.5 + 0.2 per step), invisible collision instance at (x, y) with
		# the dying sprite and scale, and _line = y - sprite_get_yoffset(sprite)*scale_y clamped
		# to 0.
		_initialised = true
		# Alarm_0.gml: part_system_depth(_ps, DEPTH_BATTLE.ENEMY) - an absolute particle-system
		# depth, independent of the depth/z_index the caller gave this object.
		_particle_layer = BattleDeathParticleLayer.new()
		_particle_layer.name = "ParticleSystem"
		_particle_layer.z_as_relative = false
		_particle_layer.z_index = 200  # -(DEPTH_BATTLE.ENEMY)
		_particle_layer.painter = draw_particles
		add_child(_particle_layer)
		_collision = BattleDeathParticleCollision.new()
		_collision.name = "Collision"
		_collision.sprite_name = sprite_name
		_collision.sprite_scale = sprite_scale
		add_child(_collision)
		_line = max(0.0, position.y - _body_origin.y)
		_alarm_frames = 0.0
		# GameMaker runs Step_0 in the same step that the alarm event fires.
		_accumulator = max(0.0, frames - 1.0)
		_step_frame()
		return

	# Step_0 advances 4 x 2 px = 8 room px per 60 Hz frame. A fixed-step accumulator keeps the
	# 2 px scan and the emitted particles frame-exact at any frame rate.
	_accumulator += frames
	var guard : int = 0
	while _accumulator >= 1.0 and guard < 16:
		_accumulator -= 1.0
		guard += 1
		_step_frame()
		if is_queued_for_deletion():
			return


func _step_frame() -> void:
	if _line < GameConstants.ViewHeight:
		# Step_0.gml: repeat(4){ X=0; repeat(640/2){ if(position_meeting(X,_line,_inst))
		# part_particles_create(_ps,X,_line,_p,1); X+=2; } _line+=2; }
		for _row : int in range(4):
			for x : int in range(0, GameConstants.ViewWidth, 2):
				if _collision_contains(float(x), _line):
					_spawn_particle(float(x), _line)
			_line += 2.0

	_update_particles()
	queue_redraw()
	if _particle_layer != null and is_instance_valid(_particle_layer):
		_particle_layer.queue_redraw()

	# Step_0.gml: instance_destroy once the line passed the sprite bottom and every particle died.
	if _collision != null and is_instance_valid(_collision) \
			and _line > position.y - _body_origin.y + _body_size.y and _particles.size() == 0:
		queue_free()


func _collision_contains(x : float, y : float) -> bool:
	if _collision == null or not is_instance_valid(_collision):
		return false
	return _collision.contains(Vector2(x, y))


func _spawn_particle(x : float, y : float) -> void:
	# Alarm_0.gml: part_type_direction(70,110,0,0); part_type_speed(0.1,0.5,0.2,0);
	# part_type_life(20,60); part_type_scale(2,2); part_type_alpha2(1,0); color c_white.
	var angle : float = randf_range(70.0, 110.0) * PI / 180.0
	var speed : float = randf_range(0.1, 0.5)
	var life : float = randf_range(20.0, 60.0)
	var particle : PixelParticle = PixelParticle.new()
	particle.position = Vector2(x, y)
	# GameMaker directions: 0 = right, 90 = up (screen y decreases).
	particle.direction = Vector2(cos(angle), -sin(angle))
	particle.speed = speed
	particle.life = life
	particle.max_life = life
	_particles.append(particle)


func _update_particles() -> void:
	for i in range(_particles.size() - 1, -1, -1):
		var particle : PixelParticle = _particles[i]
		# part_type_speed(..., 0.2, 0): the speed grows by 0.2 every step.
		particle.speed += 0.2
		particle.position += particle.direction * particle.speed
		particle.life -= 1.0
		if particle.life <= 0.0:
			_particles.remove_at(i)


func _draw() -> void:
	if _body_texture == null:
		return

	if _line == 0.0:
		# Draw_0.gml: _line == 0 -> draw_sprite_ext(sprite, 0, x, y, scale_x, scale_y, 0, c_white, 1).
		draw_texture_rect(_body_texture, Rect2(-_body_origin, _body_size), false, Color.WHITE)
	else:
		# Draw_0.gml: the sprite is drawn to a 640x480 surface and draw_surface_part copies back
		# only the rows below _line-2. That is equivalent to clipping the body to room y >= _line-2.
		var local_clip : float = _line - 2.0 - position.y
		var top : float = -_body_origin.y
		var bottom : float = top + _body_size.y
		if local_clip < bottom:
			if local_clip <= top:
				draw_texture_rect(_body_texture, Rect2(-_body_origin, _body_size), false, Color.WHITE)
			else:
				var src_y : int = ceili((local_clip - top) / sprite_scale.y)
				src_y = clampi(src_y, 0, _body_texture.get_height())
				var src_h : int = _body_texture.get_height() - src_y
				if src_h > 0:
					var dest_top : float = top + src_y * sprite_scale.y
					draw_texture_rect_region(_body_texture,
						Rect2(-_body_origin.x, dest_top, _body_size.x, bottom - dest_top),
						Rect2(0.0, float(src_y), float(_body_texture.get_width()), float(src_h)))


## Draws pixels on the enemy-depth particle layer (Alarm_0's part system).
func draw_particles() -> void:
	if _particle_layer == null or not is_instance_valid(_particle_layer):
		return
	# part_type_scale(2,2) + pt_shape_pixel + part_type_alpha2(1,0).
	for particle : PixelParticle in _particles:
		var alpha : float = clampf(particle.life / particle.max_life, 0.0, 1.0)
		var local : Vector2 = particle.position - position
		_particle_layer.draw_rect(Rect2(floor(local.x), floor(local.y), 2.0, 2.0),
			Color(1.0, 1.0, 1.0, alpha))
