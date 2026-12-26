class_name ActionPrompt
extends VBoxContainer
## The corner prompt saying what Interact and Use tool would do right now,
## with a separate keycap for each action. Each line
## hides when its button would do nothing.
##
## On keyboard and mouse it names the mouse buttons, as in Stardew Valley
## ("[RMB] Put down Tomato", "[LMB] Chop"); E and F still work. After a
## controller press it names Xbox buttons instead, until the keyboard or mouse
## is used again.
##
## Display only: the words come from the player's [InteractionDetector3D],
## which asks the focused prop, or with nothing in front, from their [Dodge]
## (locked on, Interact dodges). [Hud3D] hands it the player.

## Whose button names to show.
enum Device { KEYBOARD_MOUSE, PAD }

## How far a stick must move to count as using the controller, so a resting
## stick's drift doesn't switch the names.
const STICK_THRESHOLD: float = 0.5

const MAX_WORDS_WIDTH: float = 136.0
const KEY_HEIGHT: float = 13.0
const KEY_GAP: float = 4.0

## What Interact does while there is no player to ask, as in a shot with the HUD
## away. Empty for nothing.
var says: String = "":
	set(value):
		says = value
		if is_node_ready():
			refresh()
## Whose button names are shown: the last device used.
var device: Device:
	get:
		return _device

var _device: Device = Device.KEYBOARD_MOUSE
var _detector: InteractionDetector3D = null
var _dodge: Dodge = null
var _player: Player3D = null


@onready var _interact_line: Label = $InteractLine
@onready var _tool_line: Label = $ToolLine
@onready var _journal_line: Label = Label.new()
@onready var _fill_bar: ProgressBar = ProgressBar.new()


func _ready() -> void:
	_journal_line.theme_type_variation = &"HudLabel"
	add_child(_journal_line)
	_journal_line.hide()
	add_to_group(&"hud_actions")
	add_to_group(&"interface_preferences")
	# Grow left with the longest phrase. Every row then shares one key column.
	offset_left = offset_right
	add_theme_constant_override(&"separation", 2)
	for row: Label in [_interact_line, _tool_line, _journal_line]:
		HearthUI.caption(row)
		row.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.size_flags_horizontal = Control.SIZE_FILL
		var key: Label = Label.new()
		key.name = "Keycap"
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key.add_theme_font_override(&"font", HearthUI.BODY)
		key.add_theme_font_size_override(&"font_size", 8)
		row.add_child(key)
	add_child(_fill_bar)
	_fill_bar.custom_minimum_size = Vector2(80, 5)
	_fill_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fill_bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	_fill_bar.add_theme_stylebox_override(&"background",
			HearthUI.panel(HearthUI.INK, HearthUI.BRASS, 2))
	_fill_bar.add_theme_stylebox_override(&"fill",
			HearthUI.panel(Color("66bdc5"), Color("a3e1df"), 2))
	_fill_bar.max_value = 1.0
	_fill_bar.show_percentage = false
	_fill_bar.hide()
	_show_lines("", "")


## A prompt of its own, in the HUD's corner, for a scene to set [member says] on.
static func make() -> ActionPrompt:
	var prompt: ActionPrompt = ActionPrompt.new()
	for line: String in ["InteractLine", "ToolLine"]:
		var row: Label = Label.new()
		row.name = line
		row.theme_type_variation = &"HudLabel"
		prompt.add_child(row)
	prompt.anchor_left = 1.0
	prompt.anchor_right = 1.0
	prompt.offset_left = -164.0
	prompt.offset_top = 6.0
	prompt.offset_right = -6.0
	prompt.offset_bottom = 30.0
	prompt.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return prompt


# Every frame, because what the buttons would do depends on what's in front of
# the player as well as what they hold, and both change as they walk.
func _process(_delta: float) -> void:
	refresh()


