class_name TwinLook
extends Node
## Dresses your twin as the other kid (#295): whichever of the boy and the
## girl the player didn't choose at the start ([member GameState.look], #278).
## Add it before the twin's [CharacterModel] among their siblings, so it has
## chosen their look before the model first dresses; it follows the choice if
## the player changes it.

## The twin's body, which has the boy's and the girl's parts to choose from.
@export var figure: CharacterModel


func _ready() -> void:
	apply()
	Game.look_changed.connect(func(_body: PlayerLook.Body) -> void: apply())


## Gives the figure the parts of the kid the player isn't.
func apply() -> void:
	if figure != null:
		figure.parts_override = parts_for(Game.look, figure.boy, figure.girl)


## The parts of the other kid: the girl's when the player is a boy, else the
## boy's.
static func parts_for(player: PlayerLook.Body, boy: CharacterParts,
		girl: CharacterParts) -> CharacterParts:
	return girl if player == PlayerLook.Body.BOY else boy
