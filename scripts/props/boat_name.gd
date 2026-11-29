@tool
class_name BoatName
extends Node3D
## The name board on your rowboat's bow (#231): a board of ours, so we choose
## the letters, with most of its far end broken off. After the Grave you
## surface clinging to the upturned boat and the first thing you see is what's
## left of her name, the first clue to home.
##
## The name is a placeholder: the real one (and so the home island's) is
## decided when the later story is written. Only the first
## [member kept] share of it is ever shown; the rest went with the board.
## The board ends in a splintered break just past the last letter.

## The boat's whole name (a placeholder). Never shown whole.
@export var full_name: String = "MOORHAVEN":
	set(value):
		full_name = value
		_rebuild()
## How much of the name is left, from 0 to 1: the letters before the break.
## At least one letter is always left and at least one always gone.
@export_range(0.0, 1.0) var kept: float = 0.45:
	set(value):
		kept = value
		_rebuild()
## How wide each letter is on the board, in metres, and how tall the board.
@export var letter_width: float = 0.11:
	set(value):
		letter_width = value
		_rebuild()
@export var board_height: float = 0.16:
	set(value):
		board_height = value
		_rebuild()

@onready var _letters: Label3D = $Letters
@onready var _board: MeshInstance3D = $Board
@onready var _break: MeshInstance3D = $Break


func _ready() -> void:
	_rebuild()


## How many letters are left on the board.
func kept_letters() -> int:
	var count: int = full_name.length()
	if count <= 1:
		return count
	return clampi(roundi(count * kept), 1, count - 1)


## What can still be read: the letters before the break.
func shown() -> String:
	return full_name.substr(0, kept_letters())


## How long what's left of the board is, in metres.
func board_length() -> float:
	return (kept_letters() + 0.9) * letter_width


func _rebuild() -> void:
	if not is_node_ready():
		return
	_letters.text = shown()
	var length: float = board_length()
	var plank: BoxMesh = _board.mesh as BoxMesh
	if plank != null:
		plank.size = Vector3(length, board_height, 0.025)
	# The board starts a little before the first letter and runs on to the
	# break, a short jagged stub sticking out past it.
	_board.position.x = length * 0.5 - letter_width * 0.4
	_letters.position.x = 0.0
	_break.position.x = length - letter_width * 0.4 + 0.02
