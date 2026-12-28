class_name PlantParting
extends Node
## Has ferns, flowers and undergrowth part as somebody runs through (#1154), and spring back
## behind them. It remembers where the feet have just been and tells the plants' materials
## (island_leaf.gdshader), as [method IslandGrass.push_from] does for the meadow.

## The feet went through leaves at [param at], going [param speed] metres a second.
signal brushed(at: Vector3, speed: float)

## How many footfalls the shader can take. Its array is the same size.
const SPOTS: int = 12
## How far apart they are remembered, in metres.
const STRIDE: float = 0.45
## How long a plant takes to settle again, in seconds.
const SETTLES: float = 1.5

## Metres between one rustle and the next, and how coarsely plants are remembered.
const RUSTLES: float = 1.7
const PATCH: float = 0.7

var walker: Node3D

var _paints: Array[ShaderMaterial] = []
var _trail: Array[Vector3] = []
var _ages: Array[float] = []
var _leafy: Dictionary[Vector3i, bool] = {}
var _last: Vector3 = Vector3.INF
var _through: float = 0.0


## How far over a plant still is, [param age] seconds after the foot has gone: from 1, down
## through a little of the other way, to nothing.
static func spring(age: float) -> float:
	return exp(-3.4 * age) * cos(7.5 * age) * (1.0 - smoothstep(SETTLES * 0.7, SETTLES, age))


## Has [param paint] part. [param lean] is how far over it goes: 1 is nearly flat.
func tend(paint: ShaderMaterial, lean: float) -> void:
	if paint in _paints:
		return
	paint.set_shader_parameter(&"parts", lean)
	_paints.append(paint)


## Remembers where the plants of [param drawn] stand, so going through them can be heard.
func grow(drawn: MultiMeshInstance3D) -> void:
	for i: int in drawn.multimesh.instance_count:
		plant(drawn.global_transform * drawn.multimesh.get_instance_transform(i).origin)


## Remembers a plant at [param at].
func plant(at: Vector3) -> void:
	_leafy[_patch(at)] = true


## Whether something grows about [param at].
func is_leafy(at: Vector3) -> bool:
	for lift: int in [-1, 0, 1]:
		if _leafy.has(_patch(at) + Vector3i(0, lift, 0)):
			return true
	return false


func _process(delta: float) -> void:
	if not is_instance_valid(walker):
		return
	step(delta, walker.global_position)
	_listen(delta, walker.global_position)


## Moves on by [param delta] seconds, with the feet now at [param at].
func step(delta: float, at: Vector3) -> void:
	for i: int in range(_ages.size() - 1, -1, -1):
		_ages[i] += delta
		if _ages[i] > SETTLES:
			_ages.remove_at(i)
			_trail.remove_at(i)
	if _trail.is_empty() or _trail[0].distance_to(at) > STRIDE:
		_trail.push_front(at)
		_ages.push_front(0.0)
		if _trail.size() > SPOTS - 1:
			_trail.pop_back()
			_ages.pop_back()
	elif _trail[0].distance_to(at) < 0.05:
		_ages[0] = 0.0
	var spots: PackedVector4Array = treads(at)
	for paint: ShaderMaterial in _paints:
		paint.set_shader_parameter(&"treads", spots)


## Where the plants are being pushed from, and how hard (w), the feet first.
func treads(at: Vector3) -> PackedVector4Array:
	var spots: PackedVector4Array = PackedVector4Array()
	spots.resize(SPOTS)
	spots[0] = Vector4(at.x, at.y, at.z, 1.0)
	for i: int in _trail.size():
		var was: Vector3 = _trail[i]
		spots[i + 1] = Vector4(was.x, was.y, was.z, spring(_ages[i]))
	return spots


# How far the feet have gone through leaves since the last rustle.
func _listen(delta: float, at: Vector3) -> void:
	var gone: float = _last.distance_to(at) if _last.is_finite() else 0.0
	_last = at
	# Carried off by a load or a scene, not walked.
	if gone > 2.0 or not is_leafy(at):
		return
	_through += gone
	if _through > RUSTLES:
		_through = 0.0
		brushed.emit(at, gone / maxf(delta, 0.001))


func _patch(at: Vector3) -> Vector3i:
	return Vector3i((at / PATCH).floor())


# Other places draw with the same materials, so they are left as they were found.
func _exit_tree() -> void:
	for paint: ShaderMaterial in _paints:
		paint.set_shader_parameter(&"parts", 0.0)
