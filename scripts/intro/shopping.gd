extends RefCounted
## The three things Nell wants for supper (#840, #862), asked in one place: the
## list on screen, the journal, the kitchen and Nell all go by it.
##
## A flag says Nell has each, however it was come by: bought off Tom's or Jo's counter
## (#908), netted at the cove (#905) or got past the crab (#906). It's put by for her, so
## nothing in the player's bag counts.

const HERRING: StringName = &"home_supper_herring"
const SPICE: StringName = &"home_supper_spice"
const THYME: StringName = &"home_supper_thyme"


static func has_herring(state: DialogueState) -> bool:
	return state.is_set(HERRING) or state.is_set(&"home_supper_cut")


## A voyage saved while cooking, from before Nell asked for spice, needn't go
## back out for it.
static func has_spice(state: DialogueState) -> bool:
	return state.is_set(SPICE) or state.is_set(&"home_supper_cut")


static func has_thyme(state: DialogueState) -> bool:
	return state.is_set(THYME)


## Whether Tom's and Jo's things are both got.
static func is_done(state: DialogueState) -> bool:
	return has_herring(state) and has_spice(state)


## The list on screen: each thing, and whether you've got it. It doesn't say who from:
## there's always more than one way.
static func steps(state: DialogueState) -> Array[QuestNote.Step]:
	var thyme: String = "Thyme, up by the hives"
	if not has_thyme(state) and not state.is_set(&"home_bees_told"):
		# An older voyage, from when the thyme was in Bea's garden.
		thyme = "Ask Nell where the thyme is"
	return [
		QuestNote.Step.new("A herring", has_herring(state)),
		QuestNote.Step.new("The spice", has_spice(state)),
		QuestNote.Step.new(thyme, has_thyme(state)),
	]
