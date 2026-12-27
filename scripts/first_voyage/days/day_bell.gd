class_name DayBell
extends Node
## Rings the hours by hand. A few seconds before each one the ringer goes back to the rope, then
## hauls on it, one pull to a stroke, just as [HomeErrand] has them ring the sundown bells.
##
## If they aren't at the tower nobody rings for them: that hour goes by unrung.

## The hour's bell has been rung.
signal rung(minute: int)

## Both hands on the rope. The times are where in the clip they join it, reach for the rope and
## have it lowest ([HomeErrand] has the same clip and says how they were found).
const PULL: StringName = &"Haul_Rope"
const PULL_BOTTOM: float = 0.27
const PULL_JOINS: float = 0.75
const REACHES_FOR: float = 0.55
const LET_GO: float = 0.6
const ARMS_DOWN: float = 0.6
const PULL_PATIENCE: float = 3.5
const STRIKES: int = 3
## Minutes of the clock before the hour that they go back to the rope.
const AHEAD: float = 8.0
## Nearer the tower than this they can ring it, in metres.
const NEAR: float = 6.0

var is_ringing: bool = false

var _tower: BellTower


func _ready() -> void:
	_tower = get_tree().get_first_node_in_group(BellTower.GROUP) as BellTower


func can_ring(who: Crewmate) -> bool:
	return _tower != null and not is_ringing and not _tower.is_ringing() \
			and who.global_position.distance_to(_tower.global_position) < NEAR


## Has [param who] ring the hour at [param minute].
func ring(who: Crewmate, minute: int) -> void:
	is_ringing = true
	var routine: Islander = who.get_node(^"Routine") as Islander
	var animator: CrewAnimator = routine.animator
	var pulls: bool = animator != null and routine.place == Islander.Place.HOME \
			and not animator.is_directed() \
			and animator.direct(PULL, &"loop", PULL_JOINS, REACHES_FOR)
	var puller: CharacterModel = animator.character if pulls else null
	_tower.ring(STRIKES, -1.0, _haul.bind(puller) if pulls else Callable())
	var left: float = STRIKES * (PULL_PATIENCE if pulls else _tower.peal_gap) + 2.0
	while is_inside_tree() and _tower.is_ringing() and left > 0.0:
		await get_tree().create_timer(0.1, false).timeout
		left -= 0.1
	if pulls and is_inside_tree():
		await get_tree().create_timer(LET_GO, false).timeout
		if is_instance_valid(animator):
			animator.release_pose(ARMS_DOWN)
	is_ringing = false
	rung.emit(minute)


# Returns as they start to haul, just long enough before their hands are lowest for the bell to
# swing out.
func _haul(puller: CharacterModel) -> void:
	var start: float = fposmod(PULL_BOTTOM - _tower.swing_out_seconds(),
			maxf(puller.clip_length(PULL), 0.1))
	var last: float = puller.clip_time()
	var waited: float = 0.0
	while waited < PULL_PATIENCE and is_inside_tree():
		await get_tree().process_frame
		var now: float = puller.clip_time()
		var went_round: bool = now < last
		if (last < start and (now >= start or went_round)) or (went_round and now >= start):
			return
		last = now
		waited += get_process_delta_time()
