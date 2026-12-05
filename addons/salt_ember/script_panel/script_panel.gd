@tool
class_name SeScriptPanel
extends VBoxContainer
## The Script panel (#352): one section of a conversation as cards, in Godot's
## bottom panel. The [code].dlg[/code] file is the only truth; the panel changes
## it through [ScriptEdits] on an [SeDlgDocument], which makes unsaved work,
## saving, undo and outside changes behave like a scene's.
##
## It builds itself the first time it's shown, redraws when something changed
## (never every frame), and every action is a command with a button.

## A command asked for the panel to be on screen.
signal show_requested

const COMMAND_SHOW: StringName = &"script.show"
const COMMAND_OPEN: StringName = &"script.open"
const COMMAND_CHOOSE: StringName = &"script.choose"
const COMMAND_SAVE: StringName = &"script.save"
const COMMAND_UNDO: StringName = &"script.undo"
const COMMAND_REDO: StringName = &"script.redo"
const COMMAND_REDO_TOO: StringName = &"script.redo_too"
const COMMAND_PLAY: StringName = &"script.play"
const COMMAND_REPLAY: StringName = &"script.replay"
const COMMAND_LINE: StringName = &"script.add_line"
const COMMAND_CHOICE: StringName = &"script.add_choice"
const COMMAND_PAUSE: StringName = &"script.add_pause"
const COMMAND_CAMERA: StringName = &"script.add_camera"
const COMMAND_MOVE: StringName = &"script.add_move"
const COMMAND_SOUND: StringName = &"script.add_sound"
const COMMAND_MORE: StringName = &"script.more"

## The add row: command, its short label.
const ADD_ROW: Array[Array] = [
	[COMMAND_LINE, "+ Line"], [COMMAND_CHOICE, "+ Choice"], [COMMAND_PAUSE, "+ Pause"],
	[COMMAND_CAMERA, "+ Camera"], [COMMAND_MOVE, "+ Move"], [COMMAND_SOUND, "+ Sound"],
	[COMMAND_MORE, "More…"],
]

## Another area asks for a conversation and a line of its file, if it can.
const WANTED_SIGNAL: StringName = &"conversation_wanted"

## How long after a change, in seconds, the cards have their places to scroll to:
## a few frames, even at an unfocused editor's pace.
const REVEAL_AFTER: float = 0.2
## The panel's least height, in design pixels.
const MIN_HEIGHT: int = 260
## The monitor takes this much of the panel's width, within these (design
## pixels): readable at half screen, and no wider than the mockup's at full.
const MONITOR_SHARE: float = 0.3
const MONITOR_NARROWEST: int = 190
const MONITOR_WIDEST: int = 330

var services: SeServices
var popups: SeScriptPopups

var _flows: SeScriptFlows
var _document: SeDlgDocument = null
var _conversation: StringName = &""
var _section: StringName = &""
var _selected: int = 0
var _selected_at: int = -1
# The card filled as playing in the running game.
var _playing: int = 0
var _location: String = ""
var _built: bool = false
var _queued: bool = false
var _comparing: bool = false
var _shown_key: String = ""
var _edit_next: int = 0
var _reveal_next: int = 0

var _title: Button
var _file: Label
var _save: SeCommandButton
var _banner: SeBanner
var _notice: SeNotice
var _monitor: SeMonitor
# Holds the monitor and, beside it, the cards.
var _middle: SeSidePane
var _pills: SePillRow
var _scroll: ScrollContainer
var _cards: SeScriptCards
var _compare: RichTextLabel
var _add_row: HFlowContainer
var _add_buttons: Dictionary[StringName, Button] = {}


func _init(shared: SeServices = null) -> void:
	services = shared
	name = "ScriptPanel"
	focus_mode = Control.FOCUS_CLICK
	if services == null:
		return
	custom_minimum_size.y = SeStyle.px(MIN_HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS + 2))
	popups = SeScriptPopups.new()
	add_child(popups)
	_flows = SeScriptFlows.new(self)
	_add_commands()
	services.workspace.conversation_changed.connect(_on_conversation_changed)
	services.workspace.location_changed.connect(_on_location_changed)
	services.documents.changed.connect(_queue_refresh)
	services.documents.reloaded.connect(_on_reloaded)
	services.documents.conflicted.connect(_on_conflicted)
	services.catalog.cleared.connect(_on_catalog_cleared)
	services.link.now_changed.connect(_mark_playing)
	services.link.broken_changed.connect(services.commands.refresh.unbind(1))
	# Story's, and not there in every version of the workspace.
	if services.has_signal(WANTED_SIGNAL):
		services.connect(WANTED_SIGNAL, open_at)
	visibility_changed.connect(_on_visibility_changed)


func _ready() -> void:
	_on_visibility_changed()


func _shortcut_input(event: InputEvent) -> void:
	if services != null and has_focus_inside() and services.commands.handle_key(event):
		get_viewport().set_input_as_handled()


## Takes the editor's look. Called at the start and when the theme changes.
func apply_theme() -> void:
	var editor_theme: Theme = services.editor.theme()
	var built: Theme = SeStyle.build_theme(editor_theme)
	SeEntryStyle.add_to(built, editor_theme)
	theme = built
	popups.set_theme(built)
	_shown_key = ""
	_queue_refresh()


