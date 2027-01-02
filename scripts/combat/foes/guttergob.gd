class_name Guttergob
extends MooringFoe
## Inflates, commits its aim, then spits a fan of bubbles. The pan can return each one.
## The feet stay planted for the shot. A nearby player can interrupt by cutting.

enum Phase { WATCH, INFLATE, RECOIL, HOP, TETHER, HAULED, STUN }

const BODY: String = "res://assets/third_party/tripo/guttergob/rigged.glb"
## Newer versions of some of its clips (tools/anim/foes/moves.py).
const MOVES: String = "res://assets/third_party/tripo/guttergob/moves.glb"
const SKIN: Shader = preload("res://shaders/foes/guttergob.gdshader")
const BUBBLE: Shader = preload("res://shaders/foes/spit_bubble.gdshader")
const SPREAD: Array[float] = [0.0, -8.0, 8.0]
const SPIT_SPEED: float = 7.2
const MOUTH: Vector3 = Vector3.UP * 0.51

var phase: Phase = Phase.WATCH
var _left: float = 0.0
var _rest: float = 0.65
var _aim: Vector3
var _hook: LooseEnd = LooseEnd.new()
var _bubbles: Array[Bubble] = []
var _shots: int
var _start: Vector3
var _end: Vector3
var _hop_yaw: float
var _hop_turn: float
var _duration: float
var _anim: AnimationPlayer
var _skin: ShaderMaterial
var _flash: float = 0.0


class Bubble extends MeshInstance3D:
	var velocity: Vector3
	var returning: bool
	var travel: float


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
	leave_traces(GroundPrints.Shape.WEB, 0.5, 0.6)
	_play(&"Watch")


func _build() -> void:
	if ResourceLoader.exists(BODY):
		var scene: PackedScene = load(BODY) as PackedScene
		var model: Node3D = scene.instantiate() as Node3D
		add_child(model)
		_anim = model.find_child("*AnimationPlayer*", true, false) as AnimationPlayer
		ClipUpdate.over(_anim, MOVES)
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
	# A second cut in the same flinch is felt as well.
	if clip == &"Flinch":
		_anim.seek(0.0)


func take_strike(_push: Vector3, damage: int, _spin: bool) -> bool:
	if dead or not active:
		return false
	life = maxi(0, life - damage)
	_flash = 1.0
	sound("croak")
	if life == 0:
		_clear_bubbles()
		_hook.set_ready(false)
		retire()
		_splutter()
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
		_skin.set_shader_parameter(&"breath", 1.0 - _left if not dead and phase == Phase.INFLATE else 0.0)
	if dead:
		return
	var awake: bool = active and is_instance_valid(hero)
	_hook.set_ready(awake and phase not in [Phase.HOP, Phase.TETHER, Phase.HAULED])
	if not awake:
		_clear_bubbles()
		if phase in [Phase.HOP, Phase.HAULED]:
			global_position = _start
		if phase != Phase.WATCH:
			_watch_again()
			_rest = 0.65
		return
	if not _bubbles.is_empty():
		if hero.controls_enabled:
			_fly(delta)
		else:
			_clear_bubbles()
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
				_shots = 0
				_enter(Phase.RECOIL, 0.9, &"Spit")
				_rest = 2.54
		Phase.RECOIL:
			# Three mouth openings in the Blender Spit clip, all on the locked aim.
			if _shots < SPREAD.size() and _duration - _left >= 0.10 + _shots * 0.22:
				_spit(SPREAD[_shots])
				_shots += 1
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
	if distance > 9.0 or not _bubbles.is_empty():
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


func _spit(angle: float = 0.0) -> void:
	var voice: AudioStreamPlayer3D = MooringSounds.play(self, "spit")
	if voice:
		voice.volume_db -= 3.0
		voice.pitch_scale = randf_range(0.98, 1.02) + 0.012 * angle
	var bubble: Bubble = Bubble.new()
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.14
	sphere.height = 0.28
	sphere.radial_segments = 24
	sphere.rings = 12
	var film: ShaderMaterial = ShaderMaterial.new()
	film.shader = BUBBLE
	sphere.material = film
	bubble.mesh = sphere
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.top_level = true
	add_child(bubble)
	bubble.add_to_group(Commotion.HEAVY)
	# Out of the front of it, but never past somebody standing at its nose.
	var room: float = (_aim - global_position).slide(Vector3.UP).length() - 0.7
	bubble.global_position = global_position + MOUTH + Vector3.UP * 0.1 \
			- global_basis.z.normalized() * clampf(room, 0.0, 0.4)
	var aim: Vector3 = bubble.global_position.direction_to(_aim)
	bubble.velocity = aim.rotated(Vector3.UP, deg_to_rad(angle)) * SPIT_SPEED
	_bubbles.append(bubble)


func _fly(delta: float) -> void:
	for i: int in range(_bubbles.size() - 1, -1, -1):
		_advance(_bubbles[i], delta)
		if dead:
			return # A return hit clears the whole volley.


