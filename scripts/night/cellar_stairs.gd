extends Node3D
## The way down to Nell's cellar (#834): her cupboard doors, the hole in the
## kitchen floor behind them and the stairs' solid parts, all fitted into the
## cottage while the night is on and put back afterwards. Written in the house's
## own space. The stairs themselves are part of tools/props/cellar.py.

const HINGES: Array[float] = [1.75, -1.6]
## The space under the main stairs, and how far along it the floor is open.
const WEST: float = -3.9
const EAST: float = -2.6
const FOOT: float = -2.1
const HEAD: float = 0.9
const DEEP: float = -2.6
## The doorway, along Z, and how high it is.
const DOOR_FROM: float = 1.14
const DOOR_TO: float = 2.43
const DOOR_TOP: float = 1.93
const SLAB: float = 0.22

var _room: Node3D
var _doors: Array[Node3D] = []
var _shut: Array[Basis] = []
var _gate: CollisionShape3D
var _undo: Array[Callable] = []
var _swing: Tween


## Cuts [param house] open. Nothing shows until the doors do.
func fit(house: Node3D) -> void:
	_room = house
	var pantry: Node = house.get_node(^"Dressing/Pantry")
	for i: int in 2:
		var door: Node3D = pantry.get_node("Door%d" % i) as Node3D
		_doors.append(door)
		_shut.append(door.basis)
	_open_the_floor()
	_hollow_the_stairs()
	_gate = house.get_node(^"Dressing/FurnitureCollision/PantryFace") as CollisionShape3D
	# The board behind the doors.
	_hide(pantry.get_node(^"CupboardFrame") as Node3D)
	_panel(house)


func _exit_tree() -> void:
	if _swing != null:
		_swing.kill()
	for undo: Callable in _undo:
		undo.call()
	for i: int in _doors.size():
		if is_instance_valid(_doors[i]):
			_doors[i].basis = _shut[i]
	if is_instance_valid(_gate):
		_gate.disabled = false


## Says where the treads themselves are, for the player's boots. The model is
## drawn by tools/props/cellar.py, and a test checks they agree.
func lay_treads() -> void:
	var treads: StairFlight = StairFlight.new()
	treads.steps = 12
	treads.step_height = 0.2
	treads.step_depth = (HEAD - FOOT) / treads.steps
	treads.first_height = 0.2
	treads.landing_height = -DEEP
	treads.width = EAST - WEST
	treads.position = Vector3((WEST + EAST) * 0.5, DEEP, FOOT)
	treads.rotation.y = PI
	add_child(treads)


## Swings the cupboard doors into the kitchen, or shuts them.
func swing(open: bool, seconds: float) -> void:
	if _swing != null:
		_swing.kill()
	_gate.set_deferred(&"disabled", open)
	_swing = create_tween().set_parallel()
	for i: int in 2:
		# The second leaf hangs back a moment, as they do.
		var from: float = _turn_of(i)
		_swing.tween_method(_turn.bind(i), from, HINGES[i] if open else 0.0, seconds) \
				.set_delay(0.16 * i * seconds).set_trans(Tween.TRANS_SINE) \
				.set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)


## Whether somebody standing [param at] a place in the house is on the stairs or
## in the cellar, rather than in the kitchen.
static func below(at: Vector3) -> bool:
	return at.x < EAST + 0.1 or at.y < -0.4


func _turn(by: float, i: int) -> void:
	_doors[i].basis = Basis(Vector3.UP, by) * _shut[i]


func _turn_of(i: int) -> float:
	var now: Basis = _doors[i].basis * _shut[i].inverse()
	return atan2(now.x.z * -1.0, now.x.x)


# Nobody was meant to see the inside of this, so it has never had its boards.
func _panel(house: Node3D) -> void:
	var board: MeshInstance3D = house.get_node(^"Joinery/StairPanelling20") as MeshInstance3D
	var oak: Material = board.get_active_material(0)
	for part: Node in house.get_node(^"Joinery").get_children():
		if part.name.begins_with("StairBacking") and part is MeshInstance3D:
			(part as MeshInstance3D).hide()
			_undo.append(func() -> void:
				if is_instance_valid(part):
					(part as MeshInstance3D).show())
	for i: int in 34:
		var z: float = -2.45 + 0.15 * i
		if z > DOOR_FROM - 0.08 and z < DOOR_TO + 0.05:
			continue
		_board(oak, Vector3(-2.63, 0.0, z), Vector3(0.03, remap(z, -2.6, 2.6, 0.05, 3.6), 0.146))
	for i: int in 9:
		_board(oak, Vector3(WEST + 0.075 + 0.15 * i, 0.0, 2.57), Vector3(0.146, 3.4, 0.04))


func _board(oak: Material, foot: Vector3, size: Vector3) -> void:
	var board: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	board.mesh = box
	board.material_override = oak
	board.position = foot + Vector3.UP * size.y * 0.5
	add_child(board)


