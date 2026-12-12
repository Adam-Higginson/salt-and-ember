class_name EveningCues
extends CueHandler
## The home island's evening light, on cue (#432).
##
## [code]@evening dusk[/code] puts the scene's [EveningLight] at the step of
## that name and the cutscene plays under it, whatever the errand has reached.
## An authored scene is composed under one light; without this it inherits
## whichever step the player happens to be at, and the opening cinematic in
## particular lost its sun, washed into a paler horizon.
##
## The light is borrowed, not taken: when the cutscene ends it goes back to
## the step the errand says, so the island's evening carries on as it was
## (see [method EveningLight.step_for]). A script that means to change the
## evening for good should move the errand on instead.
##
## [code]@evening errand 3.0[/code] hands the light back early, easing it over
## those seconds to the step the errand is at. The opening cinematic is staged
## in dusk, and the errand starts in a paler golden sunset: snapping between
## them when the cutscene ends showed as a jump, so the film eases it across
## its closing glide instead.
##
## The names are the looks' labels in [code]data/art/evening[/code] and
## [code]dusk[/code] for the scene as it was built.

## The name that means "whatever step the errand is at".
const ERRAND: String = "errand"

## Whether a cue in this cutscene has borrowed the light.
var _borrowed: bool = false


func cues() -> Array[StringName]:
	return [&"evening"]


func _perform(_cue: StringName, args: PackedStringArray) -> void:
	var light: EveningLight = _evening_light()
	if light == null:
		warn("@evening: this scene has no evening light")
		return
	if args[0] == ERRAND:
		_borrowed = false
		var seconds: float = args[1].to_float() if args.size() > 1 else 0.0
		light.ease_to(EveningLight.step_for(Game.quests.done_count(light.quest)), seconds)
		return
	var step: int = light.step_named(args[0])
	if step < 0:
		warn("@evening %s: the steps are %s" % [args[0], ", ".join(light.step_names())])
		return
	_borrowed = true
	light.snap_to(step)


func _on_ended(_tree_id: StringName) -> void:
	_give_it_back()


## Puts the light back where the errand says it should be. Does nothing if no
## cue borrowed it.
func _give_it_back() -> void:
	if not _borrowed:
		return
	_borrowed = false
	var light: EveningLight = _evening_light()
	if light == null:
		return
	light.snap_to(EveningLight.step_for(Game.quests.done_count(light.quest)))


func _evening_light() -> EveningLight:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(EveningLight.GROUP) as EveningLight
