class_name Guttergob
extends MooringFoe
## Inflates, commits its aim, then spits a stone. Either pan timing returns it.
## The feet stay planted for the shot. A nearby player can interrupt by cutting.

enum Phase { WATCH, INFLATE, RECOIL, HOP, TETHER, HAULED, STUN }

const BODY: String = "res://assets/third_party/tripo/guttergob/rigged.glb"
const SKIN: Shader = preload("res://shaders/foes/guttergob.gdshader")
const SPIT_SPEED: float = 7.2
const MOUTH: Vector3 = Vector3.UP * 0.51

var phase: Phase = Phase.WATCH
var _left: float = 0.0
var _rest: float = 0.65
var _aim: Vector3
var _hook: LooseEnd = LooseEnd.new()
var _pebble: MeshInstance3D
var _loaded: bool
var _flight: Vector3
var _returning: bool
var _travel: float
var _start: Vector3
var _end: Vector3
var _hop_yaw: float
var _hop_turn: float
var _duration: float
var _anim: AnimationPlayer
var _skin: ShaderMaterial
var _flash: float = 0.0


func _ready() -> void:
	super._ready()
	var collider: CollisionShape3D = CollisionShape3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.34
	collider.shape = ball
	collider.position.y = ball.radius
	add_child(collider)
	_hook.position = MOUTH
	_hook.holds = 0.26
	_hook.help = 2.0
	_hook.tugged.connect(_snag)
	_hook.pulled.connect(_haul)
	add_child(_hook)
	_build()
	_play(&"Watch")


func _build() -> void:
	if ResourceLoader.exists(BODY):
		var scene: PackedScene = load(BODY) as PackedScene
		var model: Node3D = scene.instantiate() as Node3D
		add_child(model)
		_anim = model.find_child("*AnimationPlayer*", true, false) as AnimationPlayer
		for part: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = part as MeshInstance3D
			var painted: BaseMaterial3D = mesh.get_active_material(0) as BaseMaterial3D
			if painted != null and painted.albedo_texture != null:
				_skin = ShaderMaterial.new()
				_skin.shader = SKIN
				_skin.set_shader_parameter(&"paint", painted.albedo_texture)
				mesh.material_override = _skin
		return
	var placeholder: MeshInstance3D = MeshInstance3D.new()
	placeholder.mesh = SphereMesh.new()
	placeholder.scale = Vector3(0.97, 0.34, 0.86)
	placeholder.position.y = 0.34
	add_child(placeholder)


func _play(clip: StringName) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	if clip == &"Watch":
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.play(clip, 0.08)


func take_strike(_push: Vector3, damage: int, _spin: bool) -> bool:
	if dead or not active:
		return false
	life = maxi(0, life - damage)
	_flash = 1.0
	sound("croak")
	if life == 0:
		_clear_stone()
		_hook.set_ready(false)
		retire()
		_play(&"Defeat")
		get_tree().create_timer(0.58).timeout.connect(queue_free)
	elif phase not in [Phase.TETHER, Phase.HAULED, Phase.HOP]:
		_enter(Phase.STUN, 0.55, &"Flinch")
		_rest = 1.1
	return true


func _enter(next: Phase, seconds: float, clip: StringName) -> void:
	phase = next
	end_warning()
	_left = seconds
	_duration = seconds
	_play(clip)


func _physics_process(delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta * 6.0)
	if _skin != null:
		_skin.set_shader_parameter(&"flash", _flash)
		_skin.set_shader_parameter(&"breath", 1.0 - _left if phase == Phase.INFLATE else 0.0)
	if dead:
		return
	var awake: bool = active and is_instance_valid(hero)
	_hook.set_ready(awake and phase not in [Phase.HOP, Phase.TETHER, Phase.HAULED])
	if not awake:
		_clear_stone()
		if phase in [Phase.HOP, Phase.HAULED]:
			global_position = _start
		if phase != Phase.WATCH:
			_watch_again()
			_rest = 0.65
		return
	if _pebble != null:
		if hero.controls_enabled:
			_fly(delta)
		else:
			_clear_stone()
		if dead:
			return
	if not hero.controls_enabled and phase in [Phase.WATCH, Phase.INFLATE, Phase.RECOIL]:
		if phase != Phase.WATCH:
			_watch_again()
		_rest = 0.65
		return
	_rest = maxf(_rest - delta, 0.0)
	_left = maxf(_left - delta, 0.0)
	match phase:
		Phase.WATCH:
			_watch()
		Phase.INFLATE:
			# The mouth can follow a small sidestep. Circling past it beats the shot.
			if _left > 0.35 and absf(_bearing()) < deg_to_rad(22.0):
				_aim = hero.global_position + Vector3.UP * 0.85
			if _left == 0.0:
				_loaded = true
				_enter(Phase.RECOIL, 0.6, &"Spit")
				_rest = 2.1
		Phase.RECOIL:
			if _loaded and _left <= 0.5:
				_loaded = false
				_spit()
			if _left == 0.0:
				_watch_again()
		Phase.HOP, Phase.HAULED:
			var t: float = 1.0 - _left / _duration
			if t >= 0.2 and t - delta / _duration < 0.2:
				sound("hop")
			var flight: float = clampf((t - 0.2) / 0.6, 0.0, 1.0)
			global_position = _start.lerp(_end, flight) + Vector3.UP * 1.4 * flight * (1.0 - flight)
			if phase == Phase.HOP:
				# Blender Hop lifts the toes after compression. Finish the turn before contact.
				global_rotation.y = _hop_yaw + _hop_turn * smoothstep(0.08, 0.92, flight)
			if _left == 0.0:
				if phase == Phase.HAULED:
					_enter(Phase.STUN, 0.75, &"Flinch")
				else:
					_watch_again()
		_:
			if _left == 0.0:
				_watch_again()


