class_name AskTheBees
extends Node3D
## Finding Gran's wild thyme (#792): two hives on the ridge, each with its own
## line of bees, and the patch the green hive's bees fly to, over the brow where
## it looks as if there's only a drop. Nell sends you ("ask the bees",
## nells_journal.dlg), the honey on her shelf says which hive, and the bees show
## the way. Nothing here points at the patch for you.
##
## The words are in look.dlg. This hands each [Beehive] its [BeeLine], lets you
## pick the thyme, and sends the bees home at bedtime.

const THYME: Item = preload("res://data/items/thyme.tres")
const WORDS: StringName = &"look"

## Each hive's line: its [member BeeLine.hive] says whose.
@export var lines: Array[BeeLine] = []
## Where you pick the thyme.
@export var thyme: Interactable3D
## What hums: at the hives and over the patch.
@export var hums: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	thyme.interacted.connect(pick)
	thyme.describe_interact = func(_player: Player3D) -> String: return prompt()
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	_introduce.call_deferred()
	_refresh()


func _exit_tree() -> void:
	if Game.dialogue.flag_changed.is_connected(_on_flag_changed):
		Game.dialogue.flag_changed.disconnect(_on_flag_changed)


## What Interact says at the patch.
func prompt() -> String:
	return "Pick wild thyme" if is_wanted() else "Look at the thyme"


## Whether Nell is waiting for some.
func is_wanted() -> bool:
	return Game.dialogue.is_set(&"home_bees_told") \
			and not Game.dialogue.is_set(&"home_supper_thyme")


## Picks a sprig for [param player], if it's wanted. With your hands full it's
## still picked: Nell's range hands you the sprig when the stew wants it.
## Returns whether you got one.
func pick(player: Player3D) -> bool:
	var talk: Conversation = Conversation.find(self)
	if talk == null or talk.is_active():
		return false
	if not is_wanted():
		talk.play(WORDS, player, &"thyme_patch")
		return false
	player.toolbar.add(ItemInstance.new(THYME, ItemInstance.MIN_QUALITY))
	talk.play(WORDS, player, &"thyme_picked")
	Game.dialogue.set_flag(&"home_thyme_found")
	Game.dialogue.set_flag(&"home_supper_thyme")
	return true


func _introduce() -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(Beehive.GROUP):
		var hive: Beehive = node as Beehive
		for line: BeeLine in lines:
			if hive != null and line.hive == hive.hive:
				hive.bees = line
				hive.answered.connect(_on_answered.bind(line))


# One string of bees to follow at a time: the hive you asked last.
func _on_answered(theirs: BeeLine) -> void:
	for line: BeeLine in lines:
		line.bustle = 1.0 if line == theirs else 0.0


func _on_flag_changed(flag: StringName, _value: int) -> void:
	if flag == &"home_bedtime":
		_refresh()


# Bees are in bed before you are.
func _refresh() -> void:
	var about: bool = not Game.dialogue.is_set(&"home_bedtime")
	for line: BeeLine in lines:
		line.visible = about
	for hum: AudioStreamPlayer3D in hums:
		if about and not hum.playing:
			hum.play()
		elif not about:
			hum.stop()