## Builds the controls if they aren't yet.
func build() -> void:
	if _built or services == null:
		return
	_built = true
	apply_theme()
	_build_toolbar()
	_banner = SeBanner.new()
	_banner.visible = false
	add_child(_banner)
	_notice = SeNotice.new()
	_notice.visible = false
	add_child(_notice)
	_pills = SePillRow.new()
	_pills.picked.connect(func(id: String) -> void: show_section(StringName(id)))
	_pills.menu_asked.connect(func(id: String, at: Vector2) -> void:
			if _commit_typing():
				show_section(StringName(id))
				_flows.section_menu(StringName(id), at))
	_pills.add_pressed.connect(func() -> void:
			if _commit_typing():
				_flows.new_section(_pills.get_screen_position()))
	add_child(_pills)
	_middle = SeSidePane.new()
	_middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_middle.share = MONITOR_SHARE
	_middle.narrowest = SeStyle.px(MONITOR_NARROWEST)
	_middle.widest = SeStyle.px(MONITOR_WIDEST)
	_middle.gap = SeStyle.px(SeStyle.SPACE_S)
	add_child(_middle)
	_build_monitor()
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_middle.add_child(_scroll)
	var inside: VBoxContainer = VBoxContainer.new()
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(inside)
	_cards = SeScriptCards.new(services.editor)
	_connect_cards()
	inside.add_child(_cards)
	_compare = RichTextLabel.new()
	_compare.bbcode_enabled = true
	_compare.fit_content = true
	_compare.selection_enabled = true
	_compare.visible = false
	inside.add_child(_compare)
	_add_row = HFlowContainer.new()
	_add_row.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	for entry: Array in ADD_ROW:
		var id: StringName = entry[0]
		var label: String = entry[1]
		var button: SeCommandButton = SeCommandButton.new(services.commands, id,
				services.editor, false, label)
		button.icon = null
		_add_buttons[id] = button
		_add_row.add_child(button)
	add_child(_add_row)
	_open_first()
	_queue_refresh()


## Whether the keyboard is in the panel.
func has_focus_inside() -> bool:
	if not is_inside_tree() or not is_visible_in_tree():
		return false
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	return owner_now != null and (owner_now == self or is_ancestor_of(owner_now))


## The open conversation's document, or null.
func document() -> SeDlgDocument:
	return _document


## The open conversation. Only while there is a [method document].
func model() -> DlgDocument:
	return _document.model


func section() -> StringName:
	return _section


## The location pickers list shots, marks and sounds from, or "".
func location() -> String:
	return _location


## The section's cards as they are now.
func cards_now() -> Array[ScriptView.Card]:
	if _document == null:
		return [] as Array[ScriptView.Card]
	return ScriptView.cards(_document.model, _section)


func card_by_id(card_id: int) -> ScriptView.Card:
	return ScriptView.card_with(cards_now(), card_id)


## The selected card, or null.
func selected_card() -> ScriptView.Card:
	return card_by_id(_selected) if _selected != 0 else null


## The controls the cards are drawn with.
func card_view() -> SeScriptCards:
	return _cards


func flows() -> SeScriptFlows:
	return _flows


## Opens the conversation [param id] at [param at_section]. Returns whether
## there is one.
func open_conversation(id: StringName, at_section: StringName = &"") -> bool:
	build()
	if _document != null and id == _conversation:
		show_section(at_section if not at_section.is_empty() else _section)
		return true
	return _open(id, _path_of(id), at_section)


## Opens the [code].dlg[/code] file at [param path], wherever it is.
func open_file(path: String, at_section: StringName = &"") -> bool:
	build()
	return _open(StringName(path.get_file().get_basename()), path, at_section)


# [param path] is "" for a conversation that isn't there.
func _open(id: StringName, path: String, at_section: StringName) -> bool:
	if not _commit_typing():
		return false
	var next: SeDlgDocument = services.documents.find(path) as SeDlgDocument
	if next == null and not path.is_empty():
		next = SeDlgDocument.open(path)
	_leave_document()
	_conversation = id
	_document = next
	_section = &""
	_selected = 0
	_playing = 0
	_comparing = false
	_shown_key = ""
	_publish_line()
	if next != null:
		services.documents.add(next)
		next.typing = _cards.pending
		next.commit_typing = _cards.commit_all
		_section = _existing_section(at_section)
		services.workspace.set_conversation(id, _section)
	_queue_refresh()
	return next != null


## Shows the section [param name] of the open conversation.
func show_section(name: StringName) -> void:
	if _document == null:
		return
	var found: StringName = _existing_section(name)
	if found != _section:
		if not _commit_typing():
			return
		_section = found
		_selected = 0
		_comparing = false
	services.workspace.set_conversation(_conversation, _section)
	_queue_refresh()


## Opens [param id] at [param at_section], and at the line [param file_line] of its
## file unless that is 0. Returns whether there is such a conversation.
func open_at(id: StringName, at_section: StringName = &"", file_line: int = 0) -> bool:
	if not open_conversation(id, at_section):
		return false
	show_file_line(file_line)
	return true


