extends DuelArena
## The Hollow's own place, to try by itself: open drowned_arena.tscn, press F6.
## Set [member start_at] to begin at a later stage.

const Hollow = preload("res://hollow/hollow.gd")

@export var start_at: Reckoning.Act = Reckoning.Act.DUEL

@onready var _place: DrownedPlace = $Drowned
@onready var _hollow: Hollow = $Hollow
@onready var _reckoning: Reckoning = $Reckoning


func _ready() -> void:
	super()
	_place.enter(player, _hollow)
	player.face_towards(_hollow.global_position)
	# A little to one side, or you would hide it.
	player.camera_rig.look_along((_hollow.global_position - player.global_position) \
			.rotated(Vector3.UP, 0.17))
	_reckoning.begin(player, _hollow, _place)
	if start_at != Reckoning.Act.DUEL:
		_hollow.cycle.reset(_reckoning.ends[start_at - 1])
