extends Node3D
## Supper's kitchen garden. The runner trellises already belong to the island.

const PICK = preload("res://scenes/props/gatherable.tscn")
const CAN = preload("res://assets/placeholder/households/watering_can.glb")
const TESS := Vector3(-22.62, 25.18, 55.46)
const BEANS := Vector3(-24.72, 25.18, 55.56)
const THYME: Item = preload("res://data/items/thyme.tres")
const TOMATO: Item = preload("res://data/items/tomato.tres")
const LETTUCE: Item = preload("res://data/items/lettuce.tres")
const ONION: Item = preload("res://data/items/onion.tres")
const CHILLI: Item = preload("res://data/items/chilli.tres")
const PARSLEY: Item = preload("res://data/items/parsley.tres")
const SHOOTS: Item = preload("res://data/items/bean_shoots.tres")

const INSPECTIONS: Dictionary[StringName, String] = {
	&"tomato": "Ripe enough for soup. Tess has saved these for market.",
	&"lettuce": "Crisp leaves. I’d slice a tomato over them.",
	&"onion": "Even the little ones make my eyes water when I chop them.",
	&"chilli": "One of these would give a whole pot of soup a kick.",
	&"parsley": "Nell snips a little over the fish just before serving.",
	&"bean_shoots": "Tess is keeping these for the next row of beans.",
}

var crops: Array[Gatherable3D] = []
var tess: Crewmate
var invited: bool = false


func setup(world: Node3D, village: VillageDay) -> void:
	name = "SupperGarden"
	tess = world.get_node(^"Islanders/Neighbours/Tess") as Crewmate
	tend(village)
	var can: Node3D = CAN.instantiate() as Node3D
	add_child(can)
	can.position = Vector3(-21.58, 25.23, 52.63)
	can.rotation.y = -0.7
	_bed(THYME, -22.32, 53.78)
	_bed(LETTUCE, -24.1, 53.88)
	_bed(ONION, -25.92, 53.88)
	_bed(SHOOTS, -27.55, 53.78)
	_bed(TOMATO, -23.21, 51.83)
	_bed(CHILLI, -25.22, 51.83)
	_bed(PARSLEY, -27.31, 51.83)


func tend(village: VillageDay) -> void:
	village.lend(&"Tess", self)
	tess.set_present(true)
	tess.global_position = TESS
	tess.face_towards(Vector3(-21, 25.3, 56))
	tess.snap_turn()
	tess.reset_physics_interpolation()


func _bed(item: Item, x: float, z: float) -> void:
	var plant: Gatherable3D = PICK.instantiate() as Gatherable3D
	plant.name = item.id
	plant.item = item
	plant.takes = false
	plant.position = Vector3(x, 25.22, z)
	# The bean plot is level. Its soil sits above the bank, particularly by the wall.
	plant.get_node(^"GroundSnap").free()
	var ripe := Node3D.new()
	plant.add_child(ripe)
	plant.fruit = ripe
	var leafy: bool = Gatherable3D.CROPS.has(item.id)
	var vine: bool = item == TOMATO or item == CHILLI
	for i: int in 3:
		var offset := Vector3((i - 1) * 0.44, 0, 0.12 if i == 1 else -0.07)
		if vine:
			_leaves(plant, PARSLEY, offset, 0.64)
		if leafy:
			_leaves(ripe, item, offset, 0.78 if item == THYME else 0.62)
		else:
			var food: Node3D = ItemModel.food(item, 0.33 if item == LETTUCE else 0.22)
			ripe.add_child(food)
			food.position = offset + Vector3.UP * (0.35 if vine else -0.035)
			food.rotation.y = 1.7 * i
	add_child(plant)
	crops.append(plant)
	plant.set_pickable(false)


func _leaves(parent: Node3D, item: Item, at: Vector3, size: float) -> void:
	var leaves: Node3D = Gatherable3D.CROPS[item.id].instantiate() as Node3D
	PaintedCrop.paint(leaves)
	parent.add_child(leaves)
	leaves.position = at
	leaves.scale = Vector3.ONE * size
	leaves.rotation.y = at.x * 4.0


func nearest(player: Player3D) -> Gatherable3D:
	var best: Gatherable3D
	var distance: float = 1.65
	for crop: Gatherable3D in crops:
		var gap: float = player.global_position.distance_to(crop.global_position)
		if not crop.is_bare and gap < distance:
			best = crop
			distance = gap
	return best


func permit_thyme(allowed: bool) -> void:
	invited = allowed
	for crop: Gatherable3D in crops:
		# Gatherable3D.pick can also be called directly, outside the detector.
		crop.takes = invited and crop.item == THYME
		crop.set_pickable(crop.takes)


func harvest() -> Array[String]:
	var picked: Array[String] = []
	for crop: Gatherable3D in crops:
		if crop.is_bare:
			picked.append(String(crop.item.id))
	return picked


func restore(allowed: bool, picked: Array) -> void:
	for crop: Gatherable3D in crops:
		crop.restore({"bare": true} if picked.has(String(crop.item.id)) else {})
	permit_thyme(allowed)
