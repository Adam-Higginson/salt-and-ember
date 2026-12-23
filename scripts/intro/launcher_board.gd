class_name LauncherBoard
extends LentTool
## The board by the mill where Gran's chain launchers hang (#904), one on each peg.


func _ready() -> void:
	for peg: Node in ($Hung as Node3D).get_children():
		peg.add_child(HookLauncher.model_of(HookLauncher.GUN_ART, HookLauncher.GUN))
	super._ready()
