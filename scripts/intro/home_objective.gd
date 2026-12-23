extends RefCounted
## What the slip on screen says to do next on the home island. Mostly the
## stage's own objective from the quest file; the few that depend on more than
## the stage are here.

const Shopping = preload("res://scripts/intro/shopping.gd")
const LampErrand = preload("res://scripts/intro/lamp_errand.gd")


## The note for [param quest] at [param stage], or null when there is nothing to say.
static func note(quest: Quest, stage: QuestStage, state: DialogueState) -> QuestNote:
	if quest == null or stage == null:
		return null
	var steps: Array[QuestNote.Step] = []
	var done_flag: StringName = &""
	if quest.id == &"home_family" and stage.id == &"gather":
		if Shopping.is_done(state) and Shopping.has_thyme(state):
			return null
		steps = Shopping.steps(state)
	elif quest.id == &"home_family" and state.is_set(&"home_thyme_found") \
			and not state.is_set(&"home_thyme_shown") \
			and not state.is_set(&"home_supper_cut"):
		# You can go straight to the table without showing her.
		steps.append(QuestNote.Step.new("Show Nell the thyme you found."))
		done_flag = &"home_thyme_shown"
	else:
		var words: String = _words(quest, stage, state)
		if words.is_empty():
			return null
		steps.append(QuestNote.Step.new(words))
	var made: QuestNote = QuestNote.new(quest.id, stage.id, quest.title, steps)
	made.done_flag = done_flag
	return made


static func _words(quest: Quest, stage: QuestStage, state: DialogueState) -> String:
	if quest.id == &"home_wood" and stage.id == &"lamp":
		return LampErrand.OBJECTIVE
	# In the wood the trip to the hideout takes the note.
	if quest.id == &"home_sail" and state.is_set(&"home_wood_entered"):
		if not state.is_set(&"home_briar_cleared"):
			return "Follow Clem towards the shrine."
		if not state.is_set(&"find_twins_flag"):
			return "Take the side path to the hideout and fetch your flag."
		return "Hear what the Returners have to say."
	return stage.objective