## Selects the card holding line [param number] of the file, counted from 1 as in
## the checker's problems. A number the file hasn't got does nothing.
func show_file_line(number: int) -> void:
	if _document == null:
		return
	var line: DlgLine = _document.model.line_at(number)
	if line != null:
		show_line(line.id)


## Selects the card holding the line [param line_id], showing its section.
## [param edit] starts typing its words.
func show_line(line_id: int, edit: bool = false) -> void:
	if _document == null:
		return
	var line: DlgLine = _document.model.line_by_id(line_id)
	if line == null:
		_queue_refresh()
		return
	if line.section != _section and not line.section.is_empty():
		show_section(line.section)
	var card: ScriptView.Card = card_by_id(line_id)
	if card != null:
		select_card(card.id)
		_reveal_next = card.id
	if edit:
		_edit_next = line_id
	_queue_refresh()


func select_card(card_id: int) -> void:
	_selected = card_id
	_publish_line()
	_selected_at = ScriptView.index_of(cards_now(), card_id)
	if _cards != null:
		_cards.select(card_id)
	_show_monitor()
	services.commands.refresh()


## Makes a change from [ScriptEdits]. Returns whether it was made; if not, the
## status line says why. [param edit] starts typing the new words.
func apply(step: ScriptStep, edit: bool = false) -> bool:
	if _document == null:
		return false
	if not _document.take(step):
		services.say(step.error, true)
		_shown_key = ""
		_queue_refresh()
		return false
	if not step.is_empty() and step.focus_id != 0:
		show_line(step.focus_id, edit)
	_keep_to_a_section()
	_keep_keyboard()
	_queue_refresh()
	return true


func can_save() -> bool:
	return _document != null and (_document.is_dirty() or _document.changed_on_disk())


func save() -> void:
	if _document == null:
		return
	_commit_typing()
	match _document.save():
		OK:
			services.say("Saved %s." % _document.title)
		ERR_FILE_ALREADY_IN_USE:
			services.say("%s changed on disk: choose what to keep first." % _document.title,
					true)
		ERR_INVALID_DATA:
			services.say("What you're typing can't be written: %s" % _document.last_error, true)
		var failed:
			services.say("Couldn't save %s: %s." % [_document.title,
					error_string(failed)], true)
	_queue_refresh()


func undo() -> void:
	_step_through(true)


func redo() -> void:
	_step_through(false)


## Plays the open section, in the moment that runs this conversation (or any
## moment where it plays). [SePlayer] starts it, so anything not saved, this
## conversation too, is asked about first.
func play() -> void:
	if _document == null or not _commit_typing():
		return
	var moment: SeCatalogStory.Moment = _moment_to_play()
	if moment == null:
		services.say("No moment plays %s yet, so there's nowhere to play it."
				% _document.title, true)
		return
	if services.player.play(moment.id, "%s.%s" % [_conversation, _section]):
		_stay_in_view()


## Has the running game play its last cutscene or conversation again. It reads
## the file, so with words not saved yet this says so rather than replay the old.
func replay() -> void:
	if not _commit_typing():
		return
	if _document != null and _document.is_dirty():
		services.say("Not replayed: press Ctrl+S first, as Replay reads what's saved.", true)
		return
	services.player.replay()


## "Compare": the unsaved conversation against what's on disk.
func toggle_compare() -> void:
	if not _commit_typing():
		return
	_comparing = not _comparing
	_shown_key = ""
	_queue_refresh()


func keep_mine() -> void:
	if _document == null or not _commit_typing():
		return
	_document.keep_mine()
	_keep_keyboard()
	_comparing = false
	services.say("Keeping yours. Save to write it over what's on disk.")
	_queue_refresh()


func take_theirs() -> void:
	if _document == null or not _commit_typing():
		return
	if _document.take_theirs() != OK:
		services.say("Couldn't read %s." % _document.title, true)
		return
	_comparing = false
	_selected = 0
	_shown_key = ""
	_keep_to_a_section()
	_keep_keyboard()
	services.say("Took what's on disk. Undo brings yours back.")
	_queue_refresh()


## Draws now what would be drawn at the end of the frame.
func refresh_now() -> void:
	_refresh()


func se_report() -> Dictionary:
	var report: Dictionary = {
		"built": _built,
		"conversation": String(_conversation),
		"section": String(_section),
		"location": _location,
		"selected": _selected,
		"focused": has_focus_inside(),
		"popups": popups.se_report() if popups != null else {},
	}
	if not _built:
		return report
	report["title"] = _title.text
	report["save"] = {"text": _save.text, "disabled": _save.disabled}
	report["dirty"] = _document != null and _document.is_dirty()
	report["can_undo"] = _document != null and _document.can_undo()
	report["can_redo"] = _document != null and _document.can_redo()
	if _banner.visible:
		report["banner"] = _banner.se_report()
	if _notice.visible:
		report["notice"] = _notice.se_report()
	if _pills.visible:
		report["pills"] = _pills.se_report()
	if _middle.visible:
		report["monitor"] = _monitor.se_report()
	if _scroll.visible and _cards.visible:
		var cards: Array[Dictionary] = []
		for child: Node in _cards.get_children():
			cards.append((child as SeEntryCard).se_report())
		report["cards"] = cards
	if _compare.visible:
		report["compare"] = _compare.get_parsed_text()
	return report


