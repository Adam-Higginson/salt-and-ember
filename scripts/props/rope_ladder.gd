@tool
class_name RopeLadder
extends Node3D
## A rope ladder hung over the ship's side (#231): two ropes hooked over the
## top edge of the hull, wooden rungs between them, hugging the hull's curve
## all the way down and trailing into the sea. The ship finds you with it
## already over the side, and you climb it in a short cutscene.
##
## It's a greybox built in code from the [HullOutline], the measured shape of
## the hull, so it follows the planking wherever along the ship it hangs
## ([member at_z]) and needs no art. Put it in the ship's own space (a child
## of the ship, or of something that follows it): its own transform is left
## alone. The rungs that hang free of the hull, near the water, sway a
## little, as if the sea were tugging at them. A cutscene climbs it with
## [method climb_point].

## The ropes' thickness, in metres.
const ROPE_RADIUS: float = 0.022
## Below this height (ship y, metres) the ladder hangs free of the hull and
## sways.
const SWAY_FROM: float = 1.6

## The hull it hangs on: the measured outline of the ship's hull.
@export var outline: HullOutline:
	set(value):
		outline = value
		_build_later()
## Where along the ship it hangs, in metres (ship z; the bow is -z).
@export var at_z: float = 6.0:
	set(value):
		at_z = value
		_build_later()
## Which side: starboard (the ship's right, +x) or, unticked, port.
@export var starboard: bool = true:
	set(value):
		starboard = value
		_build_later()
## How far the ladder's ends trail below the waterline, in metres.
@export var below_water: float = 0.9:
	set(value):
		below_water = value
		_build_later()
## How far apart the rungs are, in metres.
@export var rung_spacing: float = 0.34:
	set(value):
		rung_spacing = maxf(value, 0.15)
		_build_later()
## How wide the ladder is between its ropes, in metres.
@export var width: float = 0.5:
	set(value):
		width = value
		_build_later()
## How far the ropes stand off the planking, in metres.
@export var standoff: float = 0.07:
	set(value):
		standoff = value
		_build_later()
## How far the lowest rungs swing out, in metres, and how many seconds a
## swing takes.
@export var sway: float = 0.12
@export var sway_seconds: float = 3.4
## What the ropes and the rungs are made of.
@export var rope_material: Material:
	set(value):
		rope_material = value
		_build_later()
@export var rung_material: Material:
	set(value):
		rung_material = value
		_build_later()

# Where each rung's middle is, from the top down, in this node's space,
# before any sway.
var _rungs: PackedVector3Array = PackedVector3Array()
# Where each rung is now, swayed, in this node's space. (A MultiMesh's copies
# live in the renderer, so they can't be read back from it.)
var _placed: PackedVector3Array = PackedVector3Array()
var _rope_mesh: MultiMeshInstance3D = null
var _rung_mesh: MultiMeshInstance3D = null
var _time: float = 0.0
# A gust still dying down: how far it threw the ladder, how long it lasts, and
# the seconds since.
var _gust: float = 0.0
var _gust_seconds: float = 1.0
var _gust_age: float = 0.0
var _queued: bool = false


func _ready() -> void:
	_build()


## On physics ticks: the project interpolates between them, MultiMeshes too,
## so their copies must only be moved on a tick.
func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or (sway <= 0.0 and _gust <= 0.0) or _rungs.is_empty() or not is_visible_in_tree():
		return
	_time += delta
	_gust_age += delta
	if _gust_age >= _gust_seconds:
		_gust = 0.0
	_place(_swing())


## Throws the whole ladder out from the hull, [param metres] at its foot, to swing
## and settle over [param seconds].
func gust(metres: float = 0.45, seconds: float = 6.0) -> void:
	_gust = metres
	_gust_seconds = maxf(seconds, 0.1)
	_gust_age = 0.0


## How many rungs it has.
func rung_count() -> int:
	return _rungs.size()


## Which way is away from the hull, in the world: the way someone on the
## ladder has their back to.
func outward() -> Vector3:
	var side: Vector3 = Vector3.RIGHT if starboard else Vector3.LEFT
	return (global_basis * side).normalized()


## Where the hook at the top is, in the world: the ladder's middle, just over
## the hull's top edge.
func top_point() -> Vector3:
	return to_global(_hook())


## A point up the ladder's middle, in the world: [param share] 0 is the rung
## at the waterline, 1 the top edge of the hull. In between it follows the
## rungs (and so the hull's curve).
func climb_point(share: float) -> Vector3:
	var path: PackedVector3Array = _climb_path()
	if path.is_empty():
		return global_position
	if path.size() == 1:
		return to_global(path[0])
	var along: float = clampf(share, 0.0, 1.0) * float(path.size() - 1)
	var below: int = mini(floori(along), path.size() - 2)
	return to_global(path[below].lerp(path[below + 1], along - float(below)))


## The rungs' middles, in this node's space, from the top down (as built,
## without sway). For tests and tools.
func rung_points() -> PackedVector3Array:
	return _rungs


## Where the rungs' middles are now, swaying, in this node's space, from the
## top down.
func swayed_points() -> PackedVector3Array:
	return _placed


# The ladder's middle from the waterline up to the hook, in this node's space.
func _climb_path() -> PackedVector3Array:
	var path: PackedVector3Array = PackedVector3Array()
	for i: int in range(_rungs.size() - 1, -1, -1):
		if _rungs[i].y >= 0.0:
			path.append(_rungs[i])
	path.append(_hook())
	return path


