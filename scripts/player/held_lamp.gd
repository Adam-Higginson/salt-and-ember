extends Node
## Goes on a lamp that is held up (#849): it comes off the belt while it's in
## your hands, and lights when Clem lights it.

const LampErrand = preload("res://scripts/intro/lamp_errand.gd")

@onready var _lamp: Lantern = get_parent() as Lantern


func _ready() -> void:
	_lamp.remove_from_group(Lantern.GROUP)
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	_lamp.set_lit(Game.dialogue.is_set(LampErrand.LIT))
	get_tree().call_group(BeltLamp.GROUP, &"set_in_hand", true)


func _exit_tree() -> void:
	get_tree().call_group(BeltLamp.GROUP, &"set_in_hand", false)


func _on_flag_changed(flag: StringName, value: int) -> void:
	if flag == LampErrand.LIT:
		_lamp.set_lit(value != 0)
