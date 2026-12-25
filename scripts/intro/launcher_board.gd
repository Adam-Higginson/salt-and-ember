class_name LauncherBoard
extends LentTool
## The board by the mill where Gran's chain launchers hang (#904), one on each peg. Two
## rings above it lead up to the hives path, which it says as you pass (#996).

## How near the board the words show, in metres: before they're taken, and after.
const PASSING: float = 6.0
const LEARNING: float = 9.0


func _ready() -> void:
	for peg: Node in ($Hung as Node3D).get_children():
		peg.add_child(HookLauncher.model_of(HookLauncher.GUN_ART, HookLauncher.GUN))
	super._ready()
	add_to_group(KeyHint.GROUP)


## What [KeyHint] says here: what they're for until they're taken, then how to fire one.
func hud_hint() -> String:
	if not is_free() or not player.controls_enabled or Game.dialogue.is_set(&"home_thyme_found"):
		return ""
	var held: ItemInstance = player.toolbar.top()
	var away: float = global_position.distance_to(player.global_position)
	if not is_taken():
		var near: bool = away < PASSING and (held == null or held.item.id != &"heather")
		return "Gran's launchers: a quick way up to the hives path" if near else ""
	return "Hold, and aim at a gold ring" if away < LEARNING and _is_in_hand() else ""


func hud_hint_action() -> StringName:
	return &"interact" if is_taken() else &""


func _is_in_hand() -> bool:
	return player.toolbar.selected_tool() == tool
