extends Node3D
## The sheltered side of the landing. Leave the berth and the lantern ledge clear.
const Art = preload("res://scripts/first_voyage/bay_carving.gd")
const Timbers = preload("res://scripts/first_voyage/bay_joinery.gd")
const HULL := Vector3(-51.72, -0.79, -43.75)
const WRECK_FIND := Vector3(-49.72, -0.11, -43.5)
const POOL_FIND := Vector3(-40.3, -0.46, -46.52)
const BLUFF_FIND := Vector3(-51.0, 2.5, -51.0)


func build() -> void:
	var ribs := Timbers.new()
	add_child(ribs)
	ribs.position = HULL
	ribs.rotation_degrees = Vector3(-18, 39, -16)
	Art.place(ribs, Art.WRECK)
	ribs.solid(Vector3(0, 0.42, -1.07), Vector3(3.7, 1.24, 0.28))
	for side: float in [-1.0, 1.0]:
		ribs.solid(Vector3(side * 1.92, 0.5, 0), Vector3(0.19, 1.24, 1.61))
	ribs.solid(Vector3.ZERO, Vector3(3.7, 0.17, 1.68))
	_pool(Vector3(-49.96, -0.34, -44.93), 0.0)
	_pool(Vector3(-40.93, -0.53, -46.22), 1.7)


func _pool(foot: Vector3, angle: float) -> void:
	var edge := Node3D.new()
	add_child(edge)
	edge.position = foot
	edge.rotation.y = angle
	for i: int in 9:
		var kind: String = ["rock_lump_b", "eelgrass", "anemone", "starfish", "urchin",
				"eelgrass", "rock_lump_a", "anemone", "coral_fan"][i]
		var piece := MeshInstance3D.new()
		piece.mesh = ReefKit.mesh(kind)
		piece.material_override = ReefKit.paint(kind)
		piece.position = Vector3(-0.84 + i * 0.21, 0, 0.27 * sin(i * 2.1))
		piece.rotation.y = i * 1.32
		piece.scale = Vector3.ONE * (0.28 if i in [0, 6] else 0.57)
		edge.add_child(piece)

# Stay on the strand. The terrain beneath the Blender island is deep seabed.
const STOPS := [
	Vector3(-48.55, 0.21, -45.8), Vector3(-45, 0.34, -45),
	Vector3(-43.4, 0.46, -44.6), Vector3(-45, 0.34, -45)]
var next_stop: int = 0
var pause: float = 1.3


func explore(delta: float, walker: GroundWalker, twin: Crewmate, hero: Player3D) -> void:
	if walker.is_walking:
		return
	pause -= delta
	if pause > 0:
		if twin.global_position.distance_to(hero.global_position) < 2.2:
			twin.face_towards(hero.global_position)
		return
	var destination: Vector3 = STOPS[next_stop]
	if destination.distance_to(hero.global_position) < 0.85:
		twin.face_towards(hero.global_position)
		return
	walker.follow_ground = false
	walker.speed = 1.36
	var view := HULL if next_stop == 0 else POOL_FIND
	walker.walk_to_point(destination, (view - destination).slide(Vector3.UP))
	pause = 5.8 if next_stop % 2 == 0 else 0.25
	next_stop = (next_stop + 1) % STOPS.size()