# Just over the hull's top edge, where the ropes are made fast.
func _hook() -> Vector3:
	var rim: float = outline.rim_at(at_z) if outline != null else 7.0
	return Vector3(_side() * (_width_at(rim - 0.05) - 0.12), rim + 0.06, at_z)


func _side() -> float:
	return 1.0 if starboard else -1.0


# How far the hull's outside stands from the middle at height [param y]
# (ship y): the outline's measure, or near enough where it has none (above
# the edge, or under the water, where it wasn't measured).
func _width_at(y: float) -> float:
	if outline == null:
		return 6.8
	var measured: float = outline.half_width_at(at_z, maxf(y, outline.low_y))
	var step: float = 0.0
	while measured <= 0.0 and step < 2.0:
		step += 0.25
		measured = outline.half_width_at(at_z, maxf(y - step, outline.low_y))
	return measured if measured > 0.0 else 6.8


func _build_later() -> void:
	if not is_inside_tree() or _queued:
		return
	_queued = true
	(func() -> void:
		_queued = false
		_build()).call_deferred()


func _build() -> void:
	_rungs.clear()
	var hook: Vector3 = _hook()
	var y: float = hook.y - 0.32
	# Below the lowest height measured (the waterline) the hull's width is
	# the waterline's, so the last rungs hang straight down off it.
	while y > -below_water:
		_rungs.append(Vector3(_side() * (_width_at(y) + standoff), y, at_z))
		y -= rung_spacing
	_make_meshes()
	_place(PackedFloat32Array())


func _make_meshes() -> void:
	if _rope_mesh == null:
		_rope_mesh = MultiMeshInstance3D.new()
		_rope_mesh.name = "Ropes"
		add_child(_rope_mesh, false, Node.INTERNAL_MODE_FRONT)
	if _rung_mesh == null:
		_rung_mesh = MultiMeshInstance3D.new()
		_rung_mesh.name = "Rungs"
		add_child(_rung_mesh, false, Node.INTERNAL_MODE_FRONT)
	var rope: CylinderMesh = CylinderMesh.new()
	rope.top_radius = ROPE_RADIUS
	rope.bottom_radius = ROPE_RADIUS
	rope.height = 1.0
	rope.radial_segments = 6
	rope.rings = 1
	var ropes: MultiMesh = MultiMesh.new()
	ropes.transform_format = MultiMesh.TRANSFORM_3D
	ropes.mesh = rope
	# Two ropes, each from the hook to every rung and on past the last.
	ropes.instance_count = 2 * (_rungs.size() + 1)
	_rope_mesh.multimesh = ropes
	_rope_mesh.material_override = rope_material
	# The rungs run along the ship, between the two ropes.
	var rung: BoxMesh = BoxMesh.new()
	rung.size = Vector3(0.05, 0.045, width + 0.06)
	var rungs: MultiMesh = MultiMesh.new()
	rungs.transform_format = MultiMesh.TRANSFORM_3D
	rungs.mesh = rung
	rungs.instance_count = _rungs.size()
	_rung_mesh.multimesh = rungs
	_rung_mesh.material_override = rung_material


# How far each rung is swung out from the hull just now, in metres.
func _swing() -> PackedFloat32Array:
	var swung: PackedFloat32Array = PackedFloat32Array()
	swung.resize(_rungs.size())
	var phase: float = TAU * _time / maxf(sway_seconds, 0.1)
	for i: int in _rungs.size():
		var free: float = clampf((SWAY_FROM - _rungs[i].y) / SWAY_FROM, 0.0, 1.5)
		swung[i] = sway * free * (0.5 + 0.5 * sin(phase - float(i) * 0.4))
		if _gust > 0.0:
			# It hangs from its top, and the hull is only ever on the one side.
			var hung: float = float(i) / maxf(float(_rungs.size() - 1), 1.0)
			var left: float = 1.0 - _gust_age / _gust_seconds
			swung[i] += _gust * hung * left * left * absf(sin(TAU * _gust_age / 3.0 - hung * 0.5)) \
					* smoothstep(0.0, 0.4, _gust_age)
	return swung


# Lays the rungs and the ropes between them, each rung [param swung] metres
# out from where it was built (none if empty).
func _place(swung: PackedFloat32Array) -> void:
	if _rope_mesh == null or _rope_mesh.multimesh == null:
		return
	var half: float = width * 0.5
	var points: PackedVector3Array = PackedVector3Array()
	points.append(_hook())
	for i: int in _rungs.size():
		var out: float = swung[i] if i < swung.size() else 0.0
		points.append(_rungs[i] + Vector3(_side() * out, 0.0, 0.0))
	_placed = points.slice(1)
	for i: int in _rungs.size():
		_rung_mesh.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, points[i + 1]))
	var index: int = 0
	for side: float in PackedFloat32Array([-1.0, 1.0]):
		var along: Vector3 = Vector3(0.0, 0.0, side * half)
		for i: int in points.size():
			var from: Vector3 = points[i] + along
			# The last length hangs a little past the bottom rung.
			var to: Vector3 = points[i + 1] + along if i + 1 < points.size() \
					else from + Vector3.DOWN * 0.3
			_rope_mesh.multimesh.set_instance_transform(index, _segment(from, to))
			index += 1


# A unit cylinder (1 m along its y) stretched from [param from] to [param to].
static func _segment(from: Vector3, to: Vector3) -> Transform3D:
	var span: Vector3 = to - from
	var length: float = span.length()
	if length < 0.0001:
		return Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 0.0001, 1.0)), from)
	var up: Vector3 = span / length
	var side: Vector3 = up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	var back: Vector3 = side.cross(up).normalized()
	return Transform3D(Basis(side, up * length, back), from + span * 0.5)
