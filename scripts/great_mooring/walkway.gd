@tool
extends "res://scripts/great_mooring/blockout.gd"
## The same chords set the deck edges, posts, and continuous guard colliders.

const COUNT: int = 48
const RADIUS: float = 13.5
const HALF: float = 1.8


func build() -> void:
	for i: int in COUNT:
		var a: Basis = Basis(Vector3.UP, TAU * i / COUNT)
		var b: Basis = Basis(Vector3.UP, TAU * (i + 1) / COUNT)
		var axes: Basis = Basis(Vector3.UP, TAU * (i + 0.5) / COUNT)
		var chord: float = 2.0 * sin(PI / COUNT)
		var middle: Vector3 = (a.z + b.z) * 0.5
		block(middle * RADIUS + Vector3.DOWN * 0.21,
				Vector3(chord * (RADIUS + HALF) + 0.025, 0.42, HALF * 2.0), BOARD, axes, true)
		for side: float in [-1.0, 1.0]:
			var r: float = RADIUS + side * HALF
			span(a.z * r + Vector3.DOWN * 0.39, b.z * r + Vector3.DOWN * 0.39,
					0.22, 0.44, END)
			if side < 0 or i not in [47, 0, 3, 4, 13, 14, 33, 34]:
				_rail(a.z * r, b.z * r)
			if i % 3 == 0 and side < 0:
				var base: Vector3 = a.z * (r + 1.8)
				block(base + Vector3.DOWN * 5.5, Vector3(0.56, 10.0, 0.56), END, a)
				for s: float in [-1.0, 1.0]:
					span(base + Vector3.DOWN * 3.5,
							base + a.x * s * 2.8 + Vector3.DOWN * 0.48, 0.36, 0.36, OAK)
	_bridge(0, 27.0)
	_bridge(4, 19.7)
	_bridge(14, 20.3)
	_bridge(34, 20.3)


func _bridge(index: int, end: float) -> void:
	var axes: Basis = Basis(Vector3.UP, TAU * index / COUNT)
	var start: float = 15.0
	var center: Vector3 = axes.z * ((start + end) * 0.5)
	block(center + Vector3.DOWN * 0.24, Vector3(4.0, 0.48, end - start), BOARD, axes, true)
	for side: float in [-1.0, 1.0]:
		var offset: Vector3 = axes.x * side * 1.99
		var count: int = ceili((end - start) / 2.0)
		for i: int in count:
			var p: Vector3 = axes.z * lerpf(start, end, float(i) / count)
			var q: Vector3 = axes.z * lerpf(start, end, float(i + 1) / count)
			_rail(p + offset, q + offset)
	barrier(axes.z * end + Vector3.UP * 1.5, Vector3(4.2, 3.0, 0.3), axes)


func _rail(a: Vector3, b: Vector3) -> void:
	block(a + Vector3.UP * 0.46, Vector3(0.18, 1.14, 0.18), END)
	for h: float in [0.32, 0.9]:
		span(a + Vector3.UP * h, b + Vector3.UP * h, 0.12, 0.13, OAK)
	var axes: Basis = Basis.looking_at(b - a)
	barrier((a + b) * 0.5 + Vector3.UP * 0.93, Vector3(0.14, 1.94, a.distance_to(b) + 0.06),
			axes)
