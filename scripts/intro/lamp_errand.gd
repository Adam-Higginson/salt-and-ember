extends RefCounted
## The lamp for Shrine Wood (#849), asked in one place: the note on screen, the
## gate, the player's belt and Clem all go by it.

## Owning it, and Clem having lit it at the gate. Flags, so both are saved.
const OWNED: StringName = &"home_lamp"
const LIT: StringName = &"home_lamp_lit"
## The note on screen without one. Jo hands it over with the spice (#862), so
## only a voyage from before that is ever sent for it.
const OBJECTIVE: String = "Ask Jo at the store for a lamp."


static func has_lamp(state: DialogueState) -> bool:
	return state.is_set(OWNED)
