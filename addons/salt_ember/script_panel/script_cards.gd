@tool
class_name SeScriptCards
extends VBoxContainer
## The cards of one section, drawn from [ScriptView]. It only shows them and says
## what was clicked: the [SeScriptPanel] decides what that does. Ids are
## [member DlgLine.id]s; a card is known by its own statement's.

signal card_chosen(card_id: int)
signal words_committed(line_id: int, words: String)
signal typed
## A words box closed, whether or not it changed anything.
signal typing_closed
signal history_asked(redo: bool)
signal speaker_pressed(line_id: int, anchor: Control)
signal chip_pressed(card_id: int, line_id: int, anchor: Control)
signal performance_asked(card_id: int, anchor: Control)
signal target_pressed(line_id: int, anchor: Control)
signal reply_asked(card_id: int)
signal reply_menu_asked(card_id: int, line_id: int, at: Vector2)
signal menu_asked(card_id: int, at: Vector2)

## A chip says no more than this many letters: a longer one would push the
## panel past half a screen. All of it is in the hint.
const CHIP_LETTERS: int = 32
## Speaker colours that read well on the dark editor; others come from
## data/people, brightened.
const SPEAKER_COLORS: Dictionary[StringName, Color] = {
	&"twin": Color("4fb0a6"), &"lantern": Color("f0c86a"), &"player": Color("8fc7f0"),
	&"narrator": Color("9aa3b0"),
}

var _editor: SeEditor
var _names: SeScriptNames
var _catalog: SeCatalog
var _document: DlgDocument
var _cards: Dictionary[int, SeEntryCard] = {}
var _fields: Dictionary[int, SeWordsField] = {}
var _ghosts: Dictionary[int, Control] = {}
var _selected: int = 0


func _init(editor: SeEditor = null) -> void:
	_editor = editor
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS + 2))


## Draws the cards of [param section].
func show_cards(document: DlgDocument, section: StringName, catalog: SeCatalog,
		names: SeScriptNames) -> void:
	_document = document
	_catalog = catalog
	_names = names
	_cards.clear()
	_fields.clear()
	_ghosts.clear()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for card: ScriptView.Card in ScriptView.cards(document, section):
		_add_card(card)
	_apply_selection()


## Shows the card [param card_id] as the selected one (0 for none).
func select(card_id: int) -> void:
	_selected = card_id
	_apply_selection()


## Fills the card holding [param line_id] as the one playing now (0 for none).
func mark_now(card_id: int) -> void:
	for id: int in _cards:
		_cards[id].now = id == card_id


func card_node(card_id: int) -> SeEntryCard:
	return _cards.get(card_id)


## The words of the line or reply [param line_id], or null.
func field_for(line_id: int) -> SeWordsField:
	return _fields.get(line_id)


## Starts typing the words of [param line_id].
func edit(line_id: int) -> void:
	var field: SeWordsField = field_for(line_id)
	if field != null:
		field.begin_edit()


## Whether something typed hasn't been put in the conversation.
func pending() -> bool:
	for field: SeWordsField in _fields.values():
		if field.pending():
			return true
	return false


## Puts everything being typed into the conversation. False if something can't be
## written: it stays in its box.
func commit_all() -> bool:
	var all_taken: bool = true
	for field: SeWordsField in _fields.values():
		if not field.commit():
			all_taken = false
	return all_taken


## The colour for the speaker [param who].
func speaker_color(who: StringName) -> Color:
	if SPEAKER_COLORS.has(who):
		return SPEAKER_COLORS[who]
	var color: Color = SeCatalogScript.of(_catalog).person_color(who)
	color.v = maxf(color.v, 0.8)
	return color


func _add_card(card: ScriptView.Card) -> void:
	var line: DlgLine = _document.line_by_id(card.id)
	var shown: SeEntryCard
	match card.kind:
		ScriptView.Kind.LINE:
			var who: StringName = line.speaker if line.speaker != &"" else &"narrator"
			shown = SeEntryCard.new(_names.name_of(ScriptCue.PERSON, who),
					speaker_color(who), "Change who says it", true)
			shown.who_pressed.connect(func() -> void:
					speaker_pressed.emit(card.id, shown))
		ScriptView.Kind.CHOICE:
			shown = SeEntryCard.new("You choose", SeStyle.EMBER_TEXT)
		ScriptView.Kind.OTHER:
			shown = SeEntryCard.new("As written", speaker_color(&"narrator"),
					"The workspace doesn't change this: it stays as it is.")
		_:
			shown = SeEntryCard.new("Then", speaker_color(&"narrator"))
	for comment: String in card.comments:
		shown.body.add_child(_note(comment))
	if card.kind != ScriptView.Kind.CHOICE:
		_add_condition(shown, line)
	match card.kind:
		ScriptView.Kind.LINE:
			shown.body.add_child(_words(line.id, line.text, "Click to change the words"))
		ScriptView.Kind.CHOICE:
			_add_replies(shown, card)
		ScriptView.Kind.JUMP:
			var row: HFlowContainer = shown.add_chips()
			row.add_child(_target(line))
		ScriptView.Kind.OTHER:
			var raw: Label = Label.new()
			raw.text = line.raw.strip_edges()
			raw.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			shown.body.add_child(raw)
	_add_cues(shown, card, line)
	shown.chosen.connect(func() -> void: card_chosen.emit(card.id))
	shown.menu_pressed.connect(func(at: Vector2) -> void: menu_asked.emit(card.id, at))
	shown.focus_entered.connect(func() -> void: card_chosen.emit(card.id))
	shown.set_meta(&"card_id", card.id)
	_cards[card.id] = shown
	add_child(shown)


