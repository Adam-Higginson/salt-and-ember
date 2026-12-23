extends DuelArena
## The Hollow's own place, to try by itself: open drowned_arena.tscn, press F6.

const START: Vector3 = Vector3(0.0, 0.1, 5.0)
const FOE_START: Vector3 = Vector3(0.0, 0.0, -2.5)

@onready var _place: DrownedPlace = $Drowned
@onready var _hollow: Crab = $Hollow


func _ready() -> void:
	super()
	_place.enter(player, _hollow)
	player.face_towards(_hollow.global_position)
	player.camera_rig.look_along(_hollow.global_position - player.global_position)


func _on_defeated(lost: Array[ItemInstance]) -> void:
	super(lost)
	player.face_towards(FOE_START)
	player.camera_rig.look_along(Vector3.FORWARD)
	if is_instance_valid(_hollow):
		_hollow.set_deferred(&"position", FOE_START)
		_hollow.set_deferred(&"unfolding", 2.9)
