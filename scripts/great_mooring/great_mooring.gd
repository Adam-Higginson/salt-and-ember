extends Node3D
## Standalone entry. Only the walking companion is needed from the night voyage.

const Companion = preload("res://scripts/night/clem_follows.gd")

var _exploring: bool = false

@onready var _player: Player3D = $Player
@onready var _clem: Crewmate = $Clem
@onready var _companion: Companion = $Companion


func _ready() -> void:
	_player.camera_rig.look_up = 35.0
	_player.face_towards(Vector3.ZERO)
	_companion.setup(_player, _clem)
	_companion.join()
	_clem.face_towards(Vector3.ZERO)


func _physics_process(delta: float) -> void:
	if not _exploring:
		_exploring = _player.travel.length_squared() > 0.01
	if _exploring:
		_companion.step(delta, false)
