class_name ScriptedInput
extends RefCounted
## Presses actions for the tools the way a player's device does, and times
## holds by the game's clock (#599).
##
## [code]Input.action_press[/code] only changes what polling reads: nothing
## listening in [code]_input[/code] or [code]_unhandled_input[/code] ever hears
## of it. This sends an event, so both do.


## Presses or releases [param action], delivered at once.
static func send(action: StringName, pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(event)
	# Events wait in a buffer until the next frame; empty it, so this one lands
	# on the tick it was sent on.
	Input.flush_buffered_events()


## How many physics ticks make up [param seconds] of game time.
static func ticks_in(seconds: float) -> int:
	return ceili(seconds * Engine.physics_ticks_per_second - 0.0001)


## Holds [param action] down for [param ticks] physics ticks, then lets go.
static func hold(tree: SceneTree, action: StringName, ticks: int) -> void:
	send(action, true)
	for tick: int in ticks:
		await tree.physics_frame
	send(action, false)
