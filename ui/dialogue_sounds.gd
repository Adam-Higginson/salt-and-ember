class_name DialogueSounds
extends Node
## The sounds of handling a conversation. Cloth accompanies a page turned by
## hand, wood a reply, and glass the lantern's first words in a talk. Closing
## the box is silent. The beeps under the words are the box's own
## ([TalkingBeeps]).

const LINEN: AudioStream = preload("res://assets/audio/ui/linen.wav")
const WOOD: AudioStream = preload("res://assets/audio/ui/wood.wav")
const REPLY: AudioStream = preload("res://assets/audio/ui/reply.wav")
const GLASS: AudioStream = preload("res://assets/audio/ui/lantern_glass.wav")

## Whether the lantern's glass rings at his first words in a talk. Off where he
## speaks a line at a time and it would ring for each.
@export var glass_rings: bool = true

var _turning: bool = false
var _heard_lantern: bool = false
var _touch: AudioStreamPlayer
var _glass: AudioStreamPlayer


func _ready() -> void:
	_touch = HearthUI.voice(self, LINEN)
	_glass = HearthUI.voice(self, GLASS)


## Listen to deliberate actions. The same advance can end a conversation,
## so wait for an actual line or choice before sounding a turn.
func setup(conversation: Conversation) -> void:
	conversation.started.connect(_reset)
	conversation.ended.connect(_reset)
	conversation.set_aside.connect(_reset)
	conversation.skip_started.connect(_cancel_turn)
	conversation.advanced.connect(_advance)
	conversation.line_said.connect(_line)
	conversation.choices_offered.connect(_turn)
	conversation.choice_moved.connect(_play.bind(WOOD))
	conversation.choice_made.connect(_play.bind(REPLY))


func _reset(_tree_id: StringName) -> void:
	_heard_lantern = false
	_cancel_turn()


func _cancel_turn() -> void:
	_turning = false


func _advance() -> void:
	_turning = true
	# A cue can hold the script for seconds before the next automatic line.
	_cancel_turn.call_deferred()


func _line(speaker: Person) -> void:
	if speaker != null and speaker.id == &"lantern" and not _heard_lantern \
			and glass_rings:
		_heard_lantern = true
		_turning = false
		_glass.play()
	else:
		_turn()


func _turn() -> void:
	if _turning:
		_turning = false
		_play(LINEN)


func _play(sound: AudioStream) -> void:
	_touch.stream = sound
	_touch.play()
