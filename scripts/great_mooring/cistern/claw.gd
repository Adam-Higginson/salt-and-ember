extends Grapple
## The standalone playtest keeps the campaign toolbar untouched. The rooms choose
## the catch, while the ordinary launcher owns the hook, winch and player flight.


func _ready() -> void:
	var detector: InteractionDetector3D = player.get_node("InteractionDetector") as InteractionDetector3D
	var miss: Callable = detector.describe_miss
	var hold: Callable = detector.describe_hold
	super()
	set_process_unhandled_input(false)
	detector.describe_miss = miss
	detector.describe_hold = hold


func is_in_hand() -> bool:
	return true
