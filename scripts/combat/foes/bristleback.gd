class_name Bristleback
extends MooringFoe
## A cut can send a rolling shell through the pack, even on the killing blow.

enum Motion { WAIT, SCUTTLE, TUCK, ROLL, BOWL, OPEN, FLINCH }

const BODY: String = "res://assets/third_party/tripo/bristleback/rigged.glb"
## Newer versions of some of its clips (tools/anim/foes/moves.py).
const MOVES: String = "res://assets/third_party/tripo/bristleback/moves.glb"
const SHELL: Shader = preload("res://shaders/foes/bristleback.gdshader")
const RADIUS: float = 0.27
const SPEED: float = 5.8

var motion: Motion = Motion.WAIT
var _time: float = 0.0
var _flight: Vector3 = Vector3.ZERO
var _bumped_hero: bool = false
var _rolled_over: Dictionary[int, bool] = {}
var _clips: AnimationPlayer
var _skins: Array[MeshInstance3D] = []


func _ready() -> void:
	super._ready()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = RADIUS
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = ball
	shape.position.y = RADIUS
	add_child(shape)
	_dress()
	leave_traces(GroundPrints.Shape.PRICKS, 0.2, RADIUS * 2.0)
	_play(&"Idle")


func _dress() -> void:
	if not ResourceLoader.exists(BODY):
		var grey: MeshInstance3D = MeshInstance3D.new()
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = RADIUS
		ball.height = RADIUS * 2.0
		grey.mesh = ball
		_skins.append(grey)
		grey.position.y = RADIUS
		add_child(grey)
		return
	var body: Node3D = (load(BODY) as PackedScene).instantiate() as Node3D
	add_child(body)
	for child: Node in body.find_children("*", "AnimationPlayer", true, false):
		_clips = child as AnimationPlayer
		ClipUpdate.over(_clips, MOVES)
	for child: Node in body.find_children("*", "MeshInstance3D", true, false):
		var skin: MeshInstance3D = child as MeshInstance3D
		_skins.append(skin)
		for index: int in skin.mesh.get_surface_count():
			var base: BaseMaterial3D = skin.get_active_material(index) as BaseMaterial3D
			if base != null and base.albedo_texture != null:
				var shell: ShaderMaterial = ShaderMaterial.new()
				shell.shader = SHELL
				shell.set_shader_parameter(&"paint", base.albedo_texture)
				skin.set_surface_override_material(index, shell)


func _play(clip: StringName, speed: float = 1.0) -> void:
	if _clips == null or not _clips.has_animation(clip):
		return
	if clip in [&"Idle", &"Scuttle", &"Roll"]:
		_clips.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_clips.play(clip, 0.065, speed)
	# A second cut in the same flinch is felt as well.
	if clip == &"Flinch":
		_clips.seek(0.0)


func _enter(next: Motion, seconds: float, clip: StringName, rate: float = 1.0) -> void:
	motion = next
	end_warning()
	_time = seconds
	_play(clip, rate)
	for skin: MeshInstance3D in _skins:
		skin.set_instance_shader_parameter(&"alert", 1.0 if next == Motion.TUCK else 0.0)


func lock_point() -> Vector3:
	return global_position + Vector3.UP * 0.72


func take_strike(push: Vector3, damage: int, spin: bool) -> bool:
	if dead or not active:
		return false
	life = maxi(0, life - damage)
	if life == 0:
		retire()
	if motion == Motion.ROLL or motion == Motion.BOWL:
		_bowl(push, 10.0 if spin else 8.0)
	elif dead:
		_break_shell()
	else:
		_flight = push.limit_length(4.0)
		_enter(Motion.FLINCH, 0.32, &"Flinch")
	return true


func _break_shell() -> void:
	end_warning()
	sound("crack")
	_enter(Motion.OPEN, 0.0, &"Break")
	set_physics_process(false)
	# The mist goes up as the last of the shell folds in on itself, never after it has gone.
	var folds: float = 0.43
	if _clips != null and _clips.has_animation(&"Break"):
		folds = _clips.get_animation(&"Break").length
	var end: Tween = create_tween()
	end.tween_interval(folds * 0.66)
	end.tween_callback(_sea_mist)
	end.tween_interval(folds * 0.34)
	end.tween_callback(_hide_shell)
	end.tween_interval(0.4)
	end.tween_callback(queue_free)


func _hide_shell() -> void:
	for skin: MeshInstance3D in _skins:
		skin.hide()


func _sea_mist() -> void:
	var mist: CPUParticles3D = CPUParticles3D.new()
	mist.position.y = 0.21
	mist.one_shot = true
	mist.explosiveness = 1.0
	mist.amount = 13
	mist.lifetime = 0.52
	mist.direction = Vector3.UP
	mist.spread = 82.0
	mist.initial_velocity_min = 0.7
	mist.initial_velocity_max = 1.65
	mist.gravity = Vector3.DOWN * 0.55
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var puff: QuadMesh = QuadMesh.new()
	puff.size = Vector2.ONE * 0.69
	var spray: ShaderMaterial = ShaderMaterial.new()
	spray.shader = preload("res://shaders/reef/reef_puff.gdshader")
	spray.set_shader_parameter(&"sand", Color("a9dcd9"))
	puff.material = spray
	mist.mesh = puff
	add_child(mist)
	mist.restart()