func _advance(bubble: Bubble, delta: float) -> void:
	var at: Vector3 = bubble.global_position
	var next: Vector3 = at + bubble.velocity * delta
	var hit: Dictionary = _ray(at, next, not bubble.returning)
	if not hit.is_empty():
		var who: Object = hit.collider
		if who == hero:
			var fighter: Duellist = hero.get_node("Duellist") as Duellist
			var outcome: Duellist.Hit = fighter.receive_hit(1, at)
			if outcome in [Duellist.Hit.PARRIED, Duellist.Hit.PARRIED_PERFECTLY]:
				bubble.returning = true
				bubble.velocity = at.direction_to(global_position + MOUTH) * SPIT_SPEED * 1.45
				return
		elif who is Crewmate:
			Commotion.struck(who as Crewmate, bubble)
		else:
			var pop: AudioStreamPlayer3D = MooringSounds.play(self, "impact")
			if pop:
				pop.global_position = hit.position
				pop.pitch_scale = randf_range(1.35, 1.5)
				pop.volume_db -= 3.0
		var contact: Vector3 = hit.position
		_pop(bubble, contact)
		return
	var mouth: Vector3 = global_position + MOUTH
	if bubble.returning and Geometry3D.get_closest_point_to_segment(
			mouth, at, next).distance_to(mouth) < 0.4:
		_pop(bubble, mouth)
		take_strike(bubble.velocity, 20, false)
		return
	Commotion.thrown(get_tree(), at, bubble.velocity, bubble)
	bubble.global_position = next
	bubble.travel += at.distance_to(next)
	if bubble.travel > 22.0:
		_bubbles.erase(bubble)
		bubble.queue_free()


func _pop(bubble: Bubble, point: Vector3) -> void:
	_bubbles.erase(bubble)
	bubble.queue_free()
	var drops: CPUParticles3D = CPUParticles3D.new()
	drops.emitting = false
	drops.one_shot = true
	drops.amount = 9
	drops.lifetime = 0.26
	drops.explosiveness = 1.0
	drops.direction = Vector3.UP
	drops.spread = 115.0
	drops.initial_velocity_min = 0.8
	drops.initial_velocity_max = 1.9
	drops.gravity = Vector3.DOWN * 6.0
	var bead: SphereMesh = SphereMesh.new()
	bead.radial_segments = 8
	bead.rings = 4
	bead.radius = 0.022
	bead.height = 0.055
	var water: StandardMaterial3D = StandardMaterial3D.new()
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	water.albedo_color = Color("a8faff")
	bead.material = water
	drops.mesh = bead
	drops.finished.connect(drops.queue_free)
	add_child(drops)
	drops.top_level = true
	drops.global_position = point
	drops.emitting = true


func _clear_bubbles() -> void:
	for bubble: Bubble in _bubbles:
		bubble.queue_free()
	_bubbles.clear()


func _dissolve(progress: float) -> void:
	_skin.set_shader_parameter(&"dissolve", progress)


func _splutter() -> void:
	_play(&"Defeat")
	var finish: Tween = create_tween().set_parallel()
	if phase in [Phase.HOP, Phase.HAULED]:
		var flight: float = clampf((0.8 - _left / _duration) / 0.6, 0.0, 1.0)
		var floor_y: float = lerpf(_start.y, _end.y, flight)
		var fall: PropertyTweener = finish.tween_property(self, ^"global_position:y", floor_y, 0.16)
		fall.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _skin != null:
		finish.tween_method(_dissolve, 0.0, 1.0, 0.34).set_delay(0.56)
	else:
		finish.tween_callback(hide).set_delay(0.9)
	# The two splutters escape the mouth. Smaller bubbles lift off the dissolving skin.
	# These are scenery with no hit logic, separate from the pan-returnable volley.
	var foam: SphereMesh = SphereMesh.new()
	foam.radial_segments = 16
	foam.rings = 8
	var film: ShaderMaterial = ShaderMaterial.new()
	film.shader = BUBBLE
	foam.material = film
	for i: int in 10:
		var bead: MeshInstance3D = MeshInstance3D.new()
		bead.mesh = foam
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bead)
		var outward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, i * 2.4)
		var delay: float = 0.56 + 0.026 * (i - 2)
		bead.position = outward * 0.31 + Vector3.UP * (0.12 + 0.042 * (i - 2))
		if i < 2:
			delay = 0.31 + 0.19 * i
			bead.position = MOUTH + Vector3.FORWARD * 0.47
			outward = Vector3.FORWARD.rotated(Vector3.UP, -0.45 + 0.9 * i)
		var drift: Vector3 = outward * 0.22 + Vector3.UP * (0.38 + 0.11 * (i % 3))
		var size: float = 0.18 if i < 2 else 0.075 + 0.028 * (i % 4)
		bead.scale = Vector3.ONE * 0.001
		finish.tween_property(bead, ^"position", bead.position + drift, 0.46).set_delay(delay)
		finish.tween_property(bead, ^"scale", Vector3.ONE * size, 0.09).set_delay(delay)
		var pop: PropertyTweener = finish.tween_property(bead, ^"scale", Vector3.ONE * 0.001, 0.07)
		pop.from(Vector3.ONE * size).set_delay(delay + 0.39)
	finish.chain().tween_callback(queue_free)
