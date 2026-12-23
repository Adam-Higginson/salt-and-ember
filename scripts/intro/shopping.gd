extends RefCounted
## The three things Nell wants for supper (#840, #862), asked in one place: the
## list on screen, the journal, the kitchen and Nell all go by it.
##
## The fish and the spice are paid for. Tom and Jo hand them over in
## conversation, which marks them sold, so a voyage that bought them with its
## own coins before #862 has them too.

const HERRING: StringName = &"shop.fishmonger.herring"
const SPICE: StringName = &"shop.general_store.spice_packet"
const THYME: StringName = &"home_supper_thyme"
## The fish and the thyme are the drawings from the journal's supper page. Nobody
## has drawn the spice, so it is a photograph of the packet.
const HERRING_PICTURE: Texture2D = preload("res://assets/journal/slip_herring.png")
const THYME_PICTURE: Texture2D = preload("res://assets/journal/slip_thyme.png")
const SPICE_ITEM: Item = preload("res://data/items/spice_packet.tres")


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


## The list on screen: each thing, who has it, and whether you've got it.
static func steps(state: DialogueState) -> Array[QuestNote.Step]:
	var thyme: String = "Gran's thyme, up by the hives"
	if not has_thyme(state) and not state.is_set(&"home_bees_told"):
		# An older voyage, from when the thyme was in Bea's garden.
		thyme = "Ask Nell where the thyme is"
	return [
		QuestNote.Step.new("Herring from Tom", has_herring(state), HERRING_PICTURE),
		QuestNote.Step.new("Spice from Jo", has_spice(state), null, SPICE_ITEM),
		QuestNote.Step.new(thyme, has_thyme(state), THYME_PICTURE),
	]
