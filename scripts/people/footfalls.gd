class_name Footfalls
extends Node
## The sound of somebody else's feet: the same soft steps as the player's
## (step_sound.gd), quieter, heard from where they are. A child of a
## [Crewmate] with a [CharacterModel]. A step sounds as the weight changes
## from one foot to the other, read off the feet themselves, so any walk or
## run keeps time without being measured.

const Surface = preload("res://scripts/player/step_surface.gd")
const Foley = preload("res://scripts/player/step_sound.gd")

## How much lower the landing foot has to be before it counts, in metres.
const LIFT: float = 0.025
## The slowest movement that makes a step, in metres a second.
const SLOWEST: float = 0.3

## Whose feet.
@export var character: CharacterModel
## How loud a run is, in decibels, close by. A walk is 4 dB quieter.
@export var loudest_db: float = -12.0
## How far off they can be heard, in metres.
@export var reach: float = 22.0

var _voice: AudioStreamPlayer3D = null
var _last: Vector3 = Vector3.INF
# Which foot the weight is on: -1 left, 1 right, 0 for neither yet.
var _side: int = 0
var _take: int = 0

@onready var _person: Node3D = get_parent() as Node3D


func _ready() -> void:
	Foley.prepare()
	_voice = AudioStreamPlayer3D.new()
	_voice.max_polyphony = 2
	_voice.max_distance = reach
	_voice.unit_size = 5.0
	# After the parent, whose place it takes: it would not follow otherwise.
	_person.add_child.call_deferred(_voice)


func _exit_tree() -> void:
	Foley.finish()


func _physics_process(delta: float) -> void:
	var moved: Vector3 = Vector3.ZERO
	if _last.is_finite():
		moved = _person.global_position - _last
	_last = _person.global_position
	var pace: float = moved.length() / delta
	# Too far to be a step: they were put somewhere else.
	if pace < SLOWEST or pace > 12.0 or not _person.is_visible_in_tree():
		_side = 0
		return
	var side: int = weight_on(_side, _lift_of("foot_l") - _lift_of("foot_r"))
	if side == _side:
		return
	var first: bool = _side == 0
	_side = side
	if not first:
		_step(pace)


## Which foot takes the weight, when the left is [param gap] metres higher than
## the right and [param before] had it: the lower one, once it's clearly lower.
static func weight_on(before: int, gap: float) -> int:
	if absf(gap) < LIFT:
		return before
	return 1 if gap > 0.0 else -1


func _lift_of(foot: String) -> float:
	if character == null or character.skeleton == null:
		return 0.0
	var index: int = character.skeleton.find_bone(character.bone_name(foot))
	if index < 0:
		return 0.0
	return character.skeleton.to_global(
			character.skeleton.get_bone_global_pose(index).origin).y


func _step(pace: float) -> void:
	var player: Player3D = get_tree().get_first_node_in_group(&"player") as Player3D
	if player == null or not _voice.is_inside_tree():
		return
	_take = (_take + 1) % Foley.TAKES
	_voice.stream = Foley.clip(Surface.at(player, _person.global_position), _take)
	_voice.volume_db = loudest_db - 4.0 * (1.0 - smoothstep(1.0, 3.8, pace))
	_voice.pitch_scale = 1.1 if _side < 0 else 1.05
	_voice.play()
