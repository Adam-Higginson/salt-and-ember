class_name LauncherBoard
extends LentTool
## The board by Tom's stall where Gran's chain launchers hang (#904), one on each peg. He
## hands them over himself, when he asks you to fetch his crab pots in (#1029).


func _ready() -> void:
	for peg: Node in ($Hung as Node3D).get_children():
		peg.add_child(HookLauncher.model_of(HookLauncher.GUN_ART, HookLauncher.GUN))
	super._ready()
