@tool
extends "res://scripts/great_mooring/blockout.gd"
## The wheel pit was cut out of the cliff. The two tiers of masonry stop
## at the rock roof, leaving the galleries recessed in the wall.

const Portal = preload("res://scripts/great_mooring/route.gd")
const MillPool = preload("res://scripts/great_mooring/mill_pool.gd")
const ARCADE: String = "res://assets/third_party/tripo/great_mooring/millbay.glb"
const UPPER_FLOOR: float = 6.55


func build() -> void:
	MillPool.build(self)
	_arcade(false)
	_arcade(true)
	_entrance()
	_aqueduct()


func _arcade(upper: bool) -> void:
	if upper and ResourceLoader.exists(ARCADE):
		_upper_walk()
		return
	# The lower bays line up with the four doors. The upper arches have a
	# tighter rhythm and share an uninterrupted maintenance walk.
	var count: int = 32 if upper else 24
	var step: float = TAU / count
	var floor_y: float = UPPER_FLOOR if upper else -0.62
	var crown: float = 11.75 if upper else UPPER_FLOOR
	var radius: float = 1.55 if upper else 2.15
	var width: float = 0.45 if upper else 0.58
	var spring: float = crown - radius - width - 0.4
	var arch_mesh: ArrayMesh = Portal.arch_stones(radius, width, 1.36, 11)
	var length: float = 39.3 * tan(step / 2.0)
	for i: int in count:
		var axes: Basis = Basis(Vector3.UP, PI + i * step)
		var wall: Vector3 = -axes.z * 19.65
		var lip: Vector3 = wall + axes.z * 1.1 + Vector3.UP * crown
		block(lip - axes.z * 1.28 + Vector3.DOWN * 0.21,
				Vector3(length + 0.06, 0.42, 2.6), STONE, axes)
		block(lip - axes.z * 0.53 + Vector3.DOWN * 0.41,
				Vector3(length - 0.16, 0.14, 0.91), DARK, axes)
		_railing(axes, lip, step)
		if i % 4 == 2 or i % 7 == 1:
			moss(lip + axes.x * 0.47, 1.72, 0.63, axes)
		if not upper and i in [0, 1, 3, 7, 17, 20, 23]:
			continue
		var bottom: float = floor_y if upper else -2.95
		var height: float = crown - bottom - 0.33
		if fit(MODEL_ARCH, wall + Vector3.UP * (bottom + height * 0.5),
				Vector3(length + 0.14, height, 1.52), axes):
			continue
		var arch: MeshInstance3D = MeshInstance3D.new()
		arch.mesh = arch_mesh
		arch.transform = Transform3D(axes, wall + Vector3.UP * spring)
		add_child(arch)
		var pillar: Basis = axes * Basis(Vector3.UP, step * 0.5)
		var axis: Vector3 = -pillar.z * 20.41
		var courses: int = 5 if upper else 10
		var base: float = floor_y if upper else -3.0
		var rise: float = (spring - base) / courses
		for j: int in courses:
			var centre: Vector3 = axis + Vector3.UP * (base + rise * (j + 0.5))
			block(centre, Vector3(length - 2 * radius + 0.06, rise - 0.015, 1.54), STONE, pillar)
		block(axis + Vector3.UP * spring, Vector3(width * 2.36, 0.15, 1.72), STONE, pillar)
		# Fill the spandrels behind the ring without closing the arch opening.
		for side: float in [-1, 1]:
			for j: int in 7:
				var x: float = radius * (j + 0.5) / 7.0
				var low: float = spring + sqrt(radius * radius - x * x) + 0.16
				var middle: Vector3 = wall + axes.x * side * x + Vector3.UP * (low + crown) * 0.5
				block(middle - axes.z * 0.57, Vector3(radius / 7.0, crown - low, 0.85), DARK, axes)
		block(axis + Vector3.UP * (spring + crown) * 0.5 - pillar.z * 0.15,
				Vector3(length - 2 * radius + 0.12, crown - spring, 1.4), DARK, pillar)
		if (i + (1 if upper else 2)) % 5 == 0:
			var niche: Vector3 = wall - axes.z * 1.11 + Vector3.UP * (floor_y + 2.1)
			block(niche - axes.z * 0.3, Vector3(0.8, 1.36, 0.12), END, axes)
			_lamp(niche, 4.2)


func _upper_walk() -> void:
	# A deeper ledge on the workshop side pushes the lanterns out of shadow.
	for i: int in 13:
		var angle: float = TAU * i / 13.0
		var inward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, angle)
		var centre: Vector3 = -inward * (20.09 + sin(i * 4.1) * 0.18)
		centre.y = 8.91
		var bay: Node3D = prop(ARCADE, centre, Vector3.ONE * 10.17, angle + PI / 2)
		if bay:
			for part: Node in bay.find_children("*", "MeshInstance3D", true, false):
				_dampen(part as MeshInstance3D, MODEL_ARCH + "/bay")
		if i % 3 != 1:
			var lantern: Vector3 = centre + inward * 1.72 + Vector3.DOWN * 0.25
			_lamp(lantern, 5.4)
			drum(lantern + Vector3.UP * 1.27, 0.025, 1.42, IRON)


