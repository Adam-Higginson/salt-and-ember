@tool
class_name QuestAction
extends Resource
## One thing a quest does (#327), as a Resource you fill in in the Inspector:
## a stage's [member QuestStage.on_done] and the quest's
## [member Quest.on_complete] are lists of these. This is the base: it does
## nothing. The ones you can add are the classes that extend it (SetFlagAction,
## PlaySectionAction, LanternSaysAction, GiveItemAction): in an Inspector list,
## "Add Element" and then the arrow beside the empty slot offers each by name.
##
## A new kind of reward is one small class: extend this, [code]@export[/code]
## what it needs, and override [method perform], [method describe] and
## [method problems].


## Does it, for the quest [param _context] is for.
func perform(_context: QuestContext) -> void:
	pass


## A short phrase for the debug log: "set home_herbs", "give herring".
func describe() -> String:
	return "nothing"


## Everything wrong with this action, one sentence each (empty if it's fine).
## [param _quest] is the quest it's in, for its remarks file.
func problems(_quest: Quest, _registry: StoryRegistry) -> PackedStringArray:
	return PackedStringArray()
