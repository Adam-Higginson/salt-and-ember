extends RefCounted
## World-space Verlet particles between two prescribed pins. The links feed
## out of the hand, so measure their spacing from the eye toward the wrist.

const SPANS: int = 16
const PITCH: float = 0.156
const CAPACITY: int = 160

var points: PackedVector3Array = PackedVector3Array()
var _previous: PackedVector3Array = PackedVector3Array()
var _wave: float = -1.0
var _incoming: Vector3
var _across: Vector3 = Vector3.RIGHT
var _lengths: PackedFloat32Array = PackedFloat32Array()


func clear() -> void:
	points.clear()
	_wave = -1.0
	_across = Vector3.RIGHT


func land(velocity: Vector3) -> void:
	_incoming = velocity.limit_length(14.0)
	_wave = 0.0


func advance(hand: Vector3, eye: Vector3, slack: float, ground: float, delta: float) -> void:
	if points.is_empty():
		for i: int in SPANS + 1:
			points.append(eye.lerp(hand, float(i) / SPANS))
		_previous = points.duplicate()
		_lengths.resize(SPANS + 1)
	var rest: float = (eye.distance_to(hand) + slack) / SPANS
	points[0] = eye
	points[SPANS] = hand
	for i: int in range(1, SPANS):
		var p: Vector3 = points[i]
		var velocity: Vector3 = (p - _previous[i]) * exp(-3.8 * delta)
		# Each span hits in turn from the buried eye back to the throwing arm.
		# Send a progressively smaller kick along the links, once per particle.
		if _wave >= 0.0:
			var u: float = float(i) / SPANS
			var arrival: float = u * 0.22
			if _wave <= arrival and arrival < _wave + delta:
				var spill: Vector3 = _incoming * 0.68 + Vector3.DOWN * 2.5
				spill += _incoming.cross(Vector3.UP) * sin(u * TAU) * 0.44
				velocity += spill * (1.0 - u) * delta
		_previous[i] = p
		points[i] = p + velocity + Vector3.DOWN * 14.0 * delta * delta
	if _wave >= 0.0:
		_wave += delta
		if _wave > 0.22:
			_wave = -1.0
	# Alternate direction so neither pin gets the entire length error.
	for iteration: int in 12:
		for j: int in SPANS:
			var i: int = j if iteration % 2 == 0 else SPANS - 1 - j
			var edge: Vector3 = points[i + 1] - points[i]
			var length: float = edge.length()
			if length < 0.0001:
				continue
			var correction: Vector3 = edge * (1.0 - rest / length)
			if i > 0:
				points[i] += correction * (1.0 if i == SPANS - 1 else 0.5)
			if i < SPANS - 1:
				points[i + 1] -= correction * (1.0 if i == 0 else 0.5)
		for i: int in range(1, SPANS):
			var p: Vector3 = points[i]
			if p.y < ground:
				var impact: Vector3 = p - _previous[i]
				p.y = ground
				points[i] = p
				_previous[i] = p - impact * Vector3(0.63, -0.32, 0.63)

	# A loaded chain can't keep bowing as the wrist hauls the catch.
	# Relax residual stretch without adding the correction to velocity.
	var tension: float = (1.0 - smoothstep(0.0, 0.13, slack)) * (1.0 - exp(-34.0 * delta))
	for i: int in range(1, SPANS):
		var target: Vector3 = eye.lerp(hand, float(i) / SPANS)
		target.y = maxf(target.y, ground)
		var shift: Vector3 = (target - points[i]) * tension
		points[i] += shift
		_previous[i] += shift


# Pin again after the skeleton updates, without integrating a second time.
func draw(mesh: MultiMesh, local: Transform3D, hand: Vector3, eye: Vector3) -> void:
	if points.is_empty():
		return
	points[0] = eye
	points[SPANS] = hand
	var length: float = 0.0
	for i: int in SPANS:
		length += points[i].distance_to(points[i + 1])
		_lengths[i + 1] = length
	var count: int = clampi(roundi(length / PITCH), 1, CAPACITY)
	mesh.visible_instance_count = count
	var span: int = 0
	var start: Vector3 = eye
	var across: Vector3 = _across
	for i: int in count:
		var to: float = length * (i + 1) / count
		while span < SPANS - 1 and _lengths[span + 1] < to:
			span += 1
		var fraction: float = (to - _lengths[span]) / maxf(0.00001,
				_lengths[span + 1] - _lengths[span])
		var end: Vector3 = points[span].lerp(points[span + 1], fraction)
		var edge: Vector3 = end - start
		var axis: Vector3 = edge.normalized() if edge.length() > 0.001 else Vector3.DOWN
		across = across.slide(axis)
		if across.length_squared() < 0.0001:
			across = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT)
		across = across.normalized()
		if i == 0:
			_across = across
		var axes: Basis = Basis(axis, across, axis.cross(across))
		var turn: float = (i % 2) * PI * 0.5 + 0.4
		var basis: Basis = axes * Basis(Vector3.RIGHT, turn) * Basis.from_scale(
				Vector3(maxf(0.6, edge.length() / PITCH * 1.55), 1, 1))
		mesh.set_instance_transform(i, local * Transform3D(basis, (start + end) * 0.5))
		start = end
