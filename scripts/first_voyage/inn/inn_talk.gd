extends Node
## A word with Nell across the bar. First Voyage has none of the campaign's talk running, so this
## wakes the one [Conversation] and gives it a box to speak through.

const BOX: PackedScene = preload("res://ui/dialogue_box.tscn")
const WHO: StringName = &"Nell"
const TALK: StringName = &"inn_nell"
## Far enough to reach across the bar, in metres.
const REACH: float = 2.4
## How high the camera looks when they talk, in metres above the floor.
const EYES: float = 1.35
## From when Nell has the afternoon to talk about, in minutes since midnight. Before that it's
## the morning, and once the bowls are being set out it's those.
const AFTERNOON: int = 13 * 60 + 30

var nell: Crewmate

var _talk: Conversation
var _player: Player3D
var _days: VoyageDays
var _floor: RoomFloor


func setup(world: ReefWaters, days: VoyageDays, inn_floor: RoomFloor) -> void:
	_days = days
	_floor = inn_floor
	_player = world.walk.player
	nell = world.get_node(^"Islanders/Neighbours/Nell") as Crewmate
	_talk = Conversation.find(world)
	_talk.process_mode = Node.PROCESS_MODE_PAUSABLE
	var over: CanvasLayer = CanvasLayer.new()
	over.layer = 80
	add_child(over)
	var words: DialogueBox = BOX.instantiate() as DialogueBox
	over.add_child(words)
	_talk.box = words
	var sounds: DialogueSounds = DialogueSounds.new()
	add_child(sounds)
	sounds.setup(_talk)


func is_talking() -> bool:
	return _talk.is_active()


func prompt() -> String:
	if is_talking() or not _days.village.is_about(WHO) or not nell.is_present() \
			or not _floor.covers(_player.global_position) or not _floor.covers(nell.global_position):
		return ""
	var near: bool = _player.global_position.distance_to(nell.global_position) < REACH
	return "Talk to %s" % nell.person.display_name if near else ""


func use() -> void:
	if _talk.begin(TALK, _player, nell, _section()):
		_player.camera_rig.show_point(nell.global_position + Vector3.UP * EYES)


func _section() -> StringName:
	var doing: DayBlock = _days.village.doing(WHO)
	if doing != null and doing.name == &"Bowls":
		return &"bowls"
	return &"afternoon" if _days.clock.now() >= AFTERNOON else DialogueTree.START
