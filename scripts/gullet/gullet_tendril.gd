class_name GulletTendril
extends Node3D
## One of the Gullet's long arms (#1180). It lies along its own -Z from where it leaves the water.
## [method slam] brings it down along a line, and [method sweep] takes it round at ankle height.
## A slam that hits nobody sticks, and then the knife can cut it.

signal landed(hit: bool)
signal stuck
signal cut_loose
signal finished
## Something to hear: &"slam_warns", &"sweep_warns", &"slams", &"sweeps", &"cut", &"pulls_free".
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
## How high your feet must be for a sweep to go under.
const OVER: float = 0.42
const CUTS: int = 3
const LINKS: int = 24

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
var _view: Node3D
var _shadow: MeshInstance3D
var _links: Array[Node3D] = []


func _ready() -> void:
	_view = Node3D.new()
	_view.name = "View"
	add_child(_view)
	_build()
	_shadow = MeshInstance3D.new()
	var strip: PlaneMesh = PlaneMesh.new()
	strip.size = Vector2(THICK * 2.6, LONG)
	strip.center_offset = Vector3(0, 0, -LONG / 2)
	_shadow.mesh = strip
	var ink: StandardMaterial3D = StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.albedo_color = Color(0.0, 0.01, 0.02, 0.0)
	_shadow.material_override = ink
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)
	hide()


func _build() -> void:
	var skin: StandardMaterial3D = StandardMaterial3D.new()
	skin.albedo_color = Color("59698a")
	skin.roughness = 0.35
	for i: int in LINKS:
		var link: MeshInstance3D = MeshInstance3D.new()
		var tube: CapsuleMesh = CapsuleMesh.new()
		tube.radius = lerpf(THICK, 0.14, i / float(LINKS - 1))
		tube.height = LONG / LINKS * 1.9
		link.mesh = tube
		link.material_override = skin
		_view.add_child(link)
		_links.append(link)


## Comes down along the line from here through [param at].
func slam(at: Vector3, sticks: bool) -> void:
	_face(at)
	may_stick = sticks
	_enter(Act.RAISED)
	cue.emit(&"slam_warns", along(0.5))


## Goes round by [param degrees], starting from where it lies now.
func sweep(from_degrees: float, degrees: float) -> void:
	_from_yaw = deg_to_rad(from_degrees)
	_by = deg_to_rad(degrees)
	rotation.y = _from_yaw
	_enter(Act.SWEEPING)
	cue.emit(&"sweep_warns", along(0.6))


## Back under the water, whatever it was doing.
func leave(at_once: bool = false) -> void:
	if at_once:
		act = Act.AWAY
		hide()
		_set_target(false)
	elif act != Act.AWAY and act != Act.LEAVING:
		_enter(Act.LEAVING)


func is_away() -> bool:
	return act == Act.AWAY


func can_be_cut() -> bool:
	return act == Act.STUCK


## Every one that [param cut] from [param who] reaches. Returns whether it bit.
static func swept(who: Player3D, cut: KnifeCut) -> bool:
	var hit: bool = false
	for node: Node in who.get_tree().get_nodes_in_group(GROUP):
		var arm: GulletTendril = node as GulletTendril
		if arm != null and arm.can_be_cut() and arm.is_in_reach(who, cut):
			arm.take_cut()
			hit = true
	return hit


func is_in_reach(who: Player3D, cut: KnifeCut) -> bool:
	var near: Vector3 = nearest(who.global_position)
	return Duellist.in_reach(who.global_position, who.facing, near, cut.reach + THICK,
			cut.arc_degrees) or near.distance_to(who.global_position) < THICK + 0.35


func take_cut() -> void:
	cuts_left -= 1
	cue.emit(&"cut", nearest(player.global_position))
	if cuts_left > 0:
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
		stuck.emit()
	visible = next != Act.AWAY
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
				var hit: bool = _touches(THICK + 0.32, 1.6) and strikes.call(self, 2)
				cue.emit(&"slams", nearest(player.global_position))
				landed.emit(hit)
				_enter(Act.STUCK if may_stick and not hit else Act.DOWN)
		Act.DOWN:
			if clock >= LIES:
				_enter(Act.LEAVING)
		Act.STUCK:
			if clock >= STICKS:
				cue.emit(&"pulls_free", along(0.5))
				_enter(Act.LEAVING)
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


var _swept: bool = false


func _touches(near: float, below: float) -> bool:
	var at: Vector3 = player.global_position
	return at.y - global_position.y < below + 0.5 and nearest(at).distance_to(at) < near


func _process(_delta: float) -> void:
	if act != Act.AWAY:
		_pose()


# The grey one: every link stands where the act puts it. The real arm plays its clips instead.
func _pose() -> void:
	var up: float = 0.0
	var flat: float = 0.0
	var sunk: float = 0.0
	match act:
		Act.RAISED:
			up = smoothstep(0.0, 0.7, clock)
			sunk = 1.0 - smoothstep(0.0, 0.35, clock)
		Act.FALLING:
			up = 1.0 - clampf(clock / FALL, 0.0, 1.0)
		Act.STUCK:
			flat = sin(clock * 21.0) * 0.06
		Act.BACKING:
			up = sin(minf(clock / 1.1, 1.0) * PI) * 0.7
			sunk = smoothstep(0.4, 1.1, clock)
		Act.LEAVING:
			sunk = smoothstep(0.0, 1.0, clock)
		Act.SWEEPING:
			sunk = 1.0 - smoothstep(0.0, 0.5, clock)
	var last: Vector3 = _shape_at(0.0, up, flat, sunk)
	for i: int in LINKS:
		var next: Vector3 = _shape_at((i + 1.0) / LINKS, up, flat, sunk)
		var way: Vector3 = next - last
		_links[i].position = (last + next) * 0.5
		_links[i].basis = Basis(Quaternion(Vector3.UP, way.normalized()))
		last = next
	var dark: float = 0.0
	if act == Act.RAISED:
		dark = smoothstep(0.1, SLAM_TELL, clock) * 0.75
	(_shadow.material_override as StandardMaterial3D).albedo_color.a = dark
	_shadow.position.y = 0.04 - global_position.y


func _shape_at(share: float, up: float, flat: float, sunk: float) -> Vector3:
	var angle: float = up * 1.15
	var out: float = share * LONG
	var bend: float = sin(share * 9.0 - clock * 3.0) * 0.5 * share * up
	return Vector3(sin(share * 14.0 + clock * 2.0) * 0.25 + flat,
			THICK * 0.8 + sin(angle) * out + sin(share * PI) * 0.5 - sunk * (4.0 + sin(angle) * out),
			-cos(angle) * out - bend)