# ---- being driven (see SeDriver) ---------------------------------------------

## The popup that's open, or null.
func se_popup() -> Window:
	for window: Window in [popups.picker, popups.menu, popups.prompt]:
		if window.visible:
			return window
	return null


## Does a driver request on the real controls. Returns what went wrong, or "".
func se_drive(request: Dictionary) -> String:
	var act: String = str(request.get("act", ""))
	match act:
		"click":
			return await _drive_click(str(request.get("label", "")),
					int(str(request.get("nth", 0))))
		"words":
			return await _drive_words(int(str(request.get("card", 0))),
					int(str(request.get("nth", 0))))
		"type":
			SeDriver.type_text(get_window(), str(request.get("text", "")))
		"pick":
			return _drive_pick(str(request.get("label", "")))
		"search":
			popups.picker.search(str(request.get("text", "")))
		"menu":
			if not popups.choose_menu(str(request.get("label", ""))):
				return "The menu hasn't that."
		"name":
			if not popups.prompt.visible:
				return "Nothing is asking for a name."
			popups.prompt.answer(str(request.get("text", "")))
		_:
			return "Unknown act: %s." % act
	return ""


func _drive_click(label: String, nth: int) -> String:
	var seen: int = 0
	for node: Node in find_children("*", "Button", true, false):
		var button: Button = node as Button
		if not button.is_visible_in_tree() \
				or (button.text != label and button.tooltip_text != label):
			continue
		if seen < nth:
			seen += 1
			continue
		if button.disabled:
			return "%s is greyed out." % label
		await _bring_into_view(button)
		button.grab_focus()
		button.pressed.emit()
		return ""
	return "No button %s on screen." % label


func _drive_words(card: int, nth: int) -> String:
	if _cards == null or card >= _cards.get_child_count():
		return "There's no card %d." % card
	var fields: Array[Node] = _cards.get_child(card).find_children("*", "", true, false) \
			.filter(func(node: Node) -> bool: return node is SeWordsField)
	if nth >= fields.size():
		return "Card %d has no words %d." % [card, nth]
	var field: SeWordsField = fields[nth] as SeWordsField
	await _bring_into_view(field)
	# As a click on the words does: the card is chosen and the box opens.
	var card_id: int = _cards.get_child(card).get_meta(&"card_id")
	select_card(card_id)
	field.begin_edit()
	return ""


func _drive_pick(label: String) -> String:
	if not popups.picker.visible:
		return "No picker is open."
	var report: Dictionary = popups.picker.se_report()
	var items: Array = report["items"]
	for item: Dictionary in items:
		if item["label"] == label or item["id"] == label:
			popups.picker.choose(str(item["id"]))
			return ""
	return "The picker isn't showing %s." % label


func _bring_into_view(control: Control) -> void:
	if _scroll != null and _scroll.is_ancestor_of(control):
		_scroll.ensure_control_visible(control)
		await get_tree().process_frame
		await get_tree().process_frame


# ---- building ----------------------------------------------------------------

func _add_commands() -> void:
	var commands: SeCommands = services.commands
	commands.add(SeCommand.new(COMMAND_SHOW, "Show the Script panel", _show_self))
	commands.add(SeCommand.new(COMMAND_OPEN, "Open this conversation in the Script panel",
			_open_current))
	commands.add(SeCommand.new(COMMAND_CHOOSE, "Choose a conversation", _choose)
			.with_icon(&"Load"))
	commands.add(SeCommand.new(COMMAND_SAVE, "Save the conversation", save)
			.with_keys(KEY_MASK_CTRL | KEY_S)
			.with_tooltip("write this conversation to its file")
			.keys_only_when(has_focus_inside)
			.when(can_save))
	commands.add(SeCommand.new(COMMAND_UNDO, "Undo in the conversation", undo)
			.with_keys(KEY_MASK_CTRL | KEY_Z)
			.keys_only_when(has_focus_inside)
			.when(func() -> bool: return _document != null and _document.can_undo()))
	commands.add(SeCommand.new(COMMAND_REDO, "Redo in the conversation", redo)
			.with_keys(KEY_MASK_CTRL | KEY_Y)
			.keys_only_when(has_focus_inside)
			.when(func() -> bool: return _document != null and _document.can_redo()))
	commands.add(SeCommand.new(COMMAND_REDO_TOO, "Redo in the conversation", redo)
			.with_keys(KEY_MASK_CTRL | KEY_MASK_SHIFT | KEY_Z)
			.keys_only_when(has_focus_inside)
			.when(func() -> bool: return _document != null and _document.can_redo()))
	commands.add(SeCommand.new(COMMAND_PLAY, "Play this section", play)
			.with_icon(&"Play")
			.with_tooltip("start the game at this section; asks before saving")
			.when(_writable))
	commands.add(SeCommand.new(COMMAND_REPLAY, "Replay", replay)
			.with_icon(&"Reload")
			.with_tooltip("in the running game, play the last conversation again")
			.when(_is_game_listening))
	var adds: Array[Array] = [
		[COMMAND_LINE, "Add a line", _flows.add_line],
		[COMMAND_CHOICE, "Add a choice", _flows.add_choice],
		[COMMAND_PAUSE, "Add a pause", _flows.add_pause],
		[COMMAND_CAMERA, "Add a camera cut", _with_button.bind(_flows.add_camera,
				COMMAND_CAMERA)],
		[COMMAND_MOVE, "Add a move", _with_button.bind(_flows.add_move, COMMAND_MOVE)],
		[COMMAND_SOUND, "Add a sound", _with_button.bind(_flows.add_sound, COMMAND_SOUND)],
		[COMMAND_MORE, "More things to add", _with_button.bind(_flows.more_menu, COMMAND_MORE)],
	]
	for entry: Array in adds:
		var id: StringName = entry[0]
		var label: String = entry[1]
		var action: Callable = entry[2]
		var enabled: Callable = _writable
		# A remarks file is a list of things said in passing: only lines go in it.
		if id != COMMAND_LINE:
			enabled = func() -> bool: return _writable() and not _document.model.is_remarks
		commands.add(SeCommand.new(id, label, func() -> void:
				if _commit_typing():
					action.call()).when(enabled))


