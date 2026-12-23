extends DuelArena
## The Hollow's own place, to try by itself: open drowned_arena.tscn, press F6.

const START: Vector3 = Vector3(0.0, 0.1, 7.5)
const FOE_START: Vector3 = Vector3(1.8, 0.0, -1.6)

@onready var _place: DrownedPlace = $Drowned
@onready var _hollow: Crab = $Hollow


func _ready() -> void:
	super()
	_place.enter(player, _hollow)
	player.face_towards(_hollow.global_position)
	player.camera_rig.look_along(_hollow.global_position - player.global_position)


func _on_defeated(lost: Array[ItemInstance]) -> void:
	super(lost)
	if is_instance_valid(_hollow):
		_hollow.set_deferred(&"position", FOE_START)