func _railing(axes: Basis, lip: Vector3, step: float) -> void:
	var length: float = 2.0 * 18.83 * tan(step * 0.5)
	var centre: Vector3 = lip - axes.z * 0.28
	if fit(MODEL_RAIL, centre + Vector3.UP * 0.51, Vector3(length + 0.11, 1.1, 0.18), axes):
		return
	for i: int in 2:
		var base: Vector3 = centre - axes.x * length * i * 0.5
		block(base + Vector3.UP * 0.51, Vector3(0.12, 1.04, 0.12), END, axes)
		block(base + Vector3.UP * 1.03, Vector3(0.16, 0.07, 0.16), IRON, axes)
	for h: float in [0.41, 0.89]:
		block(centre + Vector3.UP * h, Vector3(length + 0.03, 0.09, 0.09), OAK, axes)


func _entrance() -> void:
	for side: float in [-1.0, 1.0]:
		block(Vector3(side * 5.68, 2.8, 23.7), Vector3(2, 6, 7), STONE, Basis.IDENTITY, true)
		block(Vector3(side * 3.46, -1.59, 23), Vector3(2.96, 3.14, 8.26), DARK)
		var post: Vector3 = Vector3(side * 3.76, 0, 19.0)
		if not prop(MODEL_OAK, post + Vector3.UP * 2.9, Vector3(3.46, 5.8, 3.6)):
			block(post + Vector3.UP * 2.9, Vector3(0.51, 5.8, 0.56), OAK)
		block(post + Vector3.UP * 0.28, Vector3(0.59, 0.62, 0.61), DARK)
		block(post + Vector3.UP * 0.64, Vector3(0.54, 0.14, 0.58), IRON)
		moss(post + Vector3(0, 0.59, 0.3), 0.42, 0.23)
		moss(post + Vector3(-side * 0.17, 1.23, 0.31), 0.31, 0.4)
		for y: float in [0.92, 4.24]:
			var belt: Vector3 = post + Vector3.UP * y
			block(belt, Vector3(0.55, 0.178, 0.6), IRON)
			for edge: float in [-1, 1]:
				var bolt: Vector3 = belt + Vector3(edge * 0.16, 0, 0.302)
				block(bolt, Vector3(0.052, 0.052, 0.03), GOLD, Basis(Vector3.BACK, 0.78))
				block(belt + Vector3(-side * 0.276, 0, edge * 0.17),
						Vector3(0.033, 0.062, 0.062), GOLD, Basis(Vector3.RIGHT, 0.78))
		span(post + Vector3.UP * 4.28, Vector3(side * 2.36, 5.5, 19.0), 0.42, 0.4, OAK)
		# The eyelets stand proud of the post so the light picks up their silhouettes.
		var hook: Vector3 = Vector3(side * 3.56, 3.48, 19.33)
		block(hook + Vector3(0, 0.135, -0.055), Vector3(0.104, 0.165, 0.14), GOLD)
		drum(hook + Vector3(0, 0.16, 0.025), 0.022, 0.036, IRON, Vector3.BACK)
		forged_ring(hook, 0.221, Vector3.BACK)
		_lamp(Vector3(side * 4.28, 2.45, 22.6), 5.0)
	block(Vector3(0, 5.9, 23.2), Vector3(11, 0.8, 8), END, Basis.IDENTITY, true)
	for side: float in [-1, 1]:
		block(Vector3(side * 3.5, 2.75, 27.1), Vector3(3, 5.5, 0.5), DARK, Basis.IDENTITY, true)
		# Boards of every width with iron across them, both sides of it.
		var from: float = 2.02
		for i: int in 6:
			var wide: float = [0.52, 0.44, 0.58, 0.4, 0.55, 0.47][i]
			var tall: float = 5.44 - 0.07 * absf(sin(i * 2.9 + side))
			var tint: Color = [OAK, BOARD, OAK, END, BOARD, OAK][i]
			block(Vector3(side * (from + wide * 0.5), tall * 0.5, 27.1), Vector3(wide - 0.025, tall, 0.56 + 0.05 * (i % 3)), tint)
			from += wide
		for y: float in [1.0, 3.9]:
			block(Vector3(side * 3.5, y, 27.1), Vector3(2.96, 0.17, 0.74), IRON)
			for i: int in 5:
				for face: float in [-1.0, 1.0]:
					drum(Vector3(side * (2.3 + i * 0.6), y, 27.1 + face * 0.38), 0.04, 0.04, END, Vector3.BACK)
	block(Vector3(0, 4.95, 27.1), Vector3(4, 1.38, 0.55), OAK, Basis.IDENTITY, true)


func _aqueduct() -> void:
	# From the head tank over the sluices, through the wall, to the wheel's far side.
	var from: Vector3 = Vector3(16.4, 13.3, 16.1)
	var to: Vector3 = Vector3(5.1, 12.7, 4.6)
	span(from, to, 2.6, 0.36, END)
	var across: Vector3 = (to - from).cross(Vector3.UP).normalized()
	for side: float in [-1.0, 1.0]:
		var edge: Vector3 = across * side * 1.25 + Vector3.UP * 0.5
		span(from + edge, to + edge, 0.2, 1.0, OAK)
	for t: float in [0.15, 0.5, 0.85]:
		var at: Vector3 = from.lerp(to, t)
		for side: float in [-1.0, 1.0]:
			# Hung from the rock, out of sight.
			block(at + across * side * 1.42 + Vector3.UP * 2.75, Vector3(0.14, 6.3, 0.14), IRON)
		# Under it from one to the other, and the channel sits on that.
		span(at - across * 1.52 + Vector3.DOWN * 0.3, at + across * 1.52 + Vector3.DOWN * 0.3, 0.2, 0.18, IRON)
