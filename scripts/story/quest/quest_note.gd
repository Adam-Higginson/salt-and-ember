class_name QuestNote
extends RefCounted
## What to do next, as the slip at the side of the screen shows it
## ([ObjectiveSlip]): the quest's title and one thing to do, or a short list.

## One thing to do, with a box to tick.
class Step:
	var words: String
	var done: bool
	## A drawing to go with it, or an item to take the picture of. Both may be null.
	var picture: Texture2D
	var item: Item

	func _init(what: String, is_done: bool = false, drawing: Texture2D = null,
			thing: Item = null) -> void:
		words = what
		done = is_done
		picture = drawing
		item = thing


var quest: StringName
var stage: StringName
var title: String
var steps: Array[Step] = []
## The flag that says this was done, when it asks for something other than what
## finishes its stage. Empty goes by the stage.
var done_flag: StringName = &""


func _init(quest_id: StringName, stage_id: StringName, heading: String,
		things: Array[Step]) -> void:
	quest = quest_id
	stage = stage_id
	title = heading
	steps = things


## Whether [param other] is this same note, perhaps with more of it ticked. A
## note of one thing is a new one when its words change.
func is_same(other: QuestNote) -> bool:
	if other == null or quest != other.quest or stage != other.stage \
			or steps.size() != other.steps.size():
		return false
	return steps.size() != 1 or steps[0].words == other.steps[0].words


## Whether this has been done, now that [param next] is what to do. Within one
## stage the words only move on when what they asked for has been.
func is_finished(book: QuestBook, state: DialogueState, next: QuestNote) -> bool:
	if done_flag != &"":
		return state.is_set(done_flag)
	return book.is_stage_done(quest, stage) \
			or (next != null and next.quest == quest and next.stage == stage)
