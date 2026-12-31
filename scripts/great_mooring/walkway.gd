@tool
extends "res://scripts/great_mooring/blockout.gd"
## The same chords set the deck edges, posts, and continuous guard colliders.

const BRIDGE: String = "res://assets/third_party/tripo/great_mooring/millbridge.glb"
const COUNT: int = 48
const RADIUS: float = 13.5
const HALF: float = 1.8
## The ways out: which chord each leaves from, and how far out it runs.
const WAYS: Dictionary[int, float] = {0: 27.0, 6: 21.4, 14: 17.9, 34: 21.4, 40: 21.4}
## The one gap in the inner rail, over the deep water under the wheel.
const GATE: int = 29


func build() -> void:
	set_meta(&"step_surface", "wood")
	for i: int in COUNT:
		var a: Basis = Basis(Vector3.UP, TAU * i / COUNT)
		var b: Basis = Basis(Vector3.UP, TAU * (i + 1) / COUNT)
		var axes: Basis = Basis(Vector3.UP, TAU * (i + 0.5) / COUNT)
		var chord: float = 2.0 * sin(PI / COUNT)
		var middle: Vector3 = (a.z + b.z) * 0.5
		_boards(middle * RADIUS + Vector3.DOWN * 0.212,
				Vector3(chord * (RADIUS + HALF) + 0.025, 0.42, HALF * 2.0), axes)
		for side: float in [-1.0, 1.0]:
			var r: float = RADIUS + side * HALF
			span(a.z * r + Vector3.DOWN * 0.39, b.z * r + Vector3.DOWN * 0.39,
					0.22, 0.44, END)
			if side < 0 and i != GATE or side > 0 and i not in WAYS \
					and (i + 1) % COUNT not in WAYS:
				_rail(a.z * r, b.z * r)
			if i % 3 == 0 and side < 0:
				var base: Vector3 = a.z * (r + 1.8)
				block(base + Vector3.DOWN * 5.5, Vector3(0.56, 10.0, 0.56), END, a)
				# Each stands in a stone shoe on the well's floor, and is bound twice.
				block(base + Vector3.DOWN * 6.78, Vector3(0.86, 0.5, 0.86), STONE, a)
				for down: float in [6.2, 4.3]:
					block(base + Vector3.DOWN * down, Vector3(0.61, 0.13, 0.61), IRON, a)
				for s: float in [-1.0, 1.0]:
					span(base + Vector3.DOWN * 3.5,
							base + a.x * s * 2.8 + Vector3.DOWN * 0.48, 0.36, 0.36, OAK)
	for way: int in WAYS:
		_bridge(way, WAYS[way])


func _bridge(index: int, end: float) -> void:
	var axes: Basis = Basis(Vector3.UP, TAU * index / COUNT)
	var start: float = 15.0
	var center: Vector3 = axes.z * ((start + end) * 0.5)
	# The rail and deck are one mesh. Its walking surface is 0.049 below
	# the origin in model space. Keep the collision continuous at both joins.
	if index == 0 and _entry_span(center):
		barrier(center + Vector3.DOWN * 0.24, Vector3(4.0, 0.48, end - start), axes)
		for side: float in [-1.0, 1.0]:
			barrier(center + Vector3(side * 1.99, 0.93, 0), Vector3(0.14, 1.94, 12.06))
		return
	var panels: int = ceili((end - start) / 3.0)
	var length: float = (end - start) / panels
	for i: int in panels:
		var offset_z: float = (i + 0.5 - panels * 0.5) * length
		_boards(center + axes.z * offset_z + Vector3.DOWN * 0.24,
				Vector3(4.0, 0.48, length), axes, false)
	barrier(center + Vector3.DOWN * 0.24, Vector3(4.0, 0.48, end - start), axes)
	for side: float in [-1.0, 1.0]:
		var offset: Vector3 = axes.x * side * 1.99
		var count: int = ceili((end - start) / 2.0)
		for i: int in count:
			var p: Vector3 = axes.z * lerpf(start, end, float(i) / count)
			var q: Vector3 = axes.z * lerpf(start, end, float(i + 1) / count)
			_rail(p + offset, q + offset)


func _boards(at: Vector3, size: Vector3, axes: Basis, solid: bool = true) -> void:
	if solid:
		barrier(at, size, axes)
	if fit(MODEL_DECK, at + Vector3.UP * (size.y * 0.5 - 0.07),
			Vector3(size.x + 0.02, 0.14, size.z + 0.02), axes):
		block(at + Vector3.DOWN * 0.06, size - Vector3.UP * 0.12, END, axes)
	else:
		block(at, size, BOARD, axes)


func _rail(a: Vector3, b: Vector3) -> void:
	var face: Basis = Basis.looking_at(b - a)
	var rail: Basis = face * Basis(Vector3.UP, PI / 2.0)
	if not fit(MODEL_RAIL, (a + b) * 0.5 + Vector3.UP * 0.49,
			Vector3(a.distance_to(b) + 0.16, 1.11, 0.21), rail):
		block(a + Vector3.UP * 0.46, Vector3(0.195, 1.14, 0.195), END, face)
		block(a + Vector3.UP * 1.04, Vector3(0.225, 0.056, 0.225), OAK, face)
		for h: float in [0.13, 0.9]:
			block(a + Vector3.UP * h, Vector3(0.212, 0.135, 0.212), IRON, face)
			for side: float in [-1.0, 1.0]:
				var pin: Vector3 = a + Vector3.UP * h + face.x * side * 0.109
				block(pin, Vector3(0.018, 0.04, 0.04), GOLD, face)
		if sin(a.x * 7 + a.z * 3) > 0.45:
			moss(a + Vector3.UP * 0.36 + face.x * 0.06, 0.37, 0.41,
					face.rotated(Vector3.UP, PI / 2))
		for h: float in [0.32, 0.9]:
			span(a + Vector3.UP * h, b + Vector3.UP * h, 0.135, 0.135, OAK)
	var axes: Basis = Basis.looking_at(b - a)
	barrier((a + b) * 0.5 + Vector3.UP * 0.93, Vector3(0.14, 1.94, a.distance_to(b) + 0.06),
			axes)


func _entry_span(center: Vector3) -> bool:
	var span_model: Node3D = prop(BRIDGE, center + Vector3.UP * 0.372,
			Vector3(12.0, 7.6, 12.45), PI / 2.0)
	if not span_model:
		return false
	# The oak at the mouth of the cave is dark with spray.
	for child: Node in span_model.find_children("*", "MeshInstance3D", true, false):
		var wood: MeshInstance3D = child as MeshInstance3D
		var base: StandardMaterial3D = wood.get_active_material(0) as StandardMaterial3D
		if base:
			var damp: StandardMaterial3D = base.duplicate() as StandardMaterial3D
			damp.albedo_color = Color("a6b6c4")
			damp.roughness = 0.86
			damp.metallic_specular = 0.24
			wood.material_override = damp
	return true
