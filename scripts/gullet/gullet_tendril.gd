class_name GulletTendril
extends Node3D
## One of the Gullet's long arms (#1180). It lies along its own -Z from where it leaves the water.
## [method slam] brings it down along a line, and [method sweep] takes it round at ankle height.
## A slam that hits nobody sticks, and then the knife can cut it.

signal landed(hit: bool)
signal stuck
signal cut_loose
## Nobody cut it, and it has got itself out.
signal pulled_free
signal finished
## Something to hear: &"slam_warns", &"sweep_warns", &"slams", &"sweeps", &"cut", &"pulls_free",
## &"slips_off".
signal cue(title: StringName, at: Vector3)

enum Act { AWAY, RAISED, FALLING, DOWN, STUCK, BACKING, SWEEPING, LEAVING }

const GROUP: StringName = &"gullet_tendrils"
const LONG: float = 21.0
const THICK: float = 0.75
const SLAM_TELL: float = 1.35
const FALL: float = 0.16
const LIES: float = 0.9
const STICKS: float = 6.5
const SWEEP_TELL: float = 1.25
const SWEEP_TIME: float = 1.25
## How high your feet must be for a sweep to go under: a tapped jump just does it.
const OVER: float = 0.3
const CUTS: int = 3
## How often a caught arm is heard to heave at it, in seconds.
const STRUGGLES: float = 2.0
const MODEL: String = "res://assets/placeholder/gullet/arm.glb"

var act: Act = Act.AWAY
var clock: float = 0.0
var may_stick: bool = false
var cuts_left: int = CUTS
## Filled in by whoever owns it: the player, and what a blow does.
var player: Player3D
var strikes: Callable
var _from_yaw: float = 0.0
var _by: float = 0.0
var _done: bool = false
var _swept: bool = false
var _moves: AnimationPlayer
var _view: Node3D
var _shadow: MeshInstance3D
var _spray: GPUParticles3D
var _wake: GPUParticles3D
var _foam: MeshInstance3D
var _body: StaticBody3D
var _heaved: int = 0


func _ready() -> void:
	_view = Node3D.new()
	_view.name = "View"
	add_child(_view)
	_build()
	_shadow = MeshInstance3D.new()
	var strip: PlaneMesh = PlaneMesh.new()
	strip.size = Vector2(THICK * 3.6, LONG)
	strip.center_offset = Vector3(0, 0, -LONG / 2)
	_shadow.mesh = strip
	var ink: StandardMaterial3D = StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.albedo_texture = _soft_edge()
	ink.albedo_color = Color(1, 1, 1, 0)
	_shadow.material_override = ink
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)
	_make_solid()
	hide()


# You can stand against it while it lies there, but not in it. The camera goes through.
func _make_solid() -> void:
	_body = StaticBody3D.new()
	_body.collision_layer = IslandPiece.SOLID_LAYER
	_body.collision_mask = 0
	_body.disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE
	_body.process_mode = Node.PROCESS_MODE_DISABLED
	for i: int in 6:
		var shape: CollisionShape3D = CollisionShape3D.new()
		var round_it: CapsuleShape3D = CapsuleShape3D.new()
		round_it.radius = THICK * lerpf(0.85, 0.3, i / 5.0)
		round_it.height = LONG / 6.0 + round_it.radius * 2.0
		shape.shape = round_it
		shape.rotation.x = PI / 2
		shape.position = Vector3(0, 0.1, -LONG * (i + 0.5) / 6.0)
		_body.add_child(shape)
	add_child(_body)


# One cold wash as wide as it hurts, brightest at the edges.
func _soft_edge() -> GradientTexture2D:
	var fade: Gradient = Gradient.new()
	var rim: Color = Color(0.5, 0.82, 0.9, 0.75)
	var wash: Color = Color(0.2, 0.44, 0.52, 0.42)
	fade.offsets = PackedFloat32Array([0.0, 0.07, 0.16, 0.84, 0.93, 1.0])
	fade.colors = PackedColorArray([Color(rim, 0.0), rim, wash, wash, rim, Color(rim, 0.0)])
	fade.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var sheet: GradientTexture2D = GradientTexture2D.new()
	sheet.gradient = fade
	sheet.width = 64
	sheet.height = 4
	return sheet