func _build_toolbar() -> void:
	var bar: HFlowContainer = HFlowContainer.new()
	bar.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	add_child(bar)
	_title = Button.new()
	_title.theme_type_variation = &"SeButton"
	_title.tooltip_text = "Choose another conversation"
	_title.pressed.connect(func() -> void: services.commands.run(COMMAND_CHOOSE))
	bar.add_child(_title)
	_file = Label.new()
	_file.theme_type_variation = &"SeSmall"
	_file.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# It takes what room is left, never a second row of the toolbar.
	_file.clip_text = true
	_file.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_file.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.add_child(_file)
	bar.add_child(SeCommandButton.new(services.commands, COMMAND_UNDO, services.editor, false,
			"↶ Undo"))
	bar.add_child(SeCommandButton.new(services.commands, COMMAND_REDO, services.editor, false,
			"↷ Redo"))
	_save = SeCommandButton.new(services.commands, COMMAND_SAVE, services.editor)
	bar.add_child(_save)
	bar.add_child(SeCommandButton.new(services.commands, COMMAND_PLAY, services.editor, true))
	bar.add_child(SeCommandButton.new(services.commands, COMMAND_REPLAY, services.editor))


func _connect_cards() -> void:
	_cards.card_chosen.connect(select_card)
	_cards.typed.connect(_refresh_toolbar_and_commands)
	_cards.words_committed.connect(_on_words_committed)
	_cards.typing_closed.connect(_queue_refresh)
	_cards.typed.connect(_note_typing)
	_cards.typing_closed.connect(_note_typing)
	_cards.speaker_pressed.connect(func(line_id: int, anchor: Control) -> void:
			if _commit_typing():
				_flows.change_speaker(line_id, anchor))
	_cards.chip_pressed.connect(func(card_id: int, line_id: int, anchor: Control) -> void:
			if _commit_typing():
				select_card(card_id)
				_flows.change_cue(card_id, line_id, anchor))
	_cards.performance_asked.connect(func(card_id: int, anchor: Control) -> void:
			if _commit_typing():
				_flows.add_performance(card_id, anchor))
	_cards.target_pressed.connect(func(line_id: int, anchor: Control) -> void:
			if _commit_typing():
				_flows.change_target(line_id, anchor))
	_cards.reply_asked.connect(func(card_id: int) -> void:
			if _commit_typing():
				_flows.add_reply(card_id))
	_cards.reply_menu_asked.connect(func(card_id: int, line_id: int, at: Vector2) -> void:
			if _commit_typing():
				_flows.reply_menu(card_id, line_id, at))
	_cards.menu_asked.connect(func(card_id: int, at: Vector2) -> void:
			if _commit_typing():
				_flows.card_menu(card_id, at))
	_cards.history_asked.connect(func(again: bool) -> void:
			if again:
				redo()
			else:
				undo())


# Told by a words box before it closes: what can't be written stays in it.
func _on_words_committed(line_id: int, words: String) -> void:
	if _document == null:
		return
	var step: ScriptStep = ScriptEdits.words(_document.model, line_id, words)
	if _document.take(step):
		_queue_refresh()
		return
	services.say("%s Esc drops what you typed." % step.error, true)
	# A line that has gone has nowhere to keep them.
	if _document.model.line_by_id(line_id) != null:
		_cards.field_for(line_id).refuse()


func _note_typing() -> void:
	if _document != null:
		_document.note_typing()


# ---- redrawing ---------------------------------------------------------------

func _queue_refresh() -> void:
	if _queued or not _built:
		return
	_queued = true
	_refresh.call_deferred()


func _refresh() -> void:
	_queued = false
	if not _built:
		return
	# Redrawing replaces what was clicked (a pill, a chip), and the keyboard goes
	# with it. It must stay in the panel, or the next Ctrl+Z would undo something
	# in the scene.
	var had_keyboard: bool = has_focus_inside()
	_redraw()
	if had_keyboard:
		_keep_keyboard()


