extends Node3D
## Bees gather pine resin too. Follow them uphill or pull off a lump for yourself.

signal changed

const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const STUMP: Vector2 = Vector2(-13.25, 57.6)
const REACH: float = 2.6
const SNAP: float = 3.2

var _book: Logbook
var _notes: Notes
var _player: Player3D
var _body: CharacterModel
var _bead: MeshInstance3D
var _strand: MeshInstance3D


func _physics_process(_delta: float) -> void:
	if _strand == null or not _strand.visible:
		return
	if _distance() >= SNAP:
		if _book.collect("resin"):
			_notes.tell("Pop! A lump of pine resin, still warm.")
			refresh()
			changed.emit()
		else:
			refresh()
		return
	_stretch()


func _stretch() -> void:
	var hand: Vector3 = _player.global_position + Vector3.UP * 0.85
	if _body != null and _body.right_hand != null:
		hand = _body.hand_now(_body.right_hand).origin
	var pull: Vector3 = hand - _bead.global_position
	var length: float = maxf(pull.length(), 0.001)
	var width: float = lerpf(0.055, 0.013, clampf(length / SNAP, 0.0, 1.0))
	var turn: Quaternion = Quaternion(Vector3.UP, pull / length) if length > 0.001 \
			else Quaternion.IDENTITY
	_strand.global_transform = Transform3D(Basis(turn).scaled_local(Vector3(width, length, width)),
			_bead.global_position + pull * 0.5)


func setup(world: HomeWaters, book: Logbook, notes: Notes) -> void:
	_book = book
	_notes = notes
	_player = world.walk.player
	_body = _player.get_node_or_null("Model/Character") as CharacterModel
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	global_position = Vector3(STUMP.x, GroundSnap.height_at(terrain, STUMP.x, STUMP.y), STUMP.y)
	_make_stump()
	_bees(terrain, world.get_node("AskTheBees/YellowLine") as BeeLine)
	refresh()


func refresh() -> void:
	# Only a lump pulled free belongs in the save. A loaded voyage starts hands free.
	_strand.hide()
	_bead.visible = "resin" not in _book.stores


func prompt() -> String:
	if not _bead.visible:
		return ""
	if _strand.visible:
		return "Let go"
	return "Touch the golden sap" if _distance() < REACH else ""


func use() -> void:
	if prompt().is_empty():
		return
	_strand.visible = not _strand.visible
	if _strand.visible:
		_stretch()
	_notes.tell("Sticky! Walk away to pull it free." if _strand.visible else "")


func _distance() -> float:
	return global_position.distance_to(_player.global_position)


func _make_stump() -> void:
	var trunk: CylinderMesh = CylinderMesh.new()
	trunk.radial_segments = 11
	trunk.top_radius = 0.43
	trunk.bottom_radius = 0.64
	trunk.height = 1.65
	_part(trunk, Color("69392b"), Vector3.UP * 0.28)
	var cut: CylinderMesh = CylinderMesh.new()
	cut.top_radius = 0.38
	cut.bottom_radius = 0.38
	cut.height = 0.02
	_part(cut, Color("e3a75e"), Vector3.UP * 1.11)
	var bark: StaticBody3D = StaticBody3D.new()
	add_child(bark)
	var edge: CollisionShape3D = CollisionShape3D.new()
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.height = 1.1
	shape.radius = 0.48
	edge.shape = shape
	bark.add_child(edge)
	edge.position.y = 0.55

	var amber: Color = Color("ff9b0a")
	_bead = _part(SphereMesh.new(), amber, Vector3(0.22, 1.13, 0.23))
	_bead.scale = Vector3(0.68, 0.45, 0.63)
	var drip: MeshInstance3D = _part(SphereMesh.new(), amber, Vector3(0.32, 0.91, 0.37))
	drip.scale = Vector3(0.23, 0.56, 0.22)
	drip.reparent(_bead)
	var thread: CylinderMesh = CylinderMesh.new()
	thread.height = 1.0
	_strand = _part(thread, amber, Vector3.ZERO)
	_strand.hide()
	for bit: MeshInstance3D in [_bead, drip, _strand]:
		var resin: StandardMaterial3D = bit.material_override as StandardMaterial3D
		resin.roughness = 0.15
		resin.emission_enabled = true
		resin.emission = Color("fc6205")
		resin.emission_energy_multiplier = 0.65


func _part(mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = color
	part.material_override = paint
	add_child(part)
	part.position = at
	return part


func _bees(terrain: Terrain3D, hive: BeeLine) -> void:
	var line: BeeLine = BeeLine.new()
	line.curve = Curve3D.new()
	line.position = to_local(hive.global_position)
	line.curve.add_point(Vector3.ZERO)
	# Follow the rise of the ridge, especially the steep lip above the mill.
	var ridge: PackedVector2Array = PackedVector2Array([
		Vector2(hive.global_position.x, hive.global_position.z), Vector2(22, 90),
		Vector2(21, 81), Vector2(14, 74), Vector2(-5, 68), Vector2(-10, 62), STUMP])
	for i: int in range(1, ridge.size()):
		var start: Vector2 = ridge[i - 1]
		var steps: int = ceili(start.distance_to(ridge[i]) / 1.5)
		for step: int in range(1, steps + 1):
			var spot: Vector2 = start.lerp(ridge[i], float(step) / steps)
			var y: float = GroundSnap.height_at(terrain, spot.x, spot.y) + 1.6
			line.curve.add_point(Vector3(spot.x, y, spot.y) - hive.global_position)
	line.hive = hive.hive
	line.foraging = 3
	line.bee_size = 0.17
	line.flying = 43
	line.bustle = 1.0
	add_child(line)
