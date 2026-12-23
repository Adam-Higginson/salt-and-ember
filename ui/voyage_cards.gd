class_name VoyageCards
extends VBoxContainer
## The voyages kept on this computer, a card for each slot, on the title screen:
## to carry one on, begin in an empty one, delete one, or choose which to give
## up for a new voyage.
##
## Display only: it says what was picked, and [VoyageMenu] acts on it.

## Emitted when the player picks [param slot]'s card.
signal picked(slot: int)
## Emitted when the player asks to delete [param slot]'s voyage.
signal delete_asked(slot: int)
## Emitted when the player asks to see all of [param slot]'s saves.
signal saves_asked(slot: int)

const FONT: Font = preload("res://assets/fonts/title_font.tres")
const CARD_SIZE: Vector2 = Vector2(176, 33)

## Whether a card is being chosen to be replaced by a new voyage.
var replacing: bool = false


func _init() -> void:
	add_theme_constant_override(&"separation", 3)


## Shows what each slot holds now. With [param to_replace], every voyage can be
## picked, even one that can't be carried on, and none can be deleted.
func fill(to_replace: bool) -> void:
	replacing = to_replace
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	if replacing:
		var ask: Label = Label.new()
		HearthUI.caption(ask)
		ask.text = "All three are taken. Replace which?"
		ask.add_theme_font_size_override(&"font_size", 10)
		add_child(ask)
	for slot: int in range(1, VoyageSlots.COUNT + 1):
		_add_card(slot, VoyageSlots.summary(slot))


## Puts the cursor on [param slot]'s card, or on the first that can be picked.
## With none that can, it goes on the first that can be deleted.
func focus_card(slot: int = 1) -> void:
	var card: Button = _card(slot)
	for other: int in range(1, VoyageSlots.COUNT + 1):
		if not card.disabled:
			break
		card = _card(other)
	if card.disabled:
		card = _card(1).get_parent().get_node(^"Beside/Delete") as Button
	card.grab_focus()


func _card(slot: int) -> Button:
	return get_node_or_null("Slot%d/Card" % slot) as Button


func _add_card(slot: int, held: VoyageSummary) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Slot%d" % slot
	row.add_theme_constant_override(&"separation", 4)
	add_child(row)
	var card: Button = Button.new()
	card.name = "Card"
	card.custom_minimum_size = CARD_SIZE
	card.disabled = not (replacing or held.can_continue() or held.is_empty())
	card.focus_mode = FOCUS_NONE if card.disabled else FOCUS_ALL
	dress(card, HearthUI.SLATE)
	_focus_with_the_mouse(card)
	card.pressed.connect(picked.emit.bind(slot))
	row.add_child(card)
	var words: VBoxContainer = VBoxContainer.new()
	words.set_anchors_preset(PRESET_FULL_RECT)
	words.offset_left = 7
	words.offset_top = -2
	words.offset_bottom = -2
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", -4)
	words.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(words)
	var faint: bool = not (held.can_continue() or held.is_empty())
	_write(words, "Title", held.title(), 12, faint).add_theme_font_override(&"font", FONT)
	_write(words, "Detail", held.detail(), 9, faint)
	if replacing or held.is_empty():
		return
	var beside: VBoxContainer = VBoxContainer.new()
	beside.name = "Beside"
	beside.add_theme_constant_override(&"separation", 1)
	row.add_child(beside)
	if held.can_continue():
		var saves: Button = Button.new()
		saves.name = "Saves"
		saves.text = "Saves"
		saves.add_theme_font_size_override(&"font_size", 8)
		dress(saves, Color(HearthUI.SLATE, 0.6))
		_focus_with_the_mouse(saves)
		saves.pressed.connect(saves_asked.emit.bind(slot))
		beside.add_child(saves)
	var remove: Button = Button.new()
	remove.name = "Delete"
	remove.text = "Delete"
	remove.add_theme_font_size_override(&"font_size", 8)
	dress(remove, Color(HearthUI.SLATE, 0.6))
	_focus_with_the_mouse(remove)
	remove.pressed.connect(delete_asked.emit.bind(slot))
	beside.add_child(remove)


func _write(words: VBoxContainer, called: String, text: String, font_size: int,
		faint: bool) -> Label:
	var label: Label = Label.new()
	label.name = called
	HearthUI.caption(label)
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.modulate.a = 0.65 if faint else 1.0
	words.add_child(label)
	return label


## Dresses [param button] as a card: slate edged with brass, gold when it's lit.
static func dress(button: Button, fill_colour: Color) -> void:
	var plain: StyleBoxFlat = HearthUI.panel(fill_colour, Color(HearthUI.BRASS, 0.55), 4)
	var lit: StyleBoxFlat = HearthUI.panel(fill_colour, HearthUI.GOLD, 4)
	for style: StyleBoxFlat in [plain, lit]:
		style.content_margin_left = 6
		style.content_margin_right = 6
	for state: StringName in [&"normal", &"disabled", &"pressed"]:
		button.add_theme_stylebox_override(state, plain)
	for state: StringName in [&"focus", &"hover"]:
		button.add_theme_stylebox_override(state, lit)
	button.add_theme_font_override(&"font", HearthUI.BODY)
	button.add_theme_color_override(&"font_color", HearthUI.IVORY)
	button.add_theme_color_override(&"font_focus_color", HearthUI.GOLD)
	button.add_theme_color_override(&"font_hover_color", HearthUI.GOLD)


func _focus_with_the_mouse(button: Button) -> void:
	button.mouse_entered.connect(func() -> void:
		# Not from behind a question, which pauses the game.
		if not button.disabled and not get_tree().paused:
			button.grab_focus())
