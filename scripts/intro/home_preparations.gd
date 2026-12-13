extends Node3D
## The work each household finished for the landing. These props never block a path.
## Instance in home_islanders at its origin, so the ties line up with the village.

# The stone wall sits behind the stand-in facade. Offsets match Cottage6's lower sash.
const STONE_SASH: float = 1.736
const PLAIN_SASH: float = 2.508

var dialogue: DialogueState

@onready var _changes: Dictionary[StringName, Node3D] = {
	&"home_help_kit": $Kit,
	&"home_help_fern": $Fern,
	&"home_help_tess": $Tess,
	&"home_help_may": $May,
	&"home_help_mara": $Mara,
}
@onready var _sash: Node3D = $Mara/Shutters
@onready var _cottage: ThirdPartyModel = get_node_or_null(
		^"../../Island/Cottage6/Model") as ThirdPartyModel


func _ready() -> void:
	if dialogue == null:
		dialogue = Game.dialogue
	if _cottage != null:
		_cottage.dressed.connect(_fit_shutters)
		_fit_shutters(_cottage.model != null)
	dialogue.flag_changed.connect(_on_flag_changed)
	dialogue.restored.connect(_refresh)
	_refresh()


func _fit_shutters(painted: bool) -> void:
	_sash.position.z = STONE_SASH if painted else PLAIN_SASH


func _on_flag_changed(flag: StringName, value: int) -> void:
	if _changes.has(flag):
		_changes[flag].visible = value != 0


func _refresh() -> void:
	for flag: StringName in _changes:
		_changes[flag].visible = dialogue.is_set(flag)
