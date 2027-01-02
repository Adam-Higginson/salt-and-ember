extends Node3D
## A plain grey room for trying one idea (#1180): hang by one hook, and drag the heavy
## block with the other. Which ring you hang from decides which way it comes.
## Get the block onto the pale plate and the gate lifts.

const GREY: Color = Color("6f7480")
const FLOOR: Color = Color("4d525d")
const GOLD: Color = Color("e0b04a")
const STONE: Color = Color("9a8f7d")
const HALF: float = 7.0
const HIGH: float = 7.0
## In the doorway, out in the room, across the corner, and home on the plate.
const STOPS: Array[Vector3] = [Vector3(0, 1.0, -7), Vector3(0, 1.0, 0), Vector3(-4, 1.0, 0),
		Vector3(-4, 1.0, -3.8)]
## Hung from the walls at the end of each groove.
const RINGS: Array[Vector3] = [Vector3(0, 3.0, 6.75), Vector3(-6.75, 3.0, 0), Vector3(-4, 3.0, -6.75)]
const PLATE: int = 3

var block: HeavyBlock = HeavyBlock.new()
var is_open: bool = false
var _gate: AnimatableBody3D

@onready var _player: Player3D = $Player


func _ready() -> void:
	_box(Vector3(0, -0.25, 0), Vector3(HALF * 2, 0.5, HALF * 2), FLOOR)
	_box(Vector3(0, -0.25, -11), Vector3(4, 0.5, 8), FLOOR)
	_box(Vector3(0, HIGH / 2, HALF + 0.25), Vector3(HALF * 2, HIGH, 0.5), GREY)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * (HALF + 0.25), HIGH / 2, 0), Vector3(0.5, HIGH, HALF * 2), GREY)
		_box(Vector3(side * (HALF + 1.2) / 2, HIGH / 2, -HALF - 0.25), Vector3(HALF - 1.2, HIGH, 0.5), GREY)
		_box(Vector3(side * 1.45, 2.0, -11.0), Vector3(0.5, 4, 7.5), GREY)
	_box(Vector3(0, 4.7, -HALF - 0.25), Vector3(2.5, 4.6, 0.5), GREY)
	for i: int in STOPS.size() - 1:
		var from: Vector3 = STOPS[i]
		var to: Vector3 = STOPS[i + 1]
		var size: Vector3 = (to - from).abs() + Vector3(0.5, 0, 0.5)
		_paint(Vector3((from.x + to.x) / 2, 0.012, (from.z + to.z) / 2), Vector3(size.x, 0.02, size.z),
				FLOOR.darkened(0.45))
	_paint(STOPS[PLATE] * Vector3(1, 0, 1) + Vector3.UP * 0.02, Vector3(2.4, 0.04, 2.4), GOLD.lightened(0.3))
	for at: Vector3 in RINGS:
		_ring(at)
	_gate = AnimatableBody3D.new()
	_gate.sync_to_physics = false
	add_child(_gate)
	_gate.position = Vector3(0, 1.6, -13.5)
	_fill(_gate, Vector3(2.4, 3.2, 0.3), GOLD.darkened(0.4))
	_build_block()
	_player.toolbar.add_tool(Grapple.TOOL)
	for i: int in Toolbar.SLOT_COUNT:
		if _player.toolbar.get_tool(i) == Grapple.TOOL:
			_player.toolbar.select(i)


func _build_block() -> void:
	block.stops = STOPS
	block.grooves = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3)]
	add_child(block)
	_fill(block, Vector3(1.96, 1.96, 1.96), STONE)
	block.settled.connect(func(stop: int) -> void:
		is_open = stop == PLATE
		create_tween().tween_property(_gate, "position:y", 5.4 if is_open else 1.6, 1.2))


func _ring(at: Vector3) -> void:
	var out: Vector3 = Vector3(-signf(at.x) if absf(at.x) > 6.0 else 0.0, 0, -signf(at.z) if absf(at.z) > 6.0 else 0.0)
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"step_surface", "iron")
	add_child(body)
	body.look_at_from_position(at, at + out)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.9, 0.9, 0.3)
	shape.shape = box
	body.add_child(shape)
	var hoop: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.3
	torus.outer_radius = 0.45
	hoop.mesh = torus
	hoop.material_override = _coat(GOLD)
	hoop.rotation.x = PI / 2
	body.add_child(hoop)


func _box(at: Vector3, size: Vector3, tint: Color) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = at
	add_child(body)
	_fill(body, size, tint)


func _fill(body: Node3D, size: Vector3, tint: Color) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.add_child(_slab(size, tint))


func _paint(at: Vector3, size: Vector3, tint: Color) -> void:
	var mark: MeshInstance3D = _slab(size, tint)
	mark.position = at
	add_child(mark)


func _slab(size: Vector3, tint: Color) -> MeshInstance3D:
	var slab: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	slab.mesh = mesh
	slab.material_override = _coat(tint)
	return slab


func _coat(tint: Color) -> StandardMaterial3D:
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.albedo_color = tint
	coat.roughness = 0.9
	return coat
