class_name FallingSpan
extends RefCounted
## A joint at either end of each link. Release travels down the span, then
## gravity, water drag and the distance between joints determine its shape.

signal ground_broken(point: Vector3)
signal struck_water(point: Vector3, speed: float)

const RELEASE_SECONDS: float = 6.2

var _points: PackedVector3Array
var _previous: PackedVector3Array
var _lengths: PackedFloat32Array
var _poses: Array[Transform3D] = []
var _axes: PackedVector3Array
var _age: float = 0.0
var _chain: HangingChain
var _released: int = 0
var _terrain: Terrain3D
var _caught: PackedFloat32Array


func _init(chain: HangingChain, terrain: Terrain3D) -> void:
	_chain = chain
	_terrain = terrain
	chain.set_physics_process(false)
	var count: int = chain.link_count()
	for i: int in count + 1:
		var point: Vector3 = chain.point_at(float(i) / count)
		_points.append(point)
		if i > 0:
			_lengths.append(point.distance_to(_points[i - 1]))
			_axes.append(_points[i - 1].direction_to(point))
			_poses.append(chain.multimesh.get_instance_transform(i - 1))
	_caught.resize(count)
	_previous = _points.duplicate()


func advance(delta: float) -> void:
	_age += delta
	var count: int = _lengths.size()
	# The submerged end holds. A sideways impulse curls the loose end.
	_released = mini(count, 1 + int(count * _age / RELEASE_SECONDS))
	for i: int in _released:
		var here: Vector3 = _points[i]
		var velocity: Vector3 = (here - _previous[i]) / delta
		_previous[i] = here
		var world: Vector3 = _chain.to_global(here)
		if _caught[i] == 0.0 and world.z > -10.0:
			var ground: float = GroundSnap.height_or_sea(_terrain, world.x, world.z)
			if ground > 0.5 and world.y < ground + 1.3:
				_caught[i] = _age + 0.32
				ground_broken.emit(Vector3(world.x, ground, world.z))
		if _caught[i] > _age:
			continue
		var underwater: bool = world.y < 0.0
		if underwater:
			velocity *= exp(-1.8 * delta)
		var push: float = sin(i * 0.28 + _age * 2.0) * 1.8
		_points[i] += velocity * delta + Vector3(push, -9.81, -1.4) * delta * delta
	for pass_index: int in 12:
		for i: int in _released:
			var offset: Vector3 = _points[i + 1] - _points[i]
			var correction: Vector3 = offset - offset.normalized() * _lengths[i]
			if _caught[i] > _age:
				continue
			if i + 1 == _released or _caught[i + 1] > _age:
				_points[i] += correction
			else:
				_points[i] += correction * 0.5
				_points[i + 1] -= correction * 0.5
	for i: int in _released:
		var point: Vector3 = _chain.to_global(_points[i])
		var last: Vector3 = _chain.to_global(_previous[i])
		if point.y <= 0.0 and last.y > 0.0 and _caught[i] == 0.0:
			struck_water.emit(point, (last.y - point.y) / delta)
		var along: Vector3 = _points[i].direction_to(_points[i + 1])
		var turn: Basis = Basis(Quaternion(_axes[i], along))
		var twist: float = 0.45 * sin(_age * 4.0 + i * 0.37)
		var free_time: float = _age - RELEASE_SECONDS * i / count
		turn = Basis(along, twist * smoothstep(0.0, 1.0, free_time)) * turn
		var pose: Transform3D = _poses[i]
		var centre: Vector3 = (_points[i] + _points[i + 1]) * 0.5
		var original: Vector3 = _chain.point_at((i + 0.5) / count)
		pose.origin = centre + turn * (pose.origin - original)
		pose.basis = turn * pose.basis
		_chain.multimesh.set_instance_transform(i, pose)