func _build() -> void:
	var model: Node3D = (load(MODEL) as PackedScene).instantiate() as Node3D
	_view.add_child(model)
	_moves = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_moves.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_moves.get_animation(&"stuck").loop_mode = Animation.LOOP_LINEAR
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		part.extra_cull_margin = 20.0
		if part.name == &"Arm":
			part.material_override = GulletLook.make(GulletLook.FEELER)
		elif part.name == &"Cups":
			# They go with the arm where it thins out close to the lens.
			var cups: StandardMaterial3D = part.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
			cups.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			cups.distance_fade_min_distance = 1.0
			cups.distance_fade_max_distance = 2.6
			part.material_override = cups
	_spray = GulletLook.spume(40, 1.1, Vector3(0.7, 0.1, LONG * 0.3), Vector2(1.5, 5.0), 9.0,
			Vector2(0.5, 1.5), Color(0.52, 0.66, 0.72, 0.5), 0.8)
	_spray.one_shot = true
	_spray.emitting = false
	_spray.explosiveness = 0.94
	_spray.position = Vector3(0, 0.1, -LONG * 0.45)
	add_child(_spray)
	# The line of foam it lies in before it goes round, and drags with it.
	_wake = GulletLook.spume(90, 0.9, Vector3(0.45, 0.05, LONG * 0.42), Vector2(0.8, 2.6), 5.0,
			Vector2(0.5, 1.4), Color(0.8, 0.92, 0.96, 0.85), 0.6)
	_wake.position = Vector3(0, 0.1, -LONG * 0.5)
	_wake.emitting = false
	_foam = GulletLook.foam(Vector2(6.0, 6.0), 0.3)
	_foam.position.y = 0.04
	add_child(_foam)
	add_child(_wake)


## Comes down along the line from here through [param at].
func slam(at: Vector3, sticks: bool) -> void:
	_face(at)
	# Or for a frame it is drawn sliding over from where it last stood.
	reset_physics_interpolation()
	may_stick = sticks
	_enter(Act.RAISED)
	cue.emit(&"slam_warns", along(0.5))


## Goes round by [param degrees], starting from where it lies now.
func sweep(from_degrees: float, degrees: float) -> void:
	_from_yaw = deg_to_rad(from_degrees)
	_by = deg_to_rad(degrees)
	rotation.y = _from_yaw
	reset_physics_interpolation()
	_enter(Act.SWEEPING)
	cue.emit(&"sweep_warns", along(0.6))


## Back under the water, whatever it was doing.
func leave(at_once: bool = false) -> void:
	if at_once:
		act = Act.AWAY
		hide()
		_set_target(false)
		_body.process_mode = Node.PROCESS_MODE_DISABLED
	elif act != Act.AWAY and act != Act.LEAVING:
		_enter(Act.LEAVING)


func is_away() -> bool:
	return act == Act.AWAY


func can_be_cut() -> bool:
	return act == Act.STUCK


## Every one that [param cut] from [param who] reaches. Returns the one it bit, or null.
static func swept(who: Player3D, cut: KnifeCut) -> GulletTendril:
	var hit: GulletTendril = null
	for node: Node in who.get_tree().get_nodes_in_group(GROUP):
		var arm: GulletTendril = node as GulletTendril
		if arm != null and arm.can_be_cut() and arm.is_in_reach(who, cut):
			arm.take_cut()
			hit = arm
	return hit


func is_in_reach(who: Player3D, cut: KnifeCut) -> bool:
	var near: Vector3 = nearest(who.global_position)
	return Duellist.in_reach(who.global_position, who.facing, near, cut.reach + THICK,
			cut.arc_degrees) or near.distance_to(who.global_position) < THICK + 0.35


func take_cut() -> void:
	cuts_left -= 1
	cue.emit(&"cut", nearest(player.global_position))
	if cuts_left > 0:
		_moves.play(&"flinch", 0.03)
		_moves.queue(&"stuck")
		return
	_enter(Act.BACKING)
	cut_loose.emit()


## The point along it, on the ground, nearest to [param at].
func nearest(at: Vector3) -> Vector3:
	var a: Vector3 = global_position
	var b: Vector3 = along(1.0)
	a.y = 0.0
	b.y = 0.0
	var found: Vector3 = Geometry3D.get_closest_point_to_segment(Vector3(at.x, 0, at.z), a, b)
	return Vector3(found.x, at.y, found.z)


func along(share: float) -> Vector3:
	return global_position - global_basis.z.normalized() * LONG * share


func lock_point() -> Vector3:
	return nearest(player.global_position) + Vector3.UP * 0.6


func lock_sign() -> LockOn.Sign:
	return LockOn.Sign.STRIKE


