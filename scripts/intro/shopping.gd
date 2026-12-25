extends RefCounted
## The three things Nell wants for supper (#840, #862), asked in one place: the
## list on screen, the journal, the kitchen and Nell all go by it.
##
## A flag says Nell has each, however it was come by: bought off Tom's or Jo's counter
## (#908), earned with Tom's crab pots (#1029) or got past the crab (#906). It's put by for her, so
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


## The list on screen: what you've been asked for so far, and whether you've got it. It grows
## as you hear of each thing, so there's only ever one to think about (#1036). The herring
## says what Tom wants for it, once he has: there's only one way to get it (#1029).
static func steps(state: DialogueState) -> Array[QuestNote.Step]:
	var thyme: String = "Thyme, up by the hives"
	if not has_thyme(state) and not state.is_set(&"home_bees_told"):
		# An older voyage, from when the thyme was in Bea's garden.
		thyme = "Ask Nell where the thyme is"
	var list: Array[QuestNote.Step] = [QuestNote.Step.new(thyme, has_thyme(state))]
	if wants_herring(state):
		list.append(QuestNote.Step.new(_herring_words(state), has_herring(state)))
	if wants_spice(state):
		list.append(QuestNote.Step.new("The spice", has_spice(state)))
	if has_thyme(state) and not state.is_set(&"home_supper_split"):
		list.append(QuestNote.Step.new("Show Clem, up by the hives"))
	return list


## Whether you've heard that the stew wants a herring, from anybody.
static func wants_herring(state: DialogueState) -> bool:
	return state.is_set(&"home_supper_split") or state.is_set(&"home_tom_told") \
			or has_herring(state)


## Whether the spice is yours to think about: Clem goes for it first.
static func wants_spice(state: DialogueState) -> bool:
	return state.is_set(&"home_crab_shown") or state.is_set(&"home_jo_told") \
			or has_spice(state) or (state.is_set(&"home_supper_split") and has_herring(state))


static func _herring_words(state: DialogueState) -> String:
	if has_herring(state) or not state.is_set(&"home_tom_told"):
		return "A herring"
	var pots: int = int(state.is_set(&"home_pot_near")) + int(state.is_set(&"home_pot_far"))
	return "Tell Tom his pots are in" if pots == 2 else "Tom's crab pots (%d of 2)" % pots