func _redraw() -> void:
	_location = SeCatalogScript.of(services.catalog).location_for(_conversation,
			services.workspace.location) if not _conversation.is_empty() else ""
	_refresh_toolbar_and_commands()
	_refresh_banner()
	var showing: bool = _refresh_notice()
	_middle.visible = showing
	_pills.visible = showing
	_scroll.visible = showing
	_add_row.visible = showing and not _comparing
	if not showing:
		return
	_refresh_pills()
	_cards.visible = not _comparing
	_compare.visible = _comparing
	if _comparing:
		_draw_compare()
		return
	_draw_cards()


# The cards are only rebuilt when what they show changed, and never under
# words being typed unless the conversation itself did.
func _draw_cards() -> void:
	if _cards_key() != _shown_key:
		var at: int = _scroll.scroll_vertical
		# Words still being typed go in before their field goes. If they can't be
		# written, the cards stay as drawn until they're fixed or dropped.
		if not _commit_typing():
			return
		_shown_key = _cards_key()
		_cards.show_cards(_document.model, _section, services.catalog,
				SeScriptNames.new(services, _location))
		_scroll.set_deferred(&"scroll_vertical", at)
	if _selected != 0 and card_by_id(_selected) == null:
		_selected = 0
	_publish_line()
	_cards.select(_selected)
	_show_monitor()
	_mark_playing()
	if _edit_next != 0:
		_cards.edit(_edit_next)
		_edit_next = 0
	if _reveal_next != 0:
		_reveal.call_deferred(_reveal_next)
		_reveal_next = 0


# What the cards on screen were drawn from.
func _cards_key() -> String:
	return "%s|%d|%s|%s" % [_document.path, _document.model.version, _section, _location]


# In a scroller of its own, so that it never makes the bottom panel taller. The
# picture shrinks to what height the scroller has, to leave the slider and
# caption in view.
func _build_monitor() -> void:
	var side: ScrollContainer = ScrollContainer.new()
	side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_middle.add_child(side)
	_monitor = SeMonitor.new(services)
	side.add_child(_monitor)
	side.resized.connect(func() -> void: _monitor.fit_into(side.size.y))


# The shot the selected card is seen from, as far as its section says.
func _show_monitor() -> void:
	if _monitor == null:
		return
	var started: int = SePerf.start()
	_point_monitor(selected_card())
	SePerf.report("script monitor", started)


func _point_monitor(card: ScriptView.Card) -> void:
	if card == null:
		_monitor.clear_line_shot("Pick a line to see its shot.")
		return
	var shot: String = ScriptView.shot_for(_document.model, card)
	if shot.is_empty():
		_monitor.clear_line_shot("No camera cut in this section up to here.")
	elif shot != "free" and _location.is_empty():
		_monitor.clear_line_shot("No location plays this conversation yet, "
				+ "so there's no shot to show.")
	else:
		_monitor.show_line_shot(_location, shot,
				SeScriptNames.new(services, _location).name_of(ScriptCue.SHOT, shot))


# Scrolls to a card, once it has its place.
# Brings the card into view, once the cards are laid out: asked at once, the
# list goes by places they haven't got yet and jumps to its end.
func _reveal(card_id: int) -> void:
	if is_inside_tree():
		get_tree().create_timer(REVEAL_AFTER).timeout.connect(_scroll_to.bind(card_id))


# A hidden list has no room to scroll in.
func _scroll_to(card_id: int) -> void:
	var card: SeEntryCard = _cards.card_node(card_id)
	if card != null and _scroll.is_visible_in_tree() and _scroll.is_ancestor_of(card):
		_scroll.ensure_control_visible(card)


# Fills the card the running game is playing, if what's shown is what it plays,
# and brings it into view when it moves on. Never changes section by itself.
func _mark_playing() -> void:
	if not _built:
		return
	var found: int = 0
	var now: Dictionary = services.link.now
	if _document != null and str(now.get("conversation", "")) == String(_conversation) \
			and str(now.get("section", "")) == String(_section):
		found = ScriptView.card_playing(cards_now(), model(), int(str(now.get("line", 0))),
				str(now.get("text", "")))
	_cards.mark_now(found)
	if found != 0 and found != _playing and not _cards.pending():
		_reveal.call_deferred(found)
	_playing = found


func _is_game_listening() -> bool:
	return services.link.running and not services.link.broken


func _refresh_toolbar_and_commands() -> void:
	if not _built:
		return
	var open: bool = _document != null
	_title.text = "◆ %s ▾" % (_document.title if open else "Choose a conversation")
	_file.text = _document.path.get_file() if open else ""
	_file.tooltip_text = _document.path if open else ""
	services.commands.refresh()
	_save.text = "● Save" if open and _document.is_dirty() else "✓ Saved"
	_save.visible = open


func _refresh_banner() -> void:
	var show_it: bool = _document != null and _document.conflicted
	_banner.visible = show_it
	if not show_it:
		_comparing = false
		return
	var gone: bool = not _document.exists()
	var said: String = "%s was deleted outside Godot's panel" % _document.title if gone \
			else "%s changed on disk" % _document.title
	var choices: Array[Button] = []
	if not gone:
		choices.append(_button("Back to my cards" if _comparing else "Compare", toggle_compare))
		choices.append(_button("Take theirs", take_theirs))
	choices.append(_button("Keep mine", keep_mine))
	_banner.set_content("%s. Your unsaved edits are kept until you choose." % said, choices)


