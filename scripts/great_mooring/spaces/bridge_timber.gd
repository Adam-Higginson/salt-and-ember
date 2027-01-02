extends Node3D
## One of the long timbers of the bridge that fell, with two of its boards still pegged to it and
## a turn of its rope round it. It is pale where it broke. The first lies over the pool's gold
## ring, where there is nothing to lose: whoever aims there hooks it, and learns what this wood
## does. The next has the great wheel fast.
##
## Along +Z it points the way it comes out.

const Space = preload("res://scripts/great_mooring/spaces/space.gd")
const HEMP: Shader = preload("res://shaders/great_mooring/hemp.gdshader")
const TURNS: int = 5

var loose: LooseEnd


## Lies from [param a] to [param b], in the coordinates of [param room], which it joins.
func lay(room: Space, a: Vector3, b: Vector3) -> void:
	transform = Transform3D(Basis.looking_at(a - b), (a + b) * 0.5)
	room.add_child(self)
	var long: float = a.distance_to(b)
	var pale: Color = Space.BOARD.lightened(0.28)
	for i: int in 3:
		room.chunk(self, Vector3(0.16 * (i - 1), 0.03 * (i % 2), 0.16 * (i - 1)),
				Vector3(0.17, 0.46 - 0.04 * i, long - 0.5 * absi(i - 1)), pale)
	for i: int in 2:
		var at: Vector3 = Vector3(0.1 - 0.3 * i, 0.29, 0.9 + i * 1.25)
		var turn: Basis = Basis(Vector3.UP, PI / 2 + 0.22 - 0.5 * i) * Basis(Vector3.RIGHT, 0.1 * i)
		if room.fit(Space.MODEL_CROSS_PLANK, at, Vector3(0.36, 0.09, 1.7 - 0.5 * i), turn, self) == null:
			room.chunk(self, at, Vector3(1.7 - 0.5 * i, 0.09, 0.36), pale)


## The bridge's rope round it at [param along], with a frayed end hanging.
func lash(along: float) -> void:
	var hemp: ShaderMaterial = ShaderMaterial.new()
	hemp.shader = HEMP
	for i: int in TURNS:
		var turn: TorusMesh = TorusMesh.new()
		turn.inner_radius = 0.29
		turn.outer_radius = 0.37
		turn.rings = 20
		turn.ring_segments = 8
		turn.material = hemp
		var view: MeshInstance3D = MeshInstance3D.new()
		view.mesh = turn
		view.position = Vector3(0, 0, along + (i - TURNS * 0.5) * 0.075)
		view.rotation = Vector3(PI / 2 + 0.05 * sin(i * 2.3), 0, 0)
		add_child(view)
	var hangs: Vector3 = basis.inverse() * Vector3.DOWN
	# And a loop of it hanging off, big enough to see from across the water.
	var loop: TorusMesh = TorusMesh.new()
	loop.inner_radius = 0.27
	loop.outer_radius = 0.33
	loop.rings = 24
	loop.ring_segments = 8
	loop.material = hemp
	var bight: MeshInstance3D = MeshInstance3D.new()
	bight.mesh = loop
	bight.basis = Basis(Quaternion(Vector3.BACK, hangs.normalized())) * Basis(Vector3.BACK, 0.5) \
			* Basis.from_scale(Vector3(0.72, 1, 1.35))
	bight.position = Vector3(0, 0, along) + hangs * 0.62
	add_child(bight)
	for i: int in 3:
		var strand: CylinderMesh = CylinderMesh.new()
		strand.top_radius = 0.035
		strand.bottom_radius = 0.012
		strand.height = 0.95 - 0.22 * i
		strand.material = hemp
		var tail: MeshInstance3D = MeshInstance3D.new()
		tail.mesh = strand
		var way: Vector3 = (hangs + Vector3(0.12 * (i - 1), 0, 0.1 * (i - 1))).normalized()
		tail.basis = Basis(Quaternion(Vector3.UP, -way))
		tail.position = Vector3(0, 0, along) + way * (0.3 + strand.height * 0.5)
		add_child(tail)


## Lets a hook pull it out by the rope, at [param along].
func wedge(along: float, help: float) -> void:
	loose = LooseEnd.new()
	loose.help = help
	loose.position = Vector3(0, 0, along)
	add_child(loose)
	loose.set_ready(true)


## Comes out by [param jerk], and over and over down to [param goal].
func come_out(jerk: Vector3, goal: Transform3D, seconds: float = 0.75) -> Tween:
	var was: Basis = basis
	var from: Vector3 = position + jerk
	var fly: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fly.tween_property(self, "position", from, 0.24) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fly.tween_method(_tumble.bind(from, was, goal), 0.0, 1.0, seconds)
	return fly


func _tumble(share: float, from: Vector3, was: Basis, goal: Transform3D) -> void:
	position = from.lerp(goal.origin, share) + Vector3.UP * 4.0 * share * (1.0 - share) * 0.8
	basis = was.slerp(goal.basis, share) * Basis(Vector3.BACK, TAU * share)