# _input rather than _unhandled_input: it sees every press first, even ones
# the game then handles, and never marks them handled.
func _input(event: InputEvent) -> void:
	# Releasing a held key after picking up the pad is still pad play.
	if event is InputEventKey or event is InputEventMouseButton:
		if event.is_pressed() and not event.is_echo():
			_device = Device.KEYBOARD_MOUSE
	elif event is InputEventMouseMotion:
		if not (event as InputEventMouseMotion).relative.is_zero_approx():
			_device = Device.KEYBOARD_MOUSE
	elif event is InputEventJoypadButton and event.is_pressed():
		_device = Device.PAD
	elif event is InputEventJoypadMotion \
			and absf((event as InputEventJoypadMotion).axis_value) > STICK_THRESHOLD:
		_device = Device.PAD


func refresh_interface() -> void:
	for row: Label in [_interact_line, _tool_line, _journal_line]:
		var key: Label = row.get_node("Keycap") as Label
		if key.has_meta(&"device"):
			key.remove_meta(&"device")
	refresh()


## Starts prompting for [param player].
func setup(player: Player3D) -> void:
	_player = player
	_detector = player.get_node("InteractionDetector") as InteractionDetector3D
	_dodge = player.get_node_or_null("Dodge") as Dodge


## Re-reads what the buttons would do and updates the lines. Runs every
## frame; tests call it to check the lines without waiting for one.
func refresh() -> void:
	if _detector == null:
		_show_lines(says, "")
		return
	_journal_line.visible = is_instance_valid(_player) and _player.controls_enabled \
			and Game.dialogue.is_set(RecipeBook.OWNED_FLAG)
	if _journal_line.visible:
		_present(_journal_line, &"journal", "Journal")
	_fill_bar.visible = is_instance_valid(_player) and _player.fill_progress >= 0.0
	if _fill_bar.visible:
		_fill_bar.value = _player.fill_progress
		_interact_line.hide()
		_present(_tool_line, &"", "Filling pot…")
		return
	var interact: String = _detector.interact_prompt()
	# Only with nothing in front at all: a prop there takes the press.
	if not is_instance_valid(_detector.focused) and _dodge != null:
		interact = _dodge.prompt()
	var held: String = _detector.hold_prompt()
	# Holding is aiming the launchers, which on a pad is the left trigger's and not X's.
	var asks: StringName = &"interact"
	if not held.is_empty() and not is_instance_valid(_detector.focused):
		interact = held
		if _device == Device.PAD:
			asks = &"lock_on"
	if _detector.duelling or not _detector.duel_prompts.is_empty():
		# With something to drink in hand, Use isn't what the fight says it is.
		var meal: String = _detector.meal_prompt()
		var prompts: Dictionary[StringName, String] = {}
		if not meal.is_empty():
			prompts[&"use_tool"] = meal
		prompts.merge(_detector.duel_prompts)
		_show_duel(prompts)
	else:
		_show_lines(interact, _detector.tool_prompt(), asks)


## The name of the button of device [param on] bound to [param action]: on
## keyboard and mouse, the mouse button like "RMB" if there is one, otherwise
## the first key like "W"; on a controller, an Xbox button like "X". "?" if
## nothing fits.
static func button_name(action: StringName, on: Device) -> String:
	var key_name: String = "?"
	var wheel: String = "?"
	for event: InputEvent in InputMap.action_get_events(action):
		if on == Device.PAD and event is InputEventJoypadButton:
			return pad_button_name((event as InputEventJoypadButton).button_index)
		if on == Device.PAD and event is InputEventJoypadMotion:
			match (event as InputEventJoypadMotion).axis:
				JOY_AXIS_TRIGGER_LEFT:
					return "LT"
				JOY_AXIS_TRIGGER_RIGHT:
					return "RT"
		if on == Device.KEYBOARD_MOUSE and event is InputEventMouseButton:
			var button: MouseButton = (event as InputEventMouseButton).button_index
			# Few think of the wheel as a button (#997): a key is named instead, if there is one.
			if button != MOUSE_BUTTON_MIDDLE:
				return mouse_button_name(button)
			wheel = mouse_button_name(button)
		if event is InputEventKey and key_name == "?":
			key_name = OS.get_keycode_string((event as InputEventKey).physical_keycode)
	if on == Device.PAD:
		return "?"
	return key_name if key_name != "?" else wheel


