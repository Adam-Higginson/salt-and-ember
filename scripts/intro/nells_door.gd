@tool
extends StoryTrigger
## Keep the story conditions and repeat visits, but require a deliberate interaction.

## Hold the inside handle while Clem comes downstairs and Nell gives her warning.
var waiting_for_warning: bool = false:
	set(value):
		waiting_for_warning = value
		_refresh()

var _handle: Interactable3D

@onready var _shape: CollisionShape3D = $Shape


func _ready() -> void:
	if Engine.is_editor_hint():
		super()
		return
	_handle = Interactable3D.new()
	_handle.name = "Handle"
	add_child(_handle)
	var reach: CollisionShape3D = CollisionShape3D.new()
	reach.shape = _shape.shape
	reach.position = _shape.position
	_handle.add_child(reach)
	_handle.describe_interact = func(_player: Player3D) -> String: return "Open door"
	_handle.interacted.connect(play_for)
	_physics_process(0.0)


func _physics_process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	if _handle:
		var outside: bool = cutscene == &"into_nells"
		_handle.enabled = not waiting_for_warning and is_ready_to_play() \
				and not (outside and Game.dialogue.is_set(&"home_twins_asleep"))
