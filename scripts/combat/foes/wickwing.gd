class_name Wickwing
extends MooringFoe
## A lamp moth. Anticipate at knife height, then commit to the line the player saw.

enum Flight { REST, HOVER, WARN, DIVE, RECOVER, SNAGGED, REEL }

const MODEL: String = "res://assets/third_party/tripo/wickwing/rigged.glb"
## Newer versions of some of its clips (tools/anim/foes/moves.py).
const MOVES: String = "res://assets/third_party/tripo/wickwing/moves.glb"
const PAINT: Shader = preload("res://shaders/foes/wickwing.gdshader")
const CHEST: float = 1.08
const FALTER: float = 0.8

var flight: Flight = Flight.REST
var hook: LooseEnd = LooseEnd.new()
var _lamp: OmniLight3D = OmniLight3D.new()
var _body: Node3D
var _clips: AnimationPlayer
var _paint: ShaderMaterial = ShaderMaterial.new()
var _elapsed: float = 0.0
var _phase: float = 0.0
var _start: Vector3
var _goal: Vector3

var _heat: float = 0.4
var _heading: float
var _drop: float


func _ready() -> void:
	super._ready()
	life = 10
	remove_from_group(LockOn.GROUP)
	_phase = fposmod(home.x * 1.79 + home.z * 3.2, TAU)
	var perch: float = 2.2 + 0.2 * sin(_phase)
	global_position = home + Vector3.UP * perch
	var hull: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.15
	hull.shape = sphere
	add_child(hull)
	add_child(hook)
	hook.holds = 0.12
	hook.help = 3.0
	hook.tugged.connect(_snag)
	hook.pulled.connect(_reel)
	_lamp.light_color = Color("ffae4d")
	_lamp.omni_range = 1.55
	_lamp.position.y = -0.18
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 6.0
	_lamp.distance_fade_length = 3.0
	add_child(_lamp)
	_make_body()
	_play(&"rest")
	_light(0.0)


func _make_body() -> void:
	if ResourceLoader.exists(MODEL):
		var scene: PackedScene = load(MODEL) as PackedScene
		_body = scene.instantiate() as Node3D
		add_child(_body)

		var players: Array[Node] = _body.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			_clips = players[0] as AnimationPlayer
			ClipUpdate.over(_clips, MOVES)
		_paint.shader = PAINT
		for child: Node in _body.find_children("*", "MeshInstance3D", true, false):
			var model: MeshInstance3D = child as MeshInstance3D
			var source: BaseMaterial3D = model.get_active_material(0) as BaseMaterial3D
			if source != null and source.albedo_texture != null:
				_paint.set_shader_parameter("paint", source.albedo_texture)
				model.material_override = _paint
		return
	var proxy: MeshInstance3D = MeshInstance3D.new()
	proxy.mesh = SphereMesh.new()
	proxy.scale = Vector3(0.7, 0.4, 0.2)
	_body = proxy
	add_child(_body)


func _light(delta: float) -> void:
	var intensity: float = 1.1 + 0.18 * sin(_phase * 2.0)
	if flight == Flight.REST:
		intensity = 0.4
	elif flight == Flight.WARN:
		intensity += 1.75 * smoothstep(0.0, 0.6, _elapsed)
	_heat = move_toward(_heat, intensity, 8.0 * delta)
	if _paint.shader != null:
		_paint.set_shader_parameter("heat", _heat)
	_lamp.light_energy = 0.39 * _heat
	_lamp.visible = active


func _play(clip: StringName) -> void:
	if _clips != null and _clips.has_animation(clip):
		# She draws back once and holds it until she dives.
		_clips.get_animation(clip).loop_mode = Animation.LOOP_NONE if clip == &"brace" \
				else Animation.LOOP_LINEAR
		_clips.play(clip, 0.11)
		if clip == &"rest" or clip == &"hover":
			_clips.seek(fposmod(_phase, _clips.get_animation(clip).length))


func _enter(next: Flight, clip: StringName) -> void:
	flight = next
	end_warning()
	_elapsed = 0.0
	_start = global_position
	_play(clip)


func _snag() -> void:
	if not dead:
		_enter(Flight.SNAGGED, &"struggle")


func _reel(towards: Vector3) -> void:
	if not dead:
		_enter(Flight.REEL, &"struggle")
		_goal = towards + Vector3.UP * CHEST