func _add_cues(shown: SeEntryCard, card: ScriptView.Card, line: DlgLine) -> void:
	var with_ghost: bool = card.kind == ScriptView.Kind.LINE
	if card.cue_ids.is_empty() and not with_ghost:
		return
	var row: HFlowContainer = shown.add_chips()
	var speaker: StringName = line.speaker if card.kind == ScriptView.Kind.LINE else &""
	for cue_id: int in card.cue_ids:
		var cue: DlgLine = _document.line_by_id(cue_id)
		var problem: String = _names.problem_with(cue)
		var label: String = ScriptCue.label(cue, _names.name_of, speaker)
		if not cue.guard.is_empty() or cue.is_else:
			label = "%s (%s)" % [label, _condition_words(cue).to_lower()]
		var hint: String = ScriptCue.written(cue)
		if not problem.is_empty():
			label = "⚠ " + label
			hint = "%s\n%s" % [problem, hint]
		if label.length() > CHIP_LETTERS:
			hint = "%s\n%s" % [label, hint]
			label = label.left(CHIP_LETTERS - 1).strip_edges() + "…"
		var chip: SeChip = SeChip.new(label, _tone(cue),
				_editor.icon(ScriptCue.icon_of(cue)) if _editor != null else null, hint)
		chip.pressed.connect(func() -> void:
				chip_pressed.emit(card.id, cue_id, chip))
		row.add_child(chip)
	if with_ghost:
		var ghost: SeChip = SeChip.new("+ performance", &"SeChipGhost", null,
				"What someone does as this line comes up")
		ghost.pressed.connect(func() -> void: performance_asked.emit(card.id, ghost))
		row.add_child(ghost)
		_ghosts[card.id] = ghost


func _add_replies(shown: SeEntryCard, card: ScriptView.Card) -> void:
	for reply_id: int in card.reply_ids:
		var reply: DlgLine = _document.line_by_id(reply_id)
		_add_condition(shown, reply)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		var field: SeWordsField = _words(reply_id, reply.text,
				"Click to change what you can say")
		row.add_child(field)
		var target: SeChip = _target(reply)
		row.add_child(target)
		row.gui_input.connect(func(event: InputEvent) -> void:
				var click: InputEventMouseButton = event as InputEventMouseButton
				if click != null and click.pressed \
						and click.button_index == MOUSE_BUTTON_RIGHT:
					row.accept_event()
					reply_menu_asked.emit(card.id, reply_id,
							click.global_position + Vector2(get_window().position)))
		shown.body.add_child(row)
	var add: SeChip = SeChip.new("+ reply", &"SeChipGhost", null, "Another thing you can say")
	add.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add.pressed.connect(func() -> void: reply_asked.emit(card.id))
	shown.body.add_child(add)


func _words(line_id: int, text: String, hint: String) -> SeWordsField:
	var field: SeWordsField = SeWordsField.new(text, hint)
	field.editable = _document.read_only_reason.is_empty()
	field.committed.connect(func(words: String) -> void:
			words_committed.emit(line_id, words))
	field.typed.connect(typed.emit)
	field.closed.connect(typing_closed.emit)
	field.history_asked.connect(history_asked.emit)
	_fields[line_id] = field
	return field


func _target(line: DlgLine) -> SeChip:
	var chip: SeChip = SeChip.new("→ " + target_words(line.target), &"SeChipPlain", null,
			"Where the conversation goes")
	chip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var id: int = line.id
	chip.pressed.connect(func() -> void: target_pressed.emit(id, chip))
	return chip


## Where a reply or jump goes, in words.
static func target_words(target: StringName) -> String:
	return "The end" if target == &"END" else WorkspaceNames.words(String(target))


func _add_condition(shown: SeEntryCard, line: DlgLine) -> void:
	if line != null and (not line.guard.is_empty() or line.is_else):
		shown.body.add_child(_note(_condition_words(line)))


# "? home_fish" as "Only if home fish".
func _condition_words(line: DlgLine) -> String:
	if line.is_else:
		return "Otherwise"
	var words: String = line.guard.strip_edges().trim_prefix("?").strip_edges()
	return "Only if %s" % words.replace("_", " ").replace("!", "not ")


func _note(text: String) -> Label:
	var note: Label = Label.new()
	note.theme_type_variation = &"SeComment"
	note.text = text
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return note


func _tone(line: DlgLine) -> StringName:
	match ScriptCue.family(line):
		ScriptCue.CAMERA, ScriptCue.FADE:
			return &"SeChipCamera"
		ScriptCue.PERFORMANCE:
			return &"SeChipPerformance"
		ScriptCue.MOVE, ScriptCue.PLACE:
			return &"SeChipMove"
		ScriptCue.SOUND, ScriptCue.MUSIC:
			return &"SeChipSound"
	return &"SeChipPlain"


func _apply_selection() -> void:
	for id: int in _cards:
		_cards[id].selected = id == _selected
	for id: int in _ghosts:
		_ghosts[id].visible = id == _selected