func _bowl(push: Vector3, speed: float) -> void:
	_flight = push.normalized() * speed if not push.is_zero_approx() else -global_basis.z * speed
	_rolled_over.clear()
	_enter(Motion.BOWL, 0.62, &"Roll", speed / SPEED)
	sound("roll")


func _bowl_neighbours() -> void:
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var other: Bristleback = node as Bristleback
		if other == null or other == self or other.dead or not other.active:
			continue
		if other.get_instance_id() in _rolled_over:
			continue
		if global_position.distance_to(other.global_position) < RADIUS * 2.35:
			_rolled_over[other.get_instance_id()] = true
			other.take_strike(_flight, 10, false)


func _finish_roll() -> void:
	if dead:
		_break_shell()
	else:
		_enter(Motion.OPEN, 0.55, &"Unfold")
		sound("unfold")


func _physics_process(delta: float) -> void:
	if not is_instance_valid(hero):
		return
	if not active and not dead:
		var back: Vector3 = home - global_position
		back.y = 0.0
		if back.length() > 0.15:
			if motion != Motion.SCUTTLE:
				_enter(Motion.SCUTTLE, 0.0, &"Scuttle")
			_move(back.normalized() * 1.15, delta)
		elif motion != Motion.WAIT:
			_enter(Motion.WAIT, 0.0, &"Idle")
		return
	_time -= delta
	var offset: Vector3 = hero.global_position - global_position
	offset.y = 0.0
	# A knife combo steps forward. Give the player's boots room between cuts.
	if motion not in [Motion.ROLL, Motion.BOWL] and offset.length() < 0.72:
		var away: Vector3 = -offset.normalized() if not offset.is_zero_approx() else hero.facing
		_move(away * minf(7.0, (0.72 - offset.length()) / delta), delta, false)
	if motion not in [Motion.ROLL, Motion.BOWL]:
		_move(elbow_room(1.1) * 4.5, delta, false)
	match motion:
		Motion.WAIT, Motion.SCUTTLE:
			if offset.length() > 7.0 or global_position.distance_to(home) > 8.0:
				offset = home - global_position
				offset.y = 0.0
			elif offset.length() < 3.7 and can_attack():
				_flight = offset.normalized() * SPEED
				_enter(Motion.TUCK, 0.65, &"Tuck")
				sound("tuck")
				return
			if offset.length() > 0.95:
				if motion != Motion.SCUTTLE:
					_enter(Motion.SCUTTLE, 0.0, &"Scuttle")
					sound("scuttle")
				_move(offset.normalized() * 1.15, delta)
			elif motion != Motion.WAIT:
				_enter(Motion.WAIT, 0.0, &"Idle")
		Motion.TUCK:
			if _time <= 0.0:
				_enter(Motion.ROLL, 0.82, &"Roll")
				sound("roll")
		Motion.ROLL, Motion.BOWL:
			if _time <= 0.0:
				_finish_roll()
				return
			var moved: bool = _move(_flight, delta)
			if motion == Motion.ROLL and (_bumped_hero or (moved
					and global_position.distance_to(hero.global_position) < 0.74)):
				_contact()
			elif not moved:
				_finish_roll()
			elif motion == Motion.BOWL:
				_bowl_neighbours()
		Motion.FLINCH:
			_move(_flight, delta)
			_flight = _flight.move_toward(Vector3.ZERO, 22.0 * delta)
			if _time <= 0.0:
				_enter(Motion.WAIT, 0.0, &"Idle")
		Motion.OPEN:
			if _time <= 0.0:
				_enter(Motion.WAIT, 0.0, &"Idle")


func _contact() -> void:
	var duel: Duellist = hero.get_node_or_null(^"Duellist") as Duellist
	if duel == null or not hero.controls_enabled:
		_finish_roll()
		return
	match duel.receive_hit(1, global_position):
		Duellist.Hit.PARRIED_PERFECTLY:
			_bowl(-_flight, 11.0)
		_:
			_finish_roll()


func _move(speed: Vector3, delta: float, turns: bool = true) -> bool:
	_bumped_hero = false
	if speed.is_zero_approx():
		return false
	var step: Vector3 = speed * delta
	var ahead: Vector3 = global_position + step + Vector3.UP * 0.24
	var probe: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			ahead, ahead + Vector3.DOWN * 0.55, collision_mask, [get_rid(), hero.get_rid()])
	var floor_hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(probe)
	if floor_hit.is_empty():
		return false
	if turns and motion != Motion.FLINCH:
		look_at(global_position + speed)
	var floor_point: Vector3 = floor_hit["position"]
	step.y = floor_point.y - global_position.y
	var hit: KinematicCollision3D = move_and_collide(step)
	_bumped_hero = hit != null and hit.get_collider() == hero
	return hit == null