func _watch_again() -> void:
	_enter(Phase.WATCH, 0.0, &"Watch")


func _bearing() -> float:
	var offset: Vector3 = hero.global_position - global_position
	return angle_difference(global_rotation.y, atan2(-offset.x, -offset.z))


func _hop(turn: float) -> void:
	_hop_yaw = global_rotation.y
	_hop_turn = clampf(turn, -PI / 2.0, PI / 2.0)
	_enter(Phase.HOP, 0.6, &"Hop")


func _watch() -> void:
	var distance: float = global_position.distance_to(hero.global_position)
	if distance > 9.0 or _pebble != null:
		return
	_aim = hero.global_position + Vector3.UP * 0.85
	if not _ray(global_position + MOUTH, _aim).is_empty():
		return
	var turn: float = _bearing()
	if absf(turn) > deg_to_rad(18.0):
		_start = global_position
		_end = _start
		_hop(turn)
		return
	if _rest > 0.0:
		return
	if distance < 1.8:
		var retreat: Vector3 = global_position + Duellist.flat_direction(
				hero.global_position, global_position) * 1.45
		if retreat.distance_to(home) < 3.0 and _land_at(retreat):
			_hop(turn)
			_rest = 1.25
			return
	if can_attack():
		_enter(Phase.INFLATE, 1.0, &"Inflate")
		sound("inflate")


func _ray(a: Vector3, b: Vector3, include_hero: bool = false) -> Dictionary:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, b, collision_mask)
	ray.hit_from_inside = true
	if not include_hero:
		ray.exclude = [hero.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray)


func _snag() -> void:
	if not dead:
		_enter(Phase.TETHER, 0.65, &"Flinch")


func _haul(towards: Vector3) -> void:
	if dead:
		return
	var landing: Vector3 = towards.move_toward(global_position, 1.1)
	_rest = 1.6
	if _land_at(landing):
		_enter(Phase.HAULED, 0.6, &"Hauled")
	else:
		_enter(Phase.STUN, 0.75, &"Flinch")


func _land_at(point: Vector3) -> bool:
	var floor_hit: Dictionary = _ray(point + Vector3.UP * 0.55, point + Vector3.DOWN * 0.65)
	var normal: Vector3 = floor_hit.get("normal", Vector3.ZERO)
	if normal.y < 0.8:
		return false
	var landing: Vector3 = floor_hit.position
	for offset: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var toe: Vector3 = landing + offset * 0.32
		if _ray(toe + Vector3.UP * 0.16, toe + Vector3.DOWN * 0.16).is_empty():
			return false
		if not _ray(toe + Vector3.UP * 0.08, toe + Vector3.UP * 0.65).is_empty():
			return false
	_start = global_position
	_end = landing
	return _ray(_start + MOUTH, _end + MOUTH).is_empty()


func _spit() -> void:
	sound("spit")
	_pebble = MeshInstance3D.new()
	var stone: SphereMesh = SphereMesh.new()
	stone.radius = 0.103
	stone.height = 0.19
	stone.radial_segments = 10
	stone.rings = 5
	_pebble.mesh = stone
	var clay: StandardMaterial3D = StandardMaterial3D.new()
	clay.albedo_color = Color("92836a")
	clay.emission_enabled = true
	clay.emission = Color("986322")
	clay.emission_energy_multiplier = 0.35
	_pebble.material_override = clay
	_pebble.top_level = true
	add_child(_pebble)
	_pebble.add_to_group(Commotion.HEAVY)
	_pebble.global_position = global_position + MOUTH + Vector3.UP * 0.1
	_flight = _pebble.global_position.direction_to(_aim) * SPIT_SPEED
	_returning = false
	_travel = 0.0


func _fly(delta: float) -> void:
	var at: Vector3 = _pebble.global_position
	var next: Vector3 = at + _flight * delta
	var hit: Dictionary = _ray(at, next, not _returning)
	if not hit.is_empty():
		var who: Object = hit.collider
		if who == hero:
			var fighter: Duellist = hero.get_node("Duellist") as Duellist
			var outcome: Duellist.Hit = fighter.receive_hit(1, at)
			if outcome in [Duellist.Hit.PARRIED, Duellist.Hit.PARRIED_PERFECTLY]:
				_returning = true
				_flight = at.direction_to(global_position + MOUTH) * SPIT_SPEED * 1.45
				return
		elif who is Crewmate:
			Commotion.struck(who as Crewmate, _pebble)
		else:
			var impact: AudioStreamPlayer3D = MooringSounds.play(self, "impact")
			if impact:
				impact.global_position = hit.position
		_clear_stone()
		return
	if _returning and Geometry3D.get_closest_point_to_segment(
			global_position + MOUTH, at, next).distance_to(global_position + MOUTH) < 0.4:
		_clear_stone()
		take_strike(_flight, 20, false)
		return
	Commotion.thrown(get_tree(), at, _flight, _pebble)
	_pebble.global_position = next
	_travel += at.distance_to(next)
	if _travel > 22.0:
		_clear_stone()


func _clear_stone() -> void:
	if _pebble != null:
		_pebble.queue_free()
		_pebble = null
