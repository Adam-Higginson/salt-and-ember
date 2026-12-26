class_name ViewButton
extends RefCounted
## The controller's View button, which does two things (#1100): tapped it is the journal, held
## it is the map. It listens at the window and sends on the action meant, as an
## [InputEventAction], so whatever reads the [code]journal[/code] and [code]local_map[/code]
## actions needs only to leave the button's own events alone ([method is_raw]). The keys do one
## thing each and aren't touched.

## How long it is held before it means the map, in seconds.
const HOLD_SECONDS: float = 0.35
const _TAP: StringName = &"view_tap"
const _HOLD: StringName = &"view_hold"

static var _down: bool = false
static var _sent: bool = false
static var _held: float = 0.0
static var _tree: SceneTree = null


## Starts listening, once, from the [code]Game[/code] autoload.
static func watch(tree: SceneTree) -> void:
	_tree = tree
	if not tree.root.window_input.is_connected(_note):
		tree.root.window_input.connect(_note)
		tree.process_frame.connect(_tick)


## Forgets a press half made. For tests.
static func reset() -> void:
	_down = false
	_sent = false


## Whether [param event] is the button itself, which nothing but this class should act on.
static func is_raw(event: InputEvent) -> bool:
	return event is InputEventJoypadButton \
			and (event as InputEventJoypadButton).button_index == JOY_BUTTON_BACK


## Whether [param event] is what a tap of the button was turned into.
static func is_tap(event: InputEvent) -> bool:
	return event.has_meta(_TAP)


## Whether [param event] is what holding the button was turned into.
static func is_hold(event: InputEvent) -> bool:
	return event.has_meta(_HOLD)


## Sends what holding the button means, as after the journal has shut to make way for the map.
static func send_hold() -> void:
	_send(&"local_map", _HOLD)


static func _note(event: InputEvent) -> void:
	if not is_raw(event):
		return
	if event.is_pressed():
		_down = true
		_sent = false
		_held = 0.0
		return
	if _down and not _sent:
		_send(&"journal", _TAP)
	_down = false


static func _tick() -> void:
	if not _down or _sent:
		return
	_held += _tree.root.get_process_delta_time()
	if _held >= HOLD_SECONDS:
		_sent = true
		send_hold()


static func _send(action: StringName, mark: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		event.set_meta(mark, true)
		Input.parse_input_event(event)
