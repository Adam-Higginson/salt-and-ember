class_name WornOnBelt
extends Node3D
## Something that hangs from somebody's belt and goes where their hips go: Wilf's satchel. A child
## of a [Crewmate], beside their [code]Model[/code]. They take it off for bed. Its model is the scene's own children.

## Where it hangs, from the middle of the hips: +X to their right, +Z behind them.
@export var at_hip: Vector3 = Vector3(-0.16, 0.0, 0.0)
## Which way it is turned there, in degrees.
@export var turned: Vector3 = Vector3.ZERO

@onready var _who: Crewmate = get_parent() as Crewmate
@onready var _character: CharacterModel = get_node_or_null(^"../Model/Character") as CharacterModel


func _ready() -> void:
	hide()
	if _character == null:
		return
	_character.dressed.connect(_hang)
	# A node can't be moved to another parent from its own _ready.
	_hang_first.call_deferred()


func _process(_delta: float) -> void:
	if _character != null and _character.belt != null:
		visible = _who == null or not _who.asleep


func _hang_first() -> void:
	if is_inside_tree():
		_hang(_character.belt != null)


func _hang(dressed: bool) -> void:
	visible = dressed and _character.belt != null
	if not visible:
		return
	if get_parent() != _character.belt:
		reparent(_character.belt, false)
	position = at_hip
	rotation_degrees = turned
	reset_physics_interpolation()
