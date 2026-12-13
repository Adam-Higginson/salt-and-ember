@tool
class_name QuestStage
extends Resource
## One objective of a [Quest] (#327), filled in in the Inspector. It is done
## the first time [member done_when] holds while the quest is going; then its
## [member on_done] actions run, whatever order the stages were done in.
## The quest's current stage is the first one not done, and that's where the
## lantern leans.

## This stage's name: lower case with underscores. Its progress flag is
## [code]quest.<quest>.<id>[/code], which saves, moments and conversations may
## say, so it is never changed after it is made.
@export var id: StringName = &""
## What the editor calls the stage ("Ask your twin"). Empty shows the id in
## words. The game doesn't show it.
@export var title: String = ""
## What makes the stage done: a flag or fact ([code]home_fish[/code]), or
## several joined by [code]and[/code]. Empty means it is never done by itself
## (a last "get to the boat" stage the story ends some other way).
@export var done_when: String = ""
## What happens the moment it's done, in order.
@export var on_done: Array[QuestAction] = []
## Where the lantern's flame leans while this is the current stage: a
## person's id ([code]fisherman[/code]) or a mark's name ([code]summit_chain[/code]).
## Empty leans nowhere.
@export var hint_target: StringName = &""
## What the lantern says if you dawdle here: a moment in the quest's remarks
## file. Empty says nothing.
@export var nudge: StringName = &""
## A short on-screen reminder. If empty the stage uses its journal entry.
@export var objective: String = ""
## What the player writes while this stage is current.
@export_multiline var journal: String = ""


## Whether [member done_when] holds for [param state]. A stage with no
## condition never does.
func is_met(state: DialogueState) -> bool:
	if done_when.strip_edges().is_empty():
		return false
	return DialogueCondition.holds(done_when, state)
