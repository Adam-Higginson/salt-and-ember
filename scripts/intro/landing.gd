extends Node3D
## The two volunteers leave their posts during supper. Their original bodies
## move with them so there is never a second Tess or Fern to talk to.

var _homes: Dictionary[Crewmate, Transform3D] = {}
var _spots: Dictionary[Crewmate, Marker3D] = {}


func _ready() -> void:
	for resident: String in ["Tess", "Fern"]:
		var person: Crewmate = get_node_or_null("../Neighbours/" + resident) as Crewmate
		if person != null:
			_homes[person] = person.global_transform
			_spots[person] = get_node(resident + "Spot") as Marker3D
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	Game.dialogue.restored.connect(_stage)
	_stage()


func _on_flag_changed(flag: StringName, _value: int) -> void:
	if flag == &"home_stew" or flag == &"home_reported":
		_stage()


func _stage() -> void:
	var here: bool = Game.dialogue.is_set(&"home_stew") and Game.dialogue.is_set(&"home_reported")
	visible = here
	for visitor: Node in get_children():
		if visitor is Crewmate:
			(visitor as Crewmate).set_present(here)
	for person: Crewmate in _homes:
		person.global_transform = _spots[person].global_transform if here else _homes[person]