# The one thing to say when there are no cards to show. Returns whether there
# are.
func _refresh_notice() -> bool:
	var text: String = ""
	var action: Button = null
	if _document == null:
		if _conversation.is_empty():
			text = "Pick a conversation to write."
		else:
			text = "%s isn't there any more." % WorkspaceNames.words(String(_conversation))
		action = SeCommandButton.new(services.commands, COMMAND_CHOOSE, services.editor, true)
	elif not _document.exists() and not _document.is_dirty():
		text = "%s isn't there any more." % _document.title
		action = SeCommandButton.new(services.commands, COMMAND_CHOOSE, services.editor, true)
	elif not _document.model.read_only_reason.is_empty():
		text = _document.model.read_only_reason
		action = _button("Show the file", func() -> void:
				services.editor.show_file(_document.path))
	elif _document.model.sections().is_empty():
		text = "%s has no sections yet." % _document.title
		action = _button("Add one", func() -> void:
				_flows.new_section(_notice.get_screen_position()))
	_notice.visible = not text.is_empty()
	if _notice.visible:
		_notice.set_content(text, services.editor.icon(&"NodeWarning"), action)
	return text.is_empty()


func _refresh_pills() -> void:
	var ids: PackedStringArray = PackedStringArray()
	var labels: PackedStringArray = PackedStringArray()
	var hints: PackedStringArray = PackedStringArray()
	for each: DlgSection in _document.model.sections():
		ids.append(String(each.name))
		labels.append(WorkspaceNames.words(String(each.name)))
		var hint: String = "~ %s" % each.name
		if not each.guard.is_empty():
			hint += "  ·  only if %s" % each.guard.trim_prefix("?").strip_edges()
		hints.append(hint)
	_pills.set_pills(ids, labels, String(_section), hints, "+ section")


func _draw_compare() -> void:
	var lines: PackedStringArray = PackedStringArray()
	var mine: String = "[color=#%s]yours[/color]" % SeStyle.EMBER.to_html(false)
	var theirs: String = "[color=#6f9ccf]on disk[/color]"
	lines.append("%s is what you have unsaved; %s is the file now." % [mine, theirs])
	for row: ScriptDiff.Row in ScriptDiff.changes(_document.model.text(), _document.disk_text()):
		var text: String = row.text.replace("[", "[lb]")
		match row.kind:
			ScriptDiff.Kind.MINE:
				lines.append("%s    %s" % [mine, text])
			ScriptDiff.Kind.THEIRS:
				lines.append("%s  %s" % [theirs, text])
			ScriptDiff.Kind.GAP:
				lines.append("[color=#808890]⋯[/color]")
			_:
				lines.append("[color=#808890]          %s[/color]" % text)
	_compare.text = "\n".join(lines)


