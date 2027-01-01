@tool
class_name LooseCoins
extends Node3D
## A few pieces of Tideglass washed up or dropped, to find by looking about (#840,
## #1208). There's one piece for each coin it's worth, and walking into a piece
## pockets it, like any other [Tideglass]. Each is found once ever: flags made from
## [member found_flag] remember it in the save.
## Drag [code]scenes/props/home/loose_coins.tscn[/code] into a scene, say how many
## and give it a flag of its own.

## Emitted when any of it goes in the purse.
signal pocketed

const PIECE: PackedScene = preload("res://scenes/props/tideglass.tscn")
const MODEL: PackedScene = preload("res://assets/placeholder/tideglass.glb")
const Sound: GDScript = preload("res://scripts/tideglass/tideglass_sound.gd")
## How far from the middle the pieces stand, in metres: near enough to take in one pass.
const SPREAD: float = 0.26

## How many there are, worth one each.
@export_range(1, 20) var coins: int = 2:
	set(value):
		coins = value
		if Engine.is_editor_hint() and is_inside_tree():
			_show_in_editor()
## The flag that says they've all been found, from data/story/registry.txt.
@export_custom(PROPERTY_HINT_NONE, "story:flag")
var found_flag: StringName = &"":
	set(value):
		found_flag = value
		update_configuration_warnings()
## Whether walking into a piece takes it. Off where a scene hands them over itself
## with [method pick_up].
@export var by_touch: bool = true
## Whether each piece is stood on the island's ground. Off on a rock or a deck.
@export var on_ground: bool = true

var _pieces: Array[Node3D] = []
var _sound: Node = null


func _ready() -> void:
	if Engine.is_editor_hint():
		_show_in_editor()
		return
	_sound = Sound.new()
	add_child(_sound)
	for index: int in coins:
		var piece: Tideglass = PIECE.instantiate() as Tideglass
		piece.found_flag = StringName("%s_%d" % [found_flag, index + 1])
		piece.whole_flag = found_flag
		piece.position = _place(index)
		piece.collected.connect(_on_collected)
		add_child(piece)
		_pieces.append(piece)
	Game.dialogue.restored.connect(_refresh)
	_refresh()
	# Deferred, so the terrain has loaded wherever it is in the tree.
	_stand.call_deferred()


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or not by_touch:
		set_physics_process(false)
		return
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	if player == null:
		return
	for node: Node3D in _pieces:
		(node as Tideglass).player = player
	set_physics_process(false)


func _get_configuration_warnings() -> PackedStringArray:
	if found_flag == &"":
		return ["Give it a found flag, or it can't be picked up."]
	return []


## Shows it thrown up from [param from] in [param wait] seconds, to come down where it
## already is. Touching it takes it once it's down, so it's always seen first.
func toss(from: Vector3, wait: float) -> void:
	by_touch = false
	var look: Node3D = Node3D.new()
	add_child(look)
	for piece: Node3D in _pieces:
		piece.reparent(look)
		(piece as Tideglass).lift_shadow(true)
	Toss.throw(self, look, from, wait).landed.connect(
			func() -> void:
				by_touch = true
				for piece: Node3D in _pieces:
					(piece as Tideglass).lift_shadow(false)
				set_physics_process(true))


## Whether all of it has been pocketed.
func is_found() -> bool:
	return found_flag != &"" and Game.dialogue.is_set(found_flag)


## Pockets whatever is left at once. Returns whether there was any.
func pick_up(_player: Player3D) -> bool:
	if is_found() or not visible or found_flag == &"":
		return false
	var left: int = 0
	for node: Node3D in _pieces:
		left += 0 if (node as Tideglass).is_found() else 1
	Game.dialogue.set_flag(found_flag)
	Game.pockets.earn(left)
	_sound.call(&"strike")
	hide()
	pocketed.emit()
	return true


func _on_collected() -> void:
	_sound.call(&"strike")
	var all: bool = true
	for node: Node3D in _pieces:
		all = all and (node as Tideglass).is_found()
	# It stays shown: the last piece's sparkle hides itself.
	if all:
		Game.dialogue.set_flag(found_flag)
	pocketed.emit()


func _refresh() -> void:
	visible = not is_found()


# Round a small ring, or in the middle when there's only one.
func _place(index: int) -> Vector3:
	if coins == 1:
		return Vector3.ZERO
	var ring: float = maxf(SPREAD, 0.07 * coins)
	return Vector3.RIGHT.rotated(Vector3.UP, TAU * index / coins) * ring


func _stand() -> void:
	if not on_ground or not is_inside_tree():
		return
	var terrain: Terrain3D = GroundSnap.terrain_in(get_tree())
	if terrain == null:
		return
	for piece: Node3D in _pieces:
		var at: Vector3 = piece.global_position
		var ground: float = GroundSnap.height_at(terrain, at.x, at.z)
		if not is_nan(ground):
			piece.global_position.y = ground


# The plain models, so they can be seen and moved about.
func _show_in_editor() -> void:
	for piece: Node3D in _pieces:
		piece.queue_free()
	_pieces.clear()
	for index: int in coins:
		var piece: Node3D = Node3D.new()
		var model: Node3D = MODEL.instantiate() as Node3D
		model.scale = Vector3.ONE * Tideglass.SIZE
		model.position.y = Tideglass.HOVER
		piece.add_child(model)
		piece.position = _place(index)
		add_child(piece)
		_pieces.append(piece)
	_stand.call_deferred()
