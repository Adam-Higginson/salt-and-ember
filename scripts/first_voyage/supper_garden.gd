extends Node3D
## Supper's kitchen garden. The runner trellises already belong to the island.

const PICK = preload("res://scenes/props/gatherable.tscn")
## What stands in each bed: tools/props/tess_garden.py makes them to match the field round them.
const BEDS: Dictionary[StringName, PackedScene] = {
	&"thyme": preload("res://assets/placeholder/crops/tess/thyme.glb"),
	&"tomato": preload("res://assets/placeholder/crops/tess/tomatoes.glb"),
	&"lettuce": preload("res://assets/placeholder/crops/tess/lettuces.glb"),
	&"onion": preload("res://assets/placeholder/crops/tess/onions.glb"),
	&"chilli": preload("res://assets/placeholder/crops/tess/chillies.glb"),
	&"parsley": preload("res://assets/placeholder/crops/tess/parsley.glb"),
	&"bean_shoots": preload("res://assets/placeholder/crops/tess/shoots.glb"),
}
const BUSH = preload("res://scenes/prototype/first_voyage/supper_thyme.tscn")
# Stand on the path above the bed, leaving the narrow end of the bean row
# clear for a child walking round to the watering can.
const TESS := Vector3(-20.2, 26.22, 56.6)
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
var _visitors: Array[BayFlyer] = []


func setup(world: Node3D, village: VillageDay) -> void:
	name = "SupperGarden"
	tess = world.get_node(^"Islanders/Neighbours/Tess") as Crewmate
	tend(village)
	# The sprig stands against the bush by the watering can, which stays when it is cut.
	var bush: Node3D = BUSH.instantiate() as Node3D
	bush.position = Vector3(-21.8, 25.2, 52.38)
	add_child(bush)
	_bed(THYME, -21.48, 52.34)
	_bed(LETTUCE, -24.1, 53.88)
	_bed(ONION, -25.92, 53.88)
	_bed(SHOOTS, -27.55, 53.88)
	_bed(TOMATO, -23.21, 51.98)
	_bed(CHILLI, -25.22, 51.98)
	_bed(PARSLEY, -27.31, 51.98)
	# The same butterflies as at the oak. Leave the sprig itself clear.
	for i: int in 2:
		var fly := BayFlyer.new()
		add_child(fly)
		fly.become("butterfly", 1.0, 1154 + i)
		fly.haunts = [Vector3(-21.58, 25.72, 52.58), Vector3(-22.14, 25.87, 52.24),
				Vector3(-22.62, 26.11, 51.55), Vector3(-22.24, 26.36, 54.83)]
		fly.pace = 1.26
		fly.waver = 0.21
		fly.nerve = 1.3
		fly.settle(fly.haunts[i * 2])
		_visitors.append(fly)


func end_visit() -> void:
	for fly: BayFlyer in _visitors:
		fly.hide()


func visit(delta: float, player: Player3D) -> void:
	if player.global_position.distance_squared_to(TESS) > 24.0 * 24.0:
		return
	for fly: BayFlyer in _visitors:
		fly.show()
		fly.step(delta, player.global_position, player.get_real_velocity().length())


func tend(village: VillageDay) -> void:
	village.lend(&"Tess", self)
	tess.set_present(true)
	tess.global_position = TESS
	tess.face_towards(BEANS)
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
	var ripe: Node3D = BEDS[item.id].instantiate() as Node3D
	KitchenGarden.paint(ripe)
	if item == THYME:
		ripe.scale = Vector3.ONE * 0.5
		ripe.rotation.y = 1.3
	plant.add_child(ripe)
	plant.fruit = ripe
	add_child(plant)
	crops.append(plant)
	plant.set_pickable(false)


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