func _face(at: Vector3) -> void:
	var way: Vector3 = (at - global_position).slide(Vector3.UP)
	if way.length() > 0.5:
		global_rotation = Vector3(0, atan2(-way.x, -way.z), 0)


func _enter(next: Act) -> void:
	act = next
	clock = 0.0
	_done = false
	_set_target(next == Act.STUCK)
	if next == Act.STUCK:
		cuts_left = CUTS
		_heaved = 0
		stuck.emit()
	visible = next != Act.AWAY
	_body.process_mode = Node.PROCESS_MODE_INHERIT if next in [Act.STUCK, Act.DOWN] else Node.PROCESS_MODE_DISABLED
	_play()
	if next == Act.AWAY:
		finished.emit()


func _set_target(on: bool) -> void:
	if on:
		add_to_group(LockOn.GROUP)
		add_to_group(GROUP)
	else:
		if is_in_group(LockOn.GROUP):
			remove_from_group(LockOn.GROUP)
		if is_in_group(GROUP):
			remove_from_group(GROUP)


func _physics_process(delta: float) -> void:
	if act == Act.AWAY:
		return
	clock += delta
	match act:
		Act.RAISED:
			if clock >= SLAM_TELL:
				_enter(Act.FALLING)
		Act.FALLING:
			if clock >= FALL:
				var hit: bool = _touches(THICK + 0.32, 2.0) and strikes.call(self, 2)
				cue.emit(&"slams", nearest(player.global_position))
				landed.emit(hit)
				_enter(Act.STUCK if may_stick and not hit else Act.DOWN)
		Act.DOWN:
			if clock >= LIES:
				_enter(Act.LEAVING)
		Act.STUCK:
			if clock >= 0.3 + STRUGGLES * _heaved:
				_heaved += 1
				cue.emit(&"struggles", nearest(player.global_position))
			if clock >= STICKS:
				cue.emit(&"pulls_free", along(0.5))
				_enter(Act.LEAVING)
				pulled_free.emit()
		Act.BACKING, Act.LEAVING:
			if clock >= 1.1:
				_enter(Act.AWAY)
		Act.SWEEPING:
			var t: float = clampf((clock - SWEEP_TELL) / SWEEP_TIME, 0.0, 1.0)
			if t > 0.0 and not _done:
				_done = true
				cue.emit(&"sweeps", along(0.6))
				_swept = false
			rotation.y = _from_yaw + _by * smoothstep(0.0, 1.0, t)
			if t > 0.06 and t < 0.94 and not _swept and _touches(THICK + 0.2, OVER):
				_swept = strikes.call(self, 1)
			if clock >= SWEEP_TELL + SWEEP_TIME + 0.3:
				_enter(Act.LEAVING)


func _touches(near: float, below: float) -> bool:
	var at: Vector3 = player.global_position
	return at.y - global_position.y < below and nearest(at).distance_to(at) < near


func _process(_delta: float) -> void:
	if act == Act.AWAY:
		return
	var dark: float = 0.0
	if act == Act.RAISED:
		dark = smoothstep(0.1, SLAM_TELL, clock) * 0.75
	elif act == Act.FALLING:
		dark = 0.75
	_wake.emitting = act == Act.SWEEPING
	(_shadow.material_override as StandardMaterial3D).albedo_color.a = dark
	_shadow.position.y = 0.04
	(_foam.material_override as ShaderMaterial).set_shader_parameter(&"much", smoothstep(0.0, 0.4, clock) * 0.8 if act == Act.RAISED else 0.8)


# The clips are as long as the acts they belong to: tools/gullet/build_arm.py has the same times.
func _play() -> void:
	match act:
		Act.RAISED:
			_moves.play(&"slam_warns", 0.0)
		Act.FALLING:
			_moves.play(&"slams", 0.02)
		Act.STUCK:
			_spray.restart()
			_moves.play(&"stuck", 0.25)
		Act.DOWN:
			_spray.restart()
		Act.BACKING:
			_moves.play(&"hurt", 0.05)
		Act.LEAVING:
			_moves.play(&"leaves", 0.2)
			cue.emit(&"slips_off", along(0.6))
		Act.SWEEPING:
			var way: String = "l" if _by > 0.0 else "r"
			_moves.play("sweep_warns_" + way, 0.0)
			_moves.queue("sweeps_" + way)
	# At once, or for a frame it stands as it was left.
	_moves.advance(0.0)
