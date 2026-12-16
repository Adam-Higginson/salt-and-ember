@tool
class_name SeQuestPlay
extends RefCounted
## Which moment a quest stage is played at, for "Play this stage". The game
## starts at a moment (its location, its flags, where you stand) and then jumps
## the quest to the stage.


## The moment [param stage] of [param quest] is played at, or null if none will
## do. [param kept] is the one chosen for this quest before, which wins. Then
## one made for this very stage, one about the quest, and one in the open
## location ([param open_scene]), in that order.
static func choose(moments: Array[SeCatalogStory.Moment], quest: StringName,
		stage: StringName, open_scene: String, kept: StringName) -> SeCatalogStory.Moment:
	var best: SeCatalogStory.Moment = null
	var best_rank: int = 0
	for each: SeCatalogStory.Moment in moments:
		if each.id == kept:
			return each
		var rank: int = _rank(each, quest, stage, open_scene)
		# The list is in the moments' own order, so the first of equals stays.
		if rank >= 0 and (best == null or rank < best_rank):
			best = each
			best_rank = rank
	return best


## Whether [param moment] was made for this stage: it then plays as it is, its
## own cutscene included.
static func is_made_for(moment: SeCatalogStory.Moment, quest: StringName,
		stage: StringName) -> bool:
	return moment.quest == quest and moment.stage == stage


# Lower is better; -1 won't do.
static func _rank(moment: SeCatalogStory.Moment, quest: StringName, stage: StringName,
		open_scene: String) -> int:
	var scene: String = moment.scene
	if scene.begins_with("uid://"):
		scene = ResourceUID.ensure_path(scene)
	# A moment with no scene plays whichever location is open.
	if scene.is_empty() and open_scene.is_empty():
		return -1
	var here: bool = scene.is_empty() or scene == open_scene
	var tier: int = 2
	if is_made_for(moment, quest, stage):
		tier = 0
	elif moment.quest == quest or moment.flags.has(Quest.started_flag(quest)):
		tier = 1
	elif not here:
		return -1
	# One that only sets things up is better than one that opens with a show.
	var busy: bool = not moment.run.is_empty() \
			or moment.home_entry in [BeatPreset.HomeEntry.OPENING, BeatPreset.HomeEntry.NEW_GAME]
	return tier * 4 + (0 if here else 2) + (1 if busy else 0)
