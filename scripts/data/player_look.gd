class_name PlayerLook
extends RefCounted
## Who the player is: a boy or a girl, chosen when a new voyage begins
## ([LookChoice]) and kept in the save. [CharacterModel] dresses the player to
## match. The game holds the choice in [member GameState.look].

enum Body {
	BOY,
	GIRL,
}

## How tall the player's character is, boy or girl, in metres: about 11 or 12
## (#278). The camera, the reach and where the cutscenes put them are set
## for it.
const HEIGHT: float = 1.45


## [param body] as a word for the save file.
static func to_text(body: Body) -> String:
	return "girl" if body == Body.GIRL else "boy"


## The body saved as [param text]. Anything unknown is a boy, the first choice.
static func from_text(text: String) -> Body:
	return Body.GIRL if text == "girl" else Body.BOY
