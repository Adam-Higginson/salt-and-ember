class_name ActionPrompt
extends VBoxContainer
## The corner prompt saying what Interact and Use tool would do right now,
## with a separate keycap for each action. Each line
## hides when its button would do nothing.
##
## On keyboard and mouse it names the mouse buttons, as in Stardew Valley
## ("[RMB] Put down Tomato", "[LMB] Chop"); E and F still work. After a
## controller press it names that controller's buttons instead ([InputGlyphs]),
## until the keyboard or mouse is used again.
##
## Display only: the words come from the player's [InteractionDetector3D],
## which asks the focused prop, or with nothing in front, from their [Dodge]
## (locked on, Interact dodges). [Hud3D] hands it the player.

const MAX_WORDS_WIDTH: float = 136.0
const KEY_HEIGHT: float = 13.0
const KEY_GAP: float = 4.0
## The letter size at which a button's picture is as tall as a keycap.
const PICTURE_SIZE: int = 9

## What Interact does while there is no player to ask, as in a shot with the HUD
## away. Empty for nothing.
var says: String = "":
	set(value):
		says = value
		if is_node_ready():
			refresh()
var _detector: InteractionDetector3D = null
var _dodge: Dodge = null
var _player: Player3D = null


@onready var _interact_line: Label = $InteractLine
@onready var _tool_line: Label = $ToolLine
@onready var _journal_line: Label = Label.new()
@onready var _fill_bar: ProgressBar = ProgressBar.new()


func _ready() -> void:
	InputGlyphs.smooth(self)
	_journal_line.theme_type_variation = &"HudLabel"
	add_child(_journal_line)
	_journal_line.hide()
	add_to_group(&"hud_actions")
	add_to_group(&"interface_preferences")
	add_to_group(InputGlyphs.USERS)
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


func refresh_interface() -> void:
	for row: Label in [_interact_line, _tool_line, _journal_line]:
		var key: Label = row.get_node("Keycap") as Label
		if key.has_meta(&"drawn"):
			key.remove_meta(&"drawn")
	refresh()


func refresh_glyphs() -> void:
	if is_node_ready():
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
		if InputGlyphs.on_pad():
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
	var binding: String = InputGlyphs.name_of(action) if action != &"" else ""
	var drawn: String = "%d %d" % [InputGlyphs.device(), InputGlyphs.family()]
	if row.text == words and key.text == binding and key.has_meta(&"drawn") \
			and key.get_meta(&"drawn") == drawn:
		return
	key.set_meta(&"drawn", drawn)
	row.text = words
	key.text = binding
	key.visible = not binding.is_empty()
	var inset: float = 0.0
	if key.visible:
		# A picture is its own keycap; letters are given one.
		var drawn_cap: bool = InputGlyphs.has_picture(binding)
		var cap: StyleBox = StyleBoxEmpty.new() if drawn_cap \
				else HearthUI.panel(HearthUI.INK, HearthUI.BRASS, 3, 1)
		key.add_theme_stylebox_override(&"normal", cap)
		key.add_theme_color_override(&"font_color", Color.WHITE if drawn_cap else HearthUI.IVORY)
		var letters_size: int = PICTURE_SIZE if drawn_cap else 8
		key.add_theme_font_size_override(&"font_size", letters_size)
		var width: float = HearthUI.BODY.get_string_size(binding, HORIZONTAL_ALIGNMENT_LEFT, -1,
				letters_size).x
		key.size = Vector2(maxf(KEY_HEIGHT, ceilf(width) + (0 if drawn_cap else 7)), KEY_HEIGHT)
		var column: float = 15.0 if InputGlyphs.on_pad() else 26.0
		inset = maxf(column, key.size.x) + KEY_GAP
		key.position.x = inset - KEY_GAP - key.size.x
	row.add_theme_stylebox_override(&"normal", HearthUI.backing(inset))
	var letters: float = HearthUI.BODY.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	row.custom_minimum_size = Vector2(inset + minf(MAX_WORDS_WIDTH, ceilf(letters) + 1), KEY_HEIGHT)
