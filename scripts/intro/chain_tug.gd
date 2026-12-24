class_name ChainTug
extends Node3D
## What the great chain is for, shown once by day, on the walk up to Nell's: a
## swell comes in, the chain pulls taut, the island gives a small tug and your
## twin says one line. You keep your feet the whole way through.
##
## The [StoryTrigger] child is where it happens: move it, or its shape. It sets
## [code]home_chain_felt[/code], which writes the journal note.
##
## Scene: [code]Trigger[/code] (a [StoryTrigger]) and [code]Swell[/code] (an
## [AudioStreamPlayer], the sea coming in).

## The chain has just pulled tight.
signal tugged

## The file and the moment of the line ([code]data/dialogue[/code]).
const LINES: StringName = &"chain_tug"
const MOMENT: StringName = &"tug"

@export var chain: HangingChain
@export var twin: Crewmate
## Seconds from the swell's first sound to the chain going taut.
@export var swell_seconds: float = 0.5
## Seconds from the chain going taut to the line.
@export var answer_seconds: float = 0.9
## How far the view is jolted, in metres. Nothing at all with Steady camera on.
@export var jolt_metres: float = 0.09
## The controller's two motors, 0 to 1, and for how long.
@export var rumble: float = 0.4
@export var rumble_seconds: float = 0.5
## How loud the swell gets, in decibels.
@export_range(-40.0, 0.0) var swell_db: float = -8.0

var _beat: Tween = null

@onready var _trigger: StoryTrigger = $Trigger
@onready var _swell: AudioStreamPlayer = $Swell


func _ready() -> void:
	_trigger.fired.connect(_on_fired)


## The swell, then the pull, then the line. [param player] may be null.
func play(player: Player3D) -> void:
	if _beat != null:
		_beat.kill()
	_swell.volume_db = -40.0
	_swell.play()
	_beat = create_tween()
	_beat.tween_property(_swell, ^"volume_db", swell_db, swell_seconds)
	_beat.tween_callback(_pull.bind(player))
	_beat.tween_interval(answer_seconds)
	_beat.tween_callback(_say)
	_beat.tween_property(_swell, ^"volume_db", -40.0, 3.0)
	_beat.tween_callback(_swell.stop)


## What your twin says.
func line() -> String:
	var said: Array[DialogueStep] = []
	for remark: Remark in DialogueLibrary.remarks(LINES):
		if remark.moment == MOMENT:
			said = RemarkPlayback.lines_of(remark, Game.dialogue)
	return said[0].text if not said.is_empty() else ""


func _on_fired(_which: StoryTrigger, _what: StringName) -> void:
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	play(player)


func _pull(player: Player3D) -> void:
	if chain != null:
		chain.tug()
	Audio.play_sound(&"chain_groan")
	Audio.play_sound(&"chain_taut")
	if player != null and player.camera_rig != null:
		player.camera_rig.shake(jolt_metres)
	for device: int in Input.get_connected_joypads():
		Input.start_joy_vibration(device, rumble, rumble, rumble_seconds)
	tugged.emit()


func _say() -> void:
	var words: String = line()
	if twin != null and twin.is_present() and not words.is_empty():
		twin.head.say_now(words)