func _hide(thing: Node3D) -> void:
	thing.hide()
	_undo.append(func() -> void:
		if is_instance_valid(thing):
			thing.show())


# The floor is one slab. It becomes the four round the hole, in the same oak,
# which is laid by where it is in the world and so doesn't shift.
func _open_the_floor() -> void:
	var whole: MeshInstance3D = _room.get_node(^"Room/Floor") as MeshInstance3D
	var shape: CollisionShape3D = _room.get_node(^"Room/FloorShape") as CollisionShape3D
	var box: BoxMesh = whole.mesh as BoxMesh
	var half: Vector3 = box.size * 0.5
	for part: Rect2 in [Rect2(-half.x, -half.z, half.x + WEST, half.z * 2.0),
			Rect2(EAST, -half.z, half.x - EAST, half.z * 2.0),
			Rect2(WEST, -half.z, EAST - WEST, half.z + FOOT),
			Rect2(WEST, HEAD, EAST - WEST, half.z - HEAD)]:
		var size: Vector3 = Vector3(part.size.x, SLAB, part.size.y)
		var middle: Vector2 = part.get_center()
		var at: Vector3 = Vector3(middle.x, -SLAB * 0.5, middle.y)
		_block(at, size)
		var slab: MeshInstance3D = MeshInstance3D.new()
		var piece: BoxMesh = BoxMesh.new()
		piece.size = size
		piece.material = box.material
		slab.mesh = piece
		slab.layers = whole.layers
		slab.position = at
		add_child(slab)
	_hide(whole)
	_switch_off(shape)


# The main stairs were solid to the floor, and so was their panelling.
func _hollow_the_stairs() -> void:
	var ramp: CollisionShape3D = _room.get_node(^"Room/StairRampShape") as CollisionShape3D
	var guard: CollisionShape3D = _room.get_node(^"Room/StairGuardShape") as CollisionShape3D
	_switch_off(ramp)
	_switch_off(guard)
	var under: PackedVector3Array = []
	for x: float in [WEST, -2.55]:
		for end: Vector2 in [Vector2(-2.7, 0.025), Vector2(2.6, 3.63)]:
			under.append(Vector3(x, end.y, end.x))
			under.append(Vector3(x, maxf(end.y - 0.24, -0.02), end.x))
	_hull(under)
	# The panelling: before the doorway, over it, and what is left beyond.
	for part: Vector3 in [Vector3(-2.6, DOOR_FROM, 0.0), Vector3(DOOR_FROM, DOOR_TO, DOOR_TOP),
			Vector3(DOOR_TO, 2.6, 0.0)]:
		var side: PackedVector3Array = []
		for x: float in [-2.655, -2.545]:
			for z: float in [part.x, part.y]:
				side.append(Vector3(x, part.z, z))
				side.append(Vector3(x, remap(z, -2.6, 2.6, 1.0415, 4.49), z))
		_hull(side)
	# The cellar stairs, as a slope from the bottom to the landing.
	# It touches the front of each tread, or your feet would be inside them.
	var slope: PackedVector3Array = []
	for x: float in [WEST, EAST]:
		slope.append(Vector3(x, DEEP - 0.1, FOOT - 0.22))
		slope.append(Vector3(x, DEEP, FOOT - 0.22))
		# Level with the kitchen just before it meets it, or the edge trips you.
		slope.append(Vector3(x, 0.0, HEAD - 0.06))
		slope.append(Vector3(x, 0.0, HEAD + 0.03))
		slope.append(Vector3(x, DEEP - 0.1, HEAD + 0.03))
	_hull(slope)
	lay_treads()
	# Stone either side of them, and at the bottom.
	_block(Vector3(WEST - 0.15, -1.3, -0.3), Vector3(0.3, 2.6, 6.0))
	_block(Vector3(EAST + 0.15, -1.3, 0.25), Vector3(0.3, 2.6, 4.7))
	_block(Vector3(-3.25, -1.3, -3.3), Vector3(1.6, 2.6, 0.3))


func _switch_off(shape: CollisionShape3D) -> void:
	shape.disabled = true
	_undo.append(func() -> void:
		if is_instance_valid(shape):
			shape.disabled = false)


# Each its own body: a camera whose arm starts inside one of a body's shapes
# passes through all the others.
func _stand(shape: CollisionShape3D) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.add_to_group(&"walkable")
	body.add_child(shape)
	add_child(body)


func _hull(points: PackedVector3Array) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var solid: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	solid.points = points
	shape.shape = solid
	_stand(shape)


func _block(at: Vector3, size: Vector3) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var solid: BoxShape3D = BoxShape3D.new()
	solid.size = size
	shape.shape = solid
	shape.position = at
	_stand(shape)
