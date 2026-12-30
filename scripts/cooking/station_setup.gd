extends Resource
## A selection of catalogued cooking rules for one physical worktop.
## One tray place per solid. The jug and salt are supplied by the station.
@export var id: StringName
@export var ingredients: Array[Item]
@export var recipes: Array[Recipe]
@export var liquid: Item
@export var pan: Item
@export var board: Item
@export var heat: Element
@export var cut: Element
@export var steps: PackedStringArray
@export var shortcut_tips: Dictionary[String, String] = {}
@export var tray_positions: PackedVector3Array
@export var sizes: PackedVector3Array
@export var xp_source: StringName
@export var introduction: Recipe

@export_group("Bench framing")
@export var eye := Vector3(-0.05, 1.395, 2.14)
@export var aim := Vector3(-0.11, 0.838, 0.39)
@export var knife_eye := Vector3(-0.06, 1.145, 1.306)
@export var knife_aim := Vector3(-0.05, 0.742, 0.46)
@export var steady_hand := Vector3(-0.32, 0.665, 0.653)
@export var knife_grip := Vector3(-0.019, 0.021, 0.088)


func rules() -> Array[Reaction]:
	var selected: Array[Reaction] = []
	for rule: Reaction in Catalog.load_default().reactions:
		if rule.id in steps:
			selected.append(rule)
	return selected


func for_item(item: Item) -> Recipe:
	for recipe: Recipe in recipes:
		if recipe.dish == item:
			return recipe
	return null


func by_id(key: StringName) -> Recipe:
	for recipe: Recipe in recipes:
		if recipe.id == key:
			return recipe
	return null