func _button(label: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = label
	button.theme_type_variation = &"SeButton"
	# Deferred: the action may rebuild what holds this button.
	button.pressed.connect(action, CONNECT_DEFERRED)
	return button


# ---- helpers -----------------------------------------------------------------

func _choose() -> void:
	show_requested.emit()
	build()
	var items: Array[SePickerItem] = []
	var talks: Array[SeCatalogStory.Talk] = SeCatalogStory.of(services.catalog).conversations()
	for talk: SeCatalogStory.Talk in talks:
		items.append(SePickerItem.new(String(talk.id), talk.title,
				"Said in passing" if talk.remarks else "Conversations", String(talk.id)))
	items.sort_custom(func(a: SePickerItem, b: SePickerItem) -> bool:
			return a.group < b.group or (a.group == b.group and a.label < b.label))
	popups.ask(items, func(id: String) -> void:
			open_conversation(StringName(id)), _title)


func _show_self() -> void:
	show_requested.emit()
	build()


# Godot turns the bottom panel to Output as a game starts, which would hide the
# line being played and the monitor following it, so the panel comes back. With
# something unsaved the start waits for the answer, and so does this.
func _stay_in_view() -> void:
	if not services.save_first.is_asking():
		_come_back.call_deferred()
	elif not services.save_first.settled.is_connected(_on_play_settled):
		services.save_first.settled.connect(_on_play_settled, CONNECT_ONE_SHOT)


# Deferred: "Save all and continue" starts the game after saying it's settled.
func _on_play_settled() -> void:
	_come_back.call_deferred()


func _come_back() -> void:
	if services.player.is_running():
		_show_self()


# The workspace's conversation, for an area that has just chosen one.
func _open_current() -> void:
	_show_self()
	if not services.workspace.conversation.is_empty():
		open_conversation(services.workspace.conversation, services.workspace.section)


func _open_first() -> void:
	var wanted: StringName = services.workspace.conversation
	var at: StringName = services.workspace.section
	if wanted.is_empty():
		wanted = StringName(services.memory.text(SeMemory.CONVERSATION))
		at = StringName(services.memory.text(SeMemory.SECTION))
	if not wanted.is_empty():
		open_conversation(wanted, at)


func _path_of(id: StringName) -> String:
	var talk: SeCatalogStory.Talk = SeCatalogStory.of(services.catalog).conversation(id)
	return talk.path if talk != null else ""


# [param wanted] if there is such a section, else "start", else the first.
func _existing_section(wanted: StringName) -> StringName:
	if _document == null:
		return &""
	if _document.model.section_named(wanted) != null:
		return wanted
	if _document.model.section_named(&"start") != null:
		return &"start"
	var found: Array[DlgSection] = _document.model.sections()
	return found[0].name if not found.is_empty() else &""


# Stops holding the open document: it stays registered while it has unsaved
# edits, so Godot still counts and saves them.
func _leave_document() -> void:
	if _document == null:
		return
	_document.typing = Callable()
	_document.commit_typing = Callable()
	if not _document.is_dirty():
		services.documents.remove(_document)
	_document = null


# Taking what's being typed closes its box, which would drop the keyboard. False
# if it can't be written: the box stays, and nothing else should change under it.
func _commit_typing() -> bool:
	if _cards == null:
		return true
	var had_keyboard: bool = has_focus_inside()
	var taken: bool = _cards.commit_all()
	if had_keyboard:
		_keep_keyboard()
	return taken


# Other areas write into the chosen line (a sound, say), so it's only said while
# the workspace means the conversation and section shown here.
func _publish_line() -> void:
	var shown: bool = _document != null and services.workspace.section == _section
	shown = shown and services.workspace.conversation == _conversation
	services.workspace.set_line(_selected if shown else 0)


# An undo, or taking what's on disk, can take the open section away.
func _keep_to_a_section() -> void:
	if _document == null or _document.model.section_named(_section) != null:
		return
	_section = _existing_section(_section)
	_selected = 0
	services.workspace.set_conversation(_conversation, _section)


func _writable() -> bool:
	return _document != null and _document.model.read_only_reason.is_empty() \
			and not _section.is_empty() and not _comparing


func _with_button(flow: Callable, command: StringName) -> void:
	var anchor: Control = _add_buttons.get(command)
	flow.call(anchor if anchor != null else self)


func _step_through(back: bool) -> void:
	if _document == null or not _commit_typing():
		return
	var label: String = _document.undo_label() if back else _document.redo_label()
	var focus: int = _document.undo() if back else _document.redo()
	if focus == -1:
		var nothing: String = "Nothing to undo." if back else "Nothing to redo."
		services.say(_document.last_error if not _document.last_error.is_empty() else nothing,
				not _document.last_error.is_empty())
	else:
		services.say("%s: %s." % ["Undid" if back else "Redid", label])
		show_line(focus)
		_keep_to_a_section()
	_keep_keyboard()
	_queue_refresh()


# A choice made in a popup or a banner leaves the keyboard nowhere: bring it
# back, so that the next Ctrl+Z means the conversation and not the scene.
func _keep_keyboard() -> void:
	# Never taken from somewhere the user has since clicked.
	if is_visible_in_tree() and get_viewport().gui_get_focus_owner() == null:
		grab_focus()


# A moment that runs this conversation, best the one where the open location is;
# failing that, any moment played where the conversation plays.
func _moment_to_play() -> SeCatalogStory.Moment:
	var running: Array[SeCatalogStory.Moment] = SeCatalogScript.of(services.catalog) \
			.moments_running(_conversation)
	var here: String = services.workspace.location
	for moment: SeCatalogStory.Moment in running:
		if not here.is_empty() and services.player.scene_of(moment.id) == here:
			return moment
	if not running.is_empty():
		return running[0]
	for moment: SeCatalogStory.Moment in SeCatalogStory.of(services.catalog).moments():
		if not here.is_empty() and services.player.scene_of(moment.id) == here:
			return moment
	return null


# ---- signals -----------------------------------------------------------------

func _on_visibility_changed() -> void:
	if is_inside_tree() and is_visible_in_tree():
		build()
		if services != null:
			services.documents.check_disk()
		# What the game moved on to while the panel was away.
		if _playing != 0:
			_reveal(_playing)


func _on_conversation_changed(conversation: StringName, at_section: StringName) -> void:
	if not _built or conversation.is_empty():
		return
	if conversation != _conversation:
		open_conversation(conversation, at_section)
	elif at_section != _section:
		show_section(at_section)


func _on_location_changed(_path: String) -> void:
	_shown_key = ""
	_queue_refresh()


func _on_catalog_cleared() -> void:
	# Names may have changed; words being typed are left alone until done.
	if _cards != null and not _cards.pending():
		_shown_key = ""
		_queue_refresh()


func _on_reloaded(reloaded: SeDocument) -> void:
	if reloaded != _document:
		return
	_section = _existing_section(_section)
	var found: Array[ScriptView.Card] = cards_now()
	# Ids are new after a reload: keep the same place instead.
	_selected = found[clampi(_selected_at, 0, found.size() - 1)].id \
			if _selected != 0 and not found.is_empty() else 0
	_shown_key = ""
	services.say("%s changed on disk and was read again." % _document.title)
	_queue_refresh()


func _on_conflicted(conflicted: SeDocument) -> void:
	if conflicted != _document:
		return
	services.say("%s changed on disk: choose what to keep in the Script panel."
			% _document.title, true)
	_queue_refresh()
