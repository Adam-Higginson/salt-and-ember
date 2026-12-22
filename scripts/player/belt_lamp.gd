class_name BeltLamp
extends Node3D
## The lamp on the player's belt (#849), once they own one. It is lit from the
## moment Clem lights it at the woodland gate. When the twins go to bed it stays
## at home, so the storm night starts without it.

const LampErrand = preload("res://scripts/intro/lamp_errand.gd")

## Every belt lamp, so one held up can come off the belt meanwhile.
const GROUP: StringName = &"belt_lamp"

## Where the hook sits, from the middle of the hips: +X to the player's right,
## +Z behind them.
@export var at_hip: Vector3 = Vector3(-0.145, 0.0, -0.02)
## Where it sits on the greybox, which has no hips.
@export var on_greybox: Vector3 = Vector3(-0.3, 0.75, 0.0)

var _in_hand: bool = false

@onready var _model: Node3D = get_parent() as Node3D
@onready var _character: CharacterModel = get_node_or_null(^"../Character") as CharacterModel
@onready var _lamp: Lantern = $Lantern


func _ready() -> void:
	add_to_group(GROUP)
	# A place puts all of its own lanterns out or on together. Not this one.
	_lamp.remove_from_group(Lantern.GROUP)
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	Game.dialogue.restored.connect(_refresh)
	if _character != null:
		_character.dressed.connect(_hang)
	# A node can't be moved to another parent from its own _ready.
	_hang_first.call_deferred()
	_refresh()


## Off the belt while it is being held up.
func set_in_hand(held: bool) -> void:
	_in_hand = held
	_refresh()


func _hang_first() -> void:
	if is_inside_tree():
		_hang(_character != null and _character.belt != null)


func _hang(dressed: bool) -> void:
	var hips: Node3D = _character.belt if dressed and _character != null else null
	var home: Node3D = hips if hips != null else _model
	if get_parent() != home:
		reparent(home, false)
	position = at_hip if hips != null else on_greybox
	reset_physics_interpolation()


func _on_flag_changed(_flag: StringName, _value: int) -> void:
	_refresh()


func _refresh() -> void:
	var state: DialogueState = Game.dialogue
	visible = LampErrand.has_lamp(state) and not _in_hand \
			and not state.is_set(&"home_twins_asleep")
	var burning: bool = state.is_set(LampErrand.LIT)
	if _lamp.lit != burning:
		_lamp.set_lit(burning)
