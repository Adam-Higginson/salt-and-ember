extends RefCounted
## The three things Nell wants for supper (#840, #862), asked in one place: the
## note and pictures on screen, the journal, the kitchen and Nell all go by it.
##
## The fish and the spice are paid for. Tom and Jo hand them over in
## conversation, which marks them sold, so a voyage that bought them with its
## own coins before #862 has them too.

const HERRING: StringName = &"shop.fishmonger.herring"
const SPICE: StringName = &"shop.general_store.spice_packet"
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


## The note on screen: what is still to fetch and who has it, or "" once
## nothing is.
static func objective(state: DialogueState) -> String:
	var things: PackedStringArray = PackedStringArray()
	if not has_herring(state):
		things.append("the herring from Tom")
	if not has_spice(state):
		things.append("the spice from Jo")
	if not has_thyme(state):
		things.append("Gran's wild thyme from up by the hives")
	if things.is_empty():
		return ""
	var last: String = things[things.size() - 1]
	things.remove_at(things.size() - 1)
	return "Fetch %s." % (last if things.is_empty() else "%s and %s" % [", ".join(things), last])
