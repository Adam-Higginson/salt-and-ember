class_name PadPress
extends RefCounted
## Whether an event is the moment a button went down or came up.
##
## A controller's trigger is a stick of sorts: one squeeze sends an event for every change in how
## far it is pulled, and [method InputEvent.is_action_pressed] is true for every one of them past
## halfway. So a toggle flickered and a knife cut many times over. For a trigger these ask
## [Input] whether this is the event that crossed the line.


## Whether [param event] is [param action] going down.
static func pressed(event: InputEvent, action: StringName) -> bool:
	if event is InputEventJoypadMotion:
		return event.is_action(action) and Input.is_action_just_pressed_by_event(action, event)
	return event.is_action_pressed(action)


## Whether [param event] is [param action] coming up.
static func released(event: InputEvent, action: StringName) -> bool:
	if event is InputEventJoypadMotion:
		return event.is_action(action) and Input.is_action_just_released_by_event(action, event)
	return event.is_action_released(action)
