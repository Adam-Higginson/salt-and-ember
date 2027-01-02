extends ResidentTalk
## A word with Nell across the bar. Others who can be talked to are added to this with
## [method ResidentTalk.offer], so the voyage has one dialogue box.

const WHO: StringName = &"Nell"
const TALK: StringName = &"inn_nell"
## From when Nell has the afternoon to talk about, in minutes since midnight. Before that it's
## the morning, and once the bowls are being set out it's those.
const AFTERNOON: int = 13 * 60 + 30

var nell: Crewmate

var _floor: RoomFloor


func setup(world: ReefWaters, days: VoyageDays, inn_floor: RoomFloor) -> void:
	open(world, days)
	_floor = inn_floor
	nell = world.get_node(^"Islanders/Neighbours/Nell") as Crewmate
	offer(WHO, nell, TALK, _both_in, _section)


func _both_in() -> bool:
	return _floor.covers(_player.global_position) and _floor.covers(nell.global_position)


func _section() -> StringName:
	var doing: DayBlock = _days.village.doing(WHO)
	if doing != null and doing.name == &"Bowls":
		return &"bowls"
	return &"afternoon" if _days.clock.now() >= AFTERNOON else DialogueTree.START
