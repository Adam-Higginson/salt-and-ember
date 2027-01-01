extends Node3D
## Isolated practice only. No story flags, rewards or checkpoints.

@onready var keeper: Chainkeeper = $Chainkeeper
@onready var player: Player3D = $Player
var _ready_for: float = 0.0


func _ready() -> void:
	if not player.toolbar.has_item(&"frying_pan"):
		player.toolbar.add(ItemInstance.new(preload("res://data/items/frying_pan.tres")))
	player.face_towards(keeper.global_position)
	player.camera_rig.look_along(keeper.global_position - player.global_position)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(keeper) or keeper.life <= 0:
		return
	if keeper.active or not player.controls_enabled or not player.is_on_floor():
		_ready_for = 0.0
		return
	_ready_for += delta
	if _ready_for >= 1.0:
		keeper.begin(player)