func _physics_process(delta: float) -> void:
	if dead:
		_fall(delta)
		return
	hook.set_ready(active and flight not in [Flight.REST, Flight.SNAGGED, Flight.REEL])
	_light(delta)
	if not active:
		if flight != Flight.REST:
			_enter(Flight.REST, &"rest")
		var roost: Vector3 = home + Vector3.UP * (2.2 + 0.2 * sin(_phase))
		global_position = global_position.move_toward(roost, 2.5 * delta)
		return
	if not is_instance_valid(hero):
		return
	if not hero.controls_enabled and flight not in [Flight.SNAGGED, Flight.REEL]:
		return
	_elapsed += delta
	_phase += delta
	var target: Vector3 = hero.global_position + Vector3.UP * CHEST
	var away: Vector3 = global_position - target
	away.y = 0.0
	var tracking: bool = flight in [Flight.REST, Flight.HOVER, Flight.RECOVER] \
		or (flight == Flight.WARN and _elapsed < 0.36)
	if tracking and away.length_squared() > 0.001:
		rotation.y = rotate_toward(rotation.y, atan2(-away.x, -away.z), delta * 5.0)
	match flight:
		Flight.REST:
			add_to_group(LockOn.GROUP)
			sound("wake")
			_enter(Flight.HOVER, &"hover")
		Flight.HOVER:
			var radius: float = 1.45 + sin(_phase * 2.0) * 0.18
			var orbit: Vector3 = away.normalized().rotated(Vector3.UP, 0.32 if get_index() % 2 == 0 else -0.32)
			if orbit.is_zero_approx():
				orbit = -global_basis.z
			var desired: Vector3 = target + orbit * radius + Vector3.UP * sin(4.2 * _phase) * 0.12 \
					+ elbow_room(1.4) * 1.2
			move_and_collide(global_position.direction_to(desired) *
					minf(2.6 * delta, global_position.distance_to(desired)))
			if _elapsed > 0.85 and global_position.distance_to(target) < 2.5 \
					and absf(global_position.y - target.y) < 0.32 and can_attack():
				_goal = target
				_enter(Flight.WARN, &"brace")
				sound("flutter")
		Flight.WARN:
			if _elapsed < 0.36:
				_goal = target
			if _elapsed >= 0.72:
				_goal += global_position.direction_to(_goal) * 0.82
				_enter(Flight.DIVE, &"dive")
				sound("dive")
		Flight.DIVE:
			var obstacle: KinematicCollision3D = move_and_collide(
					global_position.move_toward(_goal, 7.6 * delta) - global_position)
			var touched: bool = obstacle.get_collider() == hero if obstacle != null \
					else global_position.distance_to(target) < 0.54
			if touched:
				var defender: Duellist = hero.get_node_or_null(^"Duellist") as Duellist
				if defender != null:
					defender.receive_hit(1, global_position)
				_enter(Flight.RECOVER, &"hover")
			elif obstacle != null or global_position.is_equal_approx(_goal) or _elapsed > 0.6:
				_enter(Flight.RECOVER, &"hover")
		Flight.RECOVER:
			if _elapsed > 0.45:
				_enter(Flight.HOVER, &"hover")
		Flight.SNAGGED:
			if _elapsed > 0.6:
				_enter(Flight.HOVER, &"hover")
		Flight.REEL:
			global_position = _start.lerp(_goal, smoothstep(0.0, 0.23, _elapsed))
			if _elapsed >= 0.23:
				_scatter()


func lock_point() -> Vector3:
	return global_position + Vector3.UP * 0.42


func take_strike(_push: Vector3, damage: int, _spin: bool) -> bool:
	if dead or not active or damage <= 0 or flight == Flight.REST:
		return false
	if is_instance_valid(hero) and absf(global_position.y - hero.global_position.y - CHEST) > 0.56:
		return false
	_scatter()
	return true


func _scatter() -> void:
	hook.set_ready(false)
	sound("dust")
	retire()
	_start = global_position
	_heading = rotation.y
	_elapsed = 0.0
	var floor_y: float = hero.global_position.y if is_instance_valid(hero) else home.y
	_drop = clampf(_start.y - floor_y - 0.43, 0.0, 1.05)
	if _clips != null and _clips.has_animation(&"falter"):
		_clips.play(&"falter", 0.07)
	_embers()


func _fall(delta: float) -> void:
	_elapsed += delta
	var t: float = minf(1.0, _elapsed / FALTER)
	# A last lift, then bank into a tightening circle with the weak wing inside.
	var angle: float = 5.5 * t * (0.45 + 0.55 * t)
	rotation.y = _heading + angle
	var radius: float = 0.23 - 0.14 * t * t
	var offset: Vector3 = Vector3(0.23, 0.0, 0.0) - Vector3.RIGHT.rotated(Vector3.UP, angle) * radius
	offset.y = 0.13 * sin(PI * t) - _drop * t * t
	global_position = _start + offset.rotated(Vector3.UP, _heading)
	var fade: float = smoothstep(0.65, 1.0, t)
	var glow: float = (1.5 + 0.83 * sin(29.0 * t) + 0.42 * cos(13.0 * t)) * (1.0 - fade)
	_lamp.light_energy = 0.39 * glow
	if _paint.shader != null:
		_paint.set_shader_parameter("heat", glow)
		_paint.set_shader_parameter("burn", fade)
	if t >= 1.0:
		_body.hide()
		set_physics_process(false)
		get_tree().create_timer(FALTER, false).timeout.connect(queue_free)


func _embers() -> void:
	# Leave sparks suspended in the wake, then let each wink out on its own.
	var motes: CPUParticles3D = CPUParticles3D.new()
	motes.one_shot = true
	motes.local_coords = false
	motes.amount = 29
	motes.lifetime = FALTER
	motes.lifetime_randomness = 0.32
	motes.direction = Vector3.UP
	motes.spread = 85.0
	motes.initial_velocity_min = 0.22
	motes.initial_velocity_max = 0.95
	motes.gravity = Vector3.DOWN * 0.72
	motes.scale_amount_min = 0.55
	motes.scale_amount_curve = Curve.new()
	motes.scale_amount_curve.add_point(Vector2(0.0, 1.0))
	motes.scale_amount_curve.add_point(Vector2(1.0, 0.0))
	var fleck: BoxMesh = BoxMesh.new()
	fleck.size = Vector3(0.027, 0.043, 0.027)
	var gold: StandardMaterial3D = StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color(2.0, 0.93, 0.18)
	fleck.material = gold
	motes.mesh = fleck
	motes.position.y = -0.13
	add_child(motes)
	motes.restart()