## The colour a controller's face button is lettered in.
static func pad_colour(binding: String) -> Color:
	match binding:
		"X":
			return Color("93d1ff")
		"B":
			return Color("ff947c")
		"A":
			return Color("a6dfa5")
		"Y":
			return Color("ffdc79")
	return HearthUI.IVORY


## A short name for a mouse button.
static func mouse_button_name(index: MouseButton) -> String:
	match index:
		MOUSE_BUTTON_LEFT:
			return "LMB"
		MOUSE_BUTTON_RIGHT:
			return "RMB"
		MOUSE_BUTTON_MIDDLE:
			return "MMB"
	return "Mouse %d" % index


## The Xbox name of a controller button, as Godot numbers them (Godot uses
## Xbox's layout, so A is 0 and B is 1).
static func pad_button_name(index: JoyButton) -> String:
	match index:
		JOY_BUTTON_A:
			return "A"
		JOY_BUTTON_B:
			return "B"
		JOY_BUTTON_X:
			return "X"
		JOY_BUTTON_Y:
			return "Y"
		JOY_BUTTON_LEFT_SHOULDER:
			return "LB"
		JOY_BUTTON_RIGHT_SHOULDER:
			return "RB"
		JOY_BUTTON_BACK:
			return "View"
		JOY_BUTTON_START:
			return "Menu"
		JOY_BUTTON_LEFT_STICK:
			return "LS"
		JOY_BUTTON_RIGHT_STICK:
			return "RS"
		JOY_BUTTON_DPAD_UP:
			return "D-pad Up"
		JOY_BUTTON_DPAD_DOWN:
			return "D-pad Down"
		JOY_BUTTON_DPAD_LEFT:
			return "D-pad Left"
		JOY_BUTTON_DPAD_RIGHT:
			return "D-pad Right"
	return "Button %d" % index


func _show_duel(prompts: Dictionary[StringName, String]) -> void:
	var rows: Array[Label] = [_interact_line, _tool_line]
	var actions: Array[StringName] = prompts.keys()
	for at: int in rows.size():
		if at < actions.size():
			_present(rows[at], actions[at], prompts[actions[at]])
		else:
			rows[at].hide()


func _show_lines(interact_text: String, tool_text: String, asks: StringName = &"interact") -> void:
	_present(_interact_line, asks, interact_text)
	_present(_tool_line, &"use_tool", tool_text)


# Keep the sentence as real, wrappable text. A remapped button can be as long
# as "D-pad Right", so the inset follows its measured width.
func _present(row: Label, action: StringName, words: String) -> void:
	row.visible = not words.is_empty()
	if not row.visible:
		return
	var key: Label = row.get_node("Keycap") as Label
	var binding: String = button_name(action, _device) if action != &"" else ""
	var round_key: bool = _device == Device.PAD and binding.length() == 1
	if row.text == words and key.text == binding and key.has_meta(&"device") \
			and key.get_meta(&"device") == _device:
		return
	key.set_meta(&"device", _device)
	row.text = words
	key.text = binding
	key.visible = not binding.is_empty()
	var inset: float = 0.0
	if key.visible:
		var cap: StyleBoxFlat = HearthUI.panel(HearthUI.INK, HearthUI.BRASS,
				7 if round_key else 3, 1)
		key.add_theme_stylebox_override(&"normal", cap)
		var colour: Color = pad_colour(binding) if round_key else HearthUI.IVORY
		key.add_theme_color_override(&"font_color", colour)
		var width: float = HearthUI.BODY.get_string_size(binding, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		key.size = Vector2(maxf(KEY_HEIGHT, ceilf(width) + (0 if round_key else 7)), KEY_HEIGHT)
		var column: float = 15.0 if _device == Device.PAD else 26.0
		inset = maxf(column, key.size.x) + KEY_GAP
		key.position.x = inset - KEY_GAP - key.size.x
	row.add_theme_stylebox_override(&"normal", HearthUI.backing(inset))
	var letters: float = HearthUI.BODY.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	row.custom_minimum_size = Vector2(inset + minf(MAX_WORDS_WIDTH, ceilf(letters) + 1), KEY_HEIGHT)
