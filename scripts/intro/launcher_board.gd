class_name LauncherBoard
extends Node3D
## The board by the mill where Gran's chain launchers hang (#904). Once Nell has
## asked for supper the player can take them; walking past is fine, because every
## errand can be done on foot. When cooking starts they're back on their pegs, so
## the telescope, the wood and the night are as they always were.
##
## Whether the player has them is the flag [code]has_chain_launchers[/code], which
## is saved.

const TOOL: HandTool = preload("res://data/tools/chain_launchers.tres")
## The free hour is between these two.
const FROM: StringName = &"home_family_supper"
const UNTIL: StringName = &"home_supper_cut"
const SCRIPT: StringName = &"look"

@export var player: Player3D

@onready var _hung: Node3D = $Hung
@onready var _reach: Interactable3D = $Reach


func _ready() -> void:
	for peg: Node in _hung.get_children():
		peg.add_child(HookLauncher.model_of(HookLauncher.GUN_ART, HookLauncher.GUN))
	_reach.interacted.connect(func(_who: Player3D) -> void: take())
	_reach.describe_interact = func(_who: Player3D) -> String: return prompt()
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	Game.dialogue.restored.connect(_refresh)
	_refresh()


## Whether it's the hour for them.
func is_free() -> bool:
	return Game.dialogue.is_set(FROM) and not Game.dialogue.is_set(UNTIL)


func is_taken() -> bool:
	return Game.dialogue.is_set(TOOL.owned_flag)


func prompt() -> String:
	if is_taken():
		return ""
	if not is_free():
		return "Look at the launchers"
	return "Your toolbar is full" if player.toolbar.is_full() else "Take the launchers"


## Takes them down, or only looks if it isn't the time. Returns whether they were taken.
func take() -> bool:
	var talk: Conversation = Conversation.find(self)
	if is_taken() or talk == null or talk.is_active() or (is_free() and player.toolbar.is_full()):
		return false
	if not is_free():
		talk.play(SCRIPT, player, &"launchers_hung")
		return false
	Game.dialogue.set_flag(TOOL.owned_flag)
	for i: int in Toolbar.SLOT_COUNT:
		if player.toolbar.get_tool(i) == TOOL:
			player.toolbar.select(i)
	talk.play(SCRIPT, player, &"launchers_taken")
	return true


func _on_flag_changed(flag: StringName, value: int) -> void:
	if flag == UNTIL and value > 0:
		_put_back()
	elif flag == TOOL.owned_flag:
		_refresh()


func _put_back() -> void:
	for i: int in Toolbar.SLOT_COUNT:
		if player.toolbar.get_tool(i) == TOOL:
			player.toolbar.set_tool(i, null)
	Game.dialogue.clear(TOOL.owned_flag)


func _refresh() -> void:
	_hung.visible = not is_taken()
