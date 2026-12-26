class_name LentTool
extends Node3D
## Somewhere on the island a tool hangs that the player can borrow for the free hour
## (#904, #905). Once Nell has asked for supper they can take it; walking past is fine,
## because every errand can be done without. At [member back_at] it's back where it
## hung: the net as cooking starts, the launchers not until you go to bed (#1060).
##
## Whether the player has it is the tool's own flag ([code]has_chain_launchers[/code]),
## which is saved. Children: [code]Hung[/code], shown until it's taken, and
## [code]Reach[/code], the [Interactable3D].

## The free hour is between these two. It can be taken in it and not after.
const FROM: StringName = &"home_family_supper"
const UNTIL: StringName = &"home_supper_cut"
const SCRIPT: StringName = &"look"

@export var player: Player3D
@export var tool: HandTool
## When it's taken back off the player and hung up again.
@export_custom(PROPERTY_HINT_NONE, "story:flag") var back_at: StringName = UNTIL
## What it's called in the prompts: "Take the launchers".
@export var called: String = ""
## The sections of look.dlg for looking at it, and for taking it.
@export var looked: StringName = &""
@export var taken: StringName = &""
## Whether somebody hands it over in a conversation (Tom, #1029), so that it can only be
## looked at here.
@export var handed_over: bool = false
## Whether they have it by them for the hour, so there's nothing hanging here until it's back.
@export var kept_by_them: bool = false

@onready var _hung: Node3D = $Hung
@onready var _reach: Interactable3D = $Reach


func _ready() -> void:
	_reach.interacted.connect(func(_who: Player3D) -> void: take())
	_reach.describe_interact = func(_who: Player3D) -> String: return prompt()
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	Game.dialogue.restored.connect(_refresh)
	_refresh()


## Puts [param wanted] in [param who]'s hand if it's on their toolbar. Returns whether it is.
static func take_up(who: Player3D, wanted: HandTool) -> bool:
	if who == null:
		return false
	for i: int in Toolbar.SLOT_COUNT:
		if who.toolbar.get_tool(i) == wanted:
			who.toolbar.select(i)
			return true
	return false


## Whether it's the hour for it.
func is_free() -> bool:
	return Game.dialogue.is_set(FROM) and not Game.dialogue.is_set(UNTIL)


func is_taken() -> bool:
	return Game.dialogue.is_set(tool.owned_flag)


func prompt() -> String:
	if is_taken() or not _hung.visible:
		return ""
	if handed_over or not is_free():
		return "Look at %s" % called
	return "Your toolbar is full" if player.toolbar.is_full() else "Take %s" % called


## Takes it down, or only looks if it isn't the time. Returns whether it was taken.
func take() -> bool:
	var talk: Conversation = Conversation.find(self)
	if is_taken() or talk == null or talk.is_active():
		return false
	if handed_over or not is_free():
		if not _hung.visible:
			return false
		talk.play(SCRIPT, player, looked)
		return false
	if player.toolbar.is_full():
		return false
	Game.dialogue.set_flag(tool.owned_flag)
	for i: int in Toolbar.SLOT_COUNT:
		if player.toolbar.get_tool(i) == tool:
			player.toolbar.select(i)
	talk.play(SCRIPT, player, taken)
	return true


func _on_flag_changed(flag: StringName, value: int) -> void:
	if flag == back_at and value > 0:
		_put_back()
	elif flag == tool.owned_flag or flag == FROM:
		_refresh()
		if handed_over and flag == tool.owned_flag and value > 0:
			# Once the player has been given it.
			take_up.call_deferred(player, tool)


func _put_back() -> void:
	for i: int in Toolbar.SLOT_COUNT:
		if player.toolbar.get_tool(i) == tool:
			player.toolbar.set_tool(i, null)
	Game.dialogue.clear(tool.owned_flag)
	_refresh()


func _refresh() -> void:
	_hung.visible = not is_taken() and not (kept_by_them and is_free())
