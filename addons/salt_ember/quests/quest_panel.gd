@tool
class_name SeQuestPanel
extends VBoxContainer
## The Quest panel along the bottom of the editor: the quest and its stages on
## the left, whatever is chosen on the right. It only shows and asks; every
## change is [SeQuestDesk]'s.

const LEFT_WIDTH: int = 260
const FIELD_WIDTH: int = 110

var _desk: SeQuestDesk
var _services: SeServices
var _banner: SeBanner
var _picker: SePicker
var _on_pick: Callable = Callable()
var _quest_chip: Button
var _unsaved: Label
var _new_quest: SeNameRow
var _empty: VBoxContainer
var _body: HBoxContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _stage_name: SeNameRow = null
# Which part is waiting for a new flag's name: &"check", &"action", &"point".
var _naming_flag: StringName = &""
var _flag_name: SeNameRow = null
var _check_button: Control = null
var _action_button: Control = null
var _advanced: bool = false
var _stale: bool = false
var _queued: bool = false
# What puts each field's words in, called as it is left or before a save.
var _appliers: Array[Callable] = []


func _init(desk: SeQuestDesk) -> void:
	_desk = desk
	_services = desk.services
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_header()
	_banner = SeBanner.new()
	_banner.visible = false
	add_child(_banner)
	_new_quest = SeNameRow.new("Name your quest", "Make quest")
	_new_quest.visible = false
	_new_quest.named.connect(func(text: String) -> void:
			_new_quest.visible = false
			_complain(_desk.create_quest(text)))
	add_child(_new_quest)
	_empty = VBoxContainer.new()
	_empty.add_child(SeNotice.new("No quests yet.", _services.editor.icon(&"Info"),
			SeCommandButton.new(_services.commands, &"quest.new", _services.editor, true)))
	add_child(_empty)
	_body = HBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_M))
	add_child(_body)
	_left = _column(false)
	_right = _column(true)
	_picker = SePicker.new()
	_picker.picked.connect(_on_picked)
	add_child(_picker)
	_desk.changed.connect(_queue_refresh)
	_desk.asked.connect(_on_asked)
	_services.documents.gathering.connect(_apply_typed)
	refresh()


func _notification(what: int) -> void:
	# What changed while it was out of sight is shown when it is next seen.
	if what == NOTIFICATION_VISIBILITY_CHANGED and _stale and is_visible_in_tree():
		_queue_refresh()


## Fills the panel from the desk.
func refresh() -> void:
	_queued = false
	# Rebuilding would take the field being typed in away.
	if _typing():
		_stale = true
		return
	_stale = false
	var started: int = SePerf.start()
	var made: Quest = _desk.quest()
	_quest_chip.text = "%s ▾" % (_title_of(made) if made != null else "No quest")
	_quest_chip.disabled = made == null
	_unsaved.visible = made != null and _desk.is_unsaved(made.id)
	_refresh_banner(made)
	_empty.visible = made == null
	_body.visible = made != null
	_stage_name = null
	_flag_name = null
	_check_button = null
	_action_button = null
	_appliers.clear()
	_clear(_left)
	_clear(_right)
	if made == null:
		return
	_fill_left(made)
	match _desk.view:
		SeQuestDesk.View.POINT:
			_fill_point(made)
		SeQuestDesk.View.STAGE:
			var chosen: QuestStage = _desk.stage()
			if chosen == null:
				_fill_quest(made)
			else:
				_fill_stage(made, chosen)
		_:
			_fill_quest(made)
	SePerf.report("quest panel refresh", started)


## The panel's own chooser, for the driver and tests.
func picker() -> SePicker:
	return _picker


# ---- the frame ---------------------------------------------------------------

func _build_header() -> void:
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	_quest_chip = Button.new()
	_quest_chip.theme_type_variation = &"SeChip"
	_quest_chip.tooltip_text = "Choose a quest."
	_quest_chip.pressed.connect(_pick_quest)
	line.add_child(_quest_chip)
	line.add_child(SeCommandButton.new(_services.commands, &"quest.new", _services.editor))
	var gap: Control = Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(gap)
	_unsaved = Label.new()
	_unsaved.theme_type_variation = &"SeUnsaved"
	_unsaved.text = "● Not saved"
	line.add_child(_unsaved)
	line.add_child(SeCommandButton.new(_services.commands, &"quest.save", _services.editor))
	add_child(line)


# The one decision that can't wait: the file changed outside, under edits.
func _refresh_banner(made: Quest) -> void:
	var open_document: SeQuestDocument = _desk.document() if made != null else null
	_banner.visible = open_document != null and open_document.conflicted
	if not _banner.visible:
		return
	var gone: bool = not FileAccess.file_exists(open_document.path)
	var choices: Array[Button] = []
	if not gone:
		choices.append(_answer("Take theirs", _desk.take_theirs))
	choices.append(_answer("Keep mine", _desk.keep_mine))
	_banner.set_content("%s %s. Your unsaved edits are kept until you choose." % [
			open_document.title,
			"was deleted outside Godot's panel" if gone else "changed on disk"], choices)


func _answer(text: String, then: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(then)
	return button


func _column(wide: bool) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if wide:
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		scroll.custom_minimum_size.x = SeStyle.px(LEFT_WIDTH)
	_body.add_child(scroll)
	var inside: VBoxContainer = VBoxContainer.new()
	inside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inside.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	scroll.add_child(inside)
	return inside


# ---- the list on the left ------------------------------------------------------

func _fill_left(made: Quest) -> void:
	var whole: SeListRow = SeListRow.new("The quest", "", _services.editor.icon(&"CheckBox"))
	whole.one_click = true
	whole.selected = _desk.view == SeQuestDesk.View.QUEST
	whole.activated.connect(func() -> void: _desk.choose(made.id))
	_left.add_child(whole)
	_left.add_child(SeSectionHeader.new("Stages"))
	for index: int in made.stages.size():
		var each: QuestStage = made.stages[index]
		if each != null:
			_left.add_child(_stage_row(made, each, index))
	if made.stages.is_empty():
		_left.add_child(_small("No stages yet."))
	_stage_name = SeNameRow.new("Name the next stage", "Add stage")
	_stage_name.named.connect(func(text: String) -> void: _complain(_desk.add_stage(text)))
	_left.add_child(_stage_name)
	_left.add_child(SeSectionHeader.new("Interaction points here"))
	var points: int = 0
	for spot: SeCatalogQuests.Spot in _desk.catalog().spots():
		if not spot.used:
			continue
		points += 1
		var row: SeListRow = SeListRow.new(spot.title, "", _services.editor.icon(&"ToolSelect"))
		row.tooltip_text = "%s\n%s" % [spot.title, spot.node_path]
		row.one_click = true
		row.selected = _desk.view == SeQuestDesk.View.POINT \
				and _desk.point_path == spot.node_path
		var path: String = spot.node_path
		row.activated.connect(func() -> void: _desk.choose_point(path))
		_left.add_child(row)
	if points == 0:
		_left.add_child(_small("None in this location."))
	_left.add_child(SeCommandButton.new(_services.commands, &"quest.new_point",
			_services.editor))


func _stage_row(made: Quest, each: QuestStage, index: int) -> SeListRow:
	var row: SeListRow = SeListRow.new(_stage_title(each), "")
	row.one_click = true
	row.selected = _desk.view == SeQuestDesk.View.STAGE and _desk.stage_id == each.id
	var id: StringName = each.id
	var quest_id: StringName = made.id
	row.activated.connect(func() -> void: _desk.choose(quest_id, id))
	if index > 0:
		row.add_action(_services.editor.icon(&"ArrowUp"), "Move up",
				func() -> void: _desk.move_stage(id, -1))
	row.add_action(_services.editor.icon(&"Remove"), "Remove",
			func() -> void: _desk.remove_stage(id))
	return row


# ---- what's chosen, on the right ------------------------------------------------

func _fill_quest(made: Quest) -> void:
	var document: SeQuestDocument = _desk.document()
	_show_problems(&"")
	_right.add_child(SeSectionHeader.new("Quest"))
	_field("Title", _line(made.title, func(text: String) -> void:
			document.set_value("Rename the quest", made, &"title", text.strip_edges())))
	_field("Journal", _words(made.journal, func(text: String) -> void:
			document.set_value("Change the journal", made, &"journal", text)))
	_header_with("Starts when", &"quest.add_check", true)
	_show_checks(made, &"starts_when",
			"Nothing: a conversation starts it.")
	_header_with("When finished", &"quest.add_action", false)
	_show_actions(made, &"on_complete")
	_right.add_child(SeSectionHeader.new("The lantern"))
	_field("Lantern lines", _chooser(
			WorkspaceNames.words(String(made.remarks)) if made.remarks != &"" else "None",
			_desk.remarks_choices, func(id: String) -> void:
					document.set_value("Choose the lantern lines", made, &"remarks",
							StringName(id))))
	var priority: SpinBox = SpinBox.new()
	priority.min_value = -100
	priority.max_value = 100
	priority.value = made.priority
	priority.tooltip_text = "Higher goes first when two quests want the lantern."
	priority.value_changed.connect(func(value: float) -> void:
			document.set_value("Change the priority", made, &"priority", roundi(value)))
	_appliers.append(priority.apply)
	_field("Priority", priority)
	var holds: CheckBox = CheckBox.new()
	holds.text = "The boat waits for this"
	holds.button_pressed = made.holds_the_boat
	holds.tooltip_text = "You can't row out until every stage is done."
	holds.toggled.connect(func(on: bool) -> void:
			document.set_value("Change what the boat waits for", made, &"holds_the_boat", on))
	_field("Boat", holds)
	_show_advanced(made, &"starts_when", "Quest id: %s" % made.id)


func _fill_stage(made: Quest, each: QuestStage) -> void:
	var document: SeQuestDocument = _desk.document()
	_show_problems(each.id)
	_right.add_child(SeSectionHeader.new("Stage", SeCommandButton.new(
			_services.commands, &"quest.play_stage", _services.editor)))
	_show_play_from(made, each)
	if SeQuestDocument.has_own_file(each):
		_show_own_file(each)
		return
	var title: LineEdit = _line(each.title, func(text: String) -> void:
			document.set_value("Rename the stage", each, &"title", text.strip_edges()))
	# What the lists call it while it has none.
	title.placeholder_text = WorkspaceNames.words(String(each.id))
	_field("Title", title)
	_field("Journal", _words(each.journal, func(text: String) -> void:
			document.set_value("Change the journal", each, &"journal", text)))
	_header_with("Complete when", &"quest.add_check", true)
	_show_checks(each, &"done_when", "Nothing: the story moves it on.")
	_header_with("Then", &"quest.add_action", false)
	_show_actions(each, &"on_done")
	_right.add_child(SeSectionHeader.new("The lantern"))
	var story: SeCatalogStory = SeCatalogStory.of(_services.catalog)
	var target: String = "Nobody"
	if each.hint_target != &"":
		target = story.person_name(each.hint_target) \
				if ResourceLoader.exists("res://data/people/%s.tres" % each.hint_target) \
				else WorkspaceNames.words(String(each.hint_target).to_snake_case())
	_field("Leans toward", _chooser(target, _desk.target_choices, func(id: String) -> void:
			document.set_value("Choose where the lantern leans", each, &"hint_target",
					StringName(id))))
	var nudge: Button = _chooser(
			WorkspaceNames.words(String(each.nudge)) if each.nudge != &"" else "None",
			_desk.nudge_choices, func(id: String) -> void:
					document.set_value("Choose the nudge", each, &"nudge", StringName(id)))
	if made.remarks == &"" and each.nudge == &"":
		nudge.disabled = true
		nudge.tooltip_text = "Choose the quest's lantern lines first."
	_field("Nudges with", nudge)
	_show_advanced(each, &"done_when", "Stage id: %s" % each.id)


# Where "Play this stage" starts the game, and the way to change it.
func _show_play_from(made: Quest, each: QuestStage) -> void:
	var found: SeCatalogStory.Moment = _desk.moment_for(made.id, each.id)
	var id: StringName = made.id
	var keep: Callable = func(moment: String) -> void: _desk.play_from(id, StringName(moment))
	if found == null:
		_right.add_child(SeNotice.new("No moment starts in this location.",
				_services.editor.icon(&"NodeWarning"),
				_chooser("Choose where to start", _desk.moment_choices, keep)))
		return
	_field("Plays from", _chooser(found.title, _desk.moment_choices, keep))


# The quest's file only refers to such a stage, so changes made here would be lost.
func _show_own_file(each: QuestStage) -> void:
	var show: Button = Button.new()
	show.text = "Show in Inspector"
	var path: String = each.resource_path
	show.pressed.connect(func() -> void: _services.editor.edit_resource(path))
	_right.add_child(SeNotice.new("This stage is a file of its own (%s). Change it there."
			% path.get_file(), _services.editor.icon(&"Info"), show))


func _fill_point(made: Quest) -> void:
	var chosen: InteractionPoint = _desk.point()
	if chosen == null:
		var back: Button = Button.new()
		back.text = "Back to the quest"
		back.pressed.connect(func() -> void: _desk.choose(made.id))
		_right.add_child(SeNotice.new("That interaction point isn't in this location.",
				_services.editor.icon(&"NodeWarning"), back))
		return
	_right.add_child(SeSectionHeader.new("Interaction point", SeCommandButton.new(
			_services.commands, &"quest.show_point", _services.editor)))
	_field("Prompt", _line(chosen.prompt, func(text: String) -> void:
			_desk.set_point(&"prompt", text.strip_edges())))
	var plays: String = "Nothing"
	if chosen.cutscene != &"":
		plays = WorkspaceNames.words(String(chosen.cutscene))
		if chosen.section != &"":
			plays = "%s › %s" % [plays, WorkspaceNames.words(String(chosen.section))]
	_field("Plays", _chooser(plays, _play_choices, func(id: String) -> void:
			_services.editor.set_undoably("Choose what it plays", _services.editor.edited_root(), [
				[chosen, &"cutscene", StringName(id.get_slice(".", 0))],
				[chosen, &"section", StringName(id.get_slice(".", 1))],
			])))
	_field("Sets a flag", _chooser(
			WorkspaceNames.words(String(chosen.done)) if chosen.done != &"" else "None",
			_point_flag_choices, _on_point_flag))
	if _naming_flag == &"point":
		_right.add_child(_new_flag_row(func(text: String) -> String:
				return _desk.set_point_new_flag(text)))
	_header_with("Then", &"quest.add_action", false)
	_show_actions(chosen, &"actions")
	var repeats: CheckBox = CheckBox.new()
	repeats.text = "Works again every time"
	repeats.button_pressed = chosen.repeat
	repeats.toggled.connect(func(on: bool) -> void: _desk.set_point(&"repeat", on))
	_right.add_child(repeats)
	_right.add_child(_small("The player must be able to face it: the orange box in the "
			+ "scene. A stage waits for it as “Used %s”." % chosen.prompt))


func _show_problems(stage_id: StringName) -> void:
	for problem: SeQuestDesk.Problem in _desk.problems():
		if stage_id != &"" and problem.stage != stage_id:
			continue
		var show: Button = null
		if stage_id == &"" and problem.stage != &"":
			show = Button.new()
			show.text = "Show"
			var at: StringName = problem.stage
			show.pressed.connect(func() -> void: _desk.choose(_desk.quest_id, at))
		_right.add_child(SeNotice.new(problem.text, _services.editor.icon(&"NodeWarning"), show))


func _show_checks(target: Resource, property: StringName, empty: String) -> void:
	var text: String = target.get(property)
	var parts: Array[WorkspaceCondition.Part] = WorkspaceCondition.parse(text)
	var names: WorkspaceQuestWords.Names = _desk.catalog().names()
	if parts.is_empty():
		_right.add_child(_small(empty))
	for index: int in parts.size():
		var part: WorkspaceCondition.Part = parts[index]
		var row: SeListRow = SeListRow.new(WorkspaceQuestWords.part(part, names), part.text())
		var at: int = index
		row.add_action(_services.editor.icon(&"Remove"), "Remove",
				func() -> void: _desk.remove_check(target, property, at))
		_right.add_child(row)
	if _naming_flag == &"check":
		_right.add_child(_new_flag_row(func(name_given: String) -> String:
				return _desk.add_new_flag_check(target, property, name_given)))


func _show_actions(target: Object, property: StringName) -> void:
	var list: Array[QuestAction] = target.get(property)
	var names: WorkspaceQuestWords.Names = _desk.catalog().names()
	if list.is_empty():
		_right.add_child(_small("Nothing more."))
	for index: int in list.size():
		var made: QuestAction = list[index]
		var line: HBoxContainer = HBoxContainer.new()
		var row: SeListRow = SeListRow.new(WorkspaceQuestWords.action(made, names), "")
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var at: int = index
		row.add_action(_services.editor.icon(&"Remove"), "Remove",
				func() -> void: _remove_action(target, property, at))
		line.add_child(row)
		var give: GiveItemAction = made as GiveItemAction
		if give != null and target is Resource:
			line.add_child(_count_of(give))
		_right.add_child(line)
	if _naming_flag == &"action" and target is Resource:
		var resource: Resource = target
		_right.add_child(_new_flag_row(func(name_given: String) -> String:
				return _desk.add_new_flag_action(resource, property, name_given)))


func _count_of(give: GiveItemAction) -> SpinBox:
	var count: SpinBox = SpinBox.new()
	count.min_value = 1
	count.max_value = 99
	count.value = give.count
	count.tooltip_text = "How many."
	count.editable = not SeQuestDocument.has_own_file(give)
	var document: SeQuestDocument = _desk.document()
	count.value_changed.connect(func(value: float) -> void:
			document.set_value("Change how many", give, &"count", roundi(value)))
	_appliers.append(count.apply)
	return count


func _show_advanced(target: Resource, property: StringName, id_text: String) -> void:
	var toggle: CheckButton = CheckButton.new()
	toggle.text = "Advanced"
	toggle.button_pressed = _advanced
	toggle.toggled.connect(func(on: bool) -> void:
			_advanced = on
			_queue_refresh())
	_right.add_child(toggle)
	if not _advanced:
		return
	var document: SeQuestDocument = _desk.document()
	var written: String = target.get(property)
	_field("Condition", _line(written, func(text: String) -> void:
			document.set_value("Write the condition", target, property, text.strip_edges())))
	_right.add_child(_small(id_text))


# ---- choosing ------------------------------------------------------------------

# [param anchor_of] returns what the picker opens under.
func _pick(items: Array[SePickerItem], anchor_of: Callable, then: Callable) -> void:
	_on_pick = then
	_picker.set_items(items)
	_open_picker(anchor_of)


# Opened a frame on: a tab just brought up, or a button just made, has no place
# on screen yet.
func _open_picker(anchor_of: Callable) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	var found: Variant = anchor_of.call()
	if not is_instance_valid(found):
		return
	var anchor: Control = found
	if anchor.is_inside_tree() and anchor.is_visible_in_tree():
		_picker.open_under(anchor)


func _on_picked(id: String) -> void:
	var then: Callable = _on_pick
	_on_pick = Callable()
	if then.is_valid():
		then.call(id)


func _on_asked(what: StringName) -> void:
	_naming_flag = &""
	refresh()
	match what:
		&"quest_name":
			_new_quest.visible = true
			_focus(_new_quest)
		&"stage_name":
			_focus(_stage_name)
		&"check":
			_ask_check()
		&"action":
			_ask_action()


func _ask_check() -> void:
	var made: Quest = _desk.quest()
	var chosen: QuestStage = _desk.stage() if _desk.view == SeQuestDesk.View.STAGE else null
	if made == null:
		return
	var target: Resource = chosen if chosen != null else made
	var property: StringName = &"done_when" if chosen != null else &"starts_when"
	_pick(_desk.check_choices(), func() -> Control: return _check_button,
			func(id: String) -> void:
			if id == SeQuestDesk.NEW_FLAG:
				_name_flag(&"check")
			else:
				_complain(_desk.pick_check(target, property, id)))


func _ask_action() -> void:
	var made: Quest = _desk.quest()
	if made == null:
		return
	if _desk.view == SeQuestDesk.View.POINT:
		var chosen: InteractionPoint = _desk.point()
		if chosen != null:
			_pick(_desk.action_choices(), func() -> Control: return _action_button,
					_add_point_action)
		return
	var at: QuestStage = _desk.stage() if _desk.view == SeQuestDesk.View.STAGE else null
	var target: Resource = at if at != null else made
	var property: StringName = &"on_done" if at != null else &"on_complete"
	_pick(_desk.action_choices(), func() -> Control: return _action_button,
			func(id: String) -> void:
			if id == SeQuestDesk.NEW_FLAG:
				_name_flag(&"action")
			else:
				_desk.pick_action(target, property, id))


func _add_point_action(id: String) -> void:
	var chosen: InteractionPoint = _desk.point()
	var made: QuestAction = _desk.point_action_for(id)
	if chosen == null or made == null:
		if id == SeQuestDesk.NEW_FLAG:
			_services.say("For a new flag, use “Sets a flag” above.", true)
		return
	var after: Array[QuestAction] = chosen.actions.duplicate()
	after.append(made)
	_desk.set_point(&"actions", after)


func _remove_action(target: Object, property: StringName, index: int) -> void:
	var resource: Resource = target as Resource
	if resource != null:
		_desk.remove_action(resource, property, index)
		return
	var chosen: InteractionPoint = _desk.point()
	if chosen != null and index < chosen.actions.size():
		var after: Array[QuestAction] = chosen.actions.duplicate()
		after.remove_at(index)
		_desk.set_point(&"actions", after)


func _play_choices() -> Array[SePickerItem]:
	var found: Array[SePickerItem] = [SePickerItem.new("", "Nothing")]
	for talk: SeCatalogStory.Talk in SeCatalogStory.of(_services.catalog).conversations():
		if talk.remarks:
			continue
		found.append(SePickerItem.new(String(talk.id), talk.title, talk.title, String(talk.id)))
		for section: String in talk.sections:
			found.append(SePickerItem.new("%s.%s" % [talk.id, section],
					WorkspaceNames.words(section), talk.title, "%s.%s" % [talk.id, section]))
	return found


func _point_flag_choices() -> Array[SePickerItem]:
	var found: Array[SePickerItem] = [SePickerItem.new("", "None")]
	var registry: StoryRegistry = _desk.catalog().registry()
	for flag: StringName in registry.flag_names():
		if not StoryRegistry.is_family(flag):
			found.append(SeQuestDesk.flag_item(String(flag), flag, "Flags", registry.flags[flag]))
	found.append(SePickerItem.new(SeQuestDesk.NEW_FLAG, "New flag…", "Flags"))
	return found


func _on_point_flag(id: String) -> void:
	if id == SeQuestDesk.NEW_FLAG:
		_name_flag(&"point")
	else:
		_desk.set_point(&"done", StringName(id))


func _pick_quest() -> void:
	var items: Array[SePickerItem] = []
	for each: Quest in _desk.quests():
		items.append(SePickerItem.new(String(each.id), _title_of(each), "", String(each.id)))
	_pick(items, func() -> Control: return _quest_chip,
			func(id: String) -> void: _desk.choose(StringName(id)))


func _name_flag(part: StringName) -> void:
	_naming_flag = part
	refresh()
	_focus(_flag_name)


func _new_flag_row(make: Callable) -> SeNameRow:
	_flag_name = SeNameRow.new("Name the new flag", "Make flag")
	_flag_name.named.connect(func(text: String) -> void:
			_naming_flag = &""
			var said: String = make.call(text)
			_complain(said))
	return _flag_name


# ---- pieces --------------------------------------------------------------------

func _header_with(title: String, command: StringName, checks: bool) -> void:
	var button: SeCommandButton = SeCommandButton.new(_services.commands, command,
			_services.editor, false, "Add")
	if checks:
		_check_button = button
	else:
		_action_button = button
	_right.add_child(SeSectionHeader.new(title, button))


func _field(label: String, control: Control) -> void:
	var line: HBoxContainer = HBoxContainer.new()
	var said: Label = Label.new()
	said.text = label
	said.custom_minimum_size.x = SeStyle.px(FIELD_WIDTH)
	said.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(said)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(control)
	_right.add_child(line)


func _line(value: String, commit: Callable) -> LineEdit:
	var field: LineEdit = LineEdit.new()
	field.text = value
	field.text_submitted.connect(func(_text: String) -> void: field.release_focus())
	_apply_on_leaving(field, commit)
	return field


func _words(value: String, commit: Callable) -> TextEdit:
	var field: TextEdit = TextEdit.new()
	field.text = value
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.custom_minimum_size.y = SeStyle.px(SeStyle.ROW_HEIGHT * 2)
	_apply_on_leaving(field, commit)
	return field


func _chooser(shown: String, items: Callable, then: Callable) -> Button:
	var button: Button = Button.new()
	button.text = "%s ▾" % shown
	button.theme_type_variation = &"SeChip"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.pressed.connect(func() -> void:
			var offered: Array[SePickerItem] = items.call()
			_pick(offered, func() -> Control: return button, then))
	return button


func _small(text: String) -> Label:
	var said: Label = Label.new()
	said.theme_type_variation = &"SeSmall"
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.text = text
	return said


# [param commit] gets the words of [param field] when it is left, or when
# something is about to be saved. Only words typed since the last time: an old
# field never puts back what has since been changed some other way.
func _apply_on_leaving(field: Control, commit: Callable) -> void:
	var first: String = field.get(&"text")
	var applied: Array[String] = [first]
	var apply: Callable = func() -> void:
		var text: String = field.get(&"text")
		if text != applied[0]:
			applied[0] = text
			commit.call(text)
	field.focus_exited.connect(func() -> void:
			apply.call()
			if _stale:
				_queue_refresh())
	_appliers.append(apply)


func _apply_typed() -> void:
	for apply: Callable in _appliers.duplicate():
		if apply.is_valid():
			apply.call()


func _complain(error: String) -> void:
	if not error.is_empty():
		_services.say(error, true)
	_queue_refresh()


func _focus(row: SeNameRow) -> void:
	if row != null and row.is_inside_tree() and row.is_visible_in_tree():
		row.focus()


func _queue_refresh() -> void:
	# Out of sight, it does nothing: every edit in the editor would rebuild it.
	if is_inside_tree() and not is_visible_in_tree():
		_stale = true
		return
	if not _queued:
		_queued = true
		refresh.call_deferred()


func _typing() -> bool:
	if not is_inside_tree():
		return false
	var owner_of_focus: Control = get_viewport().gui_get_focus_owner()
	return (owner_of_focus is LineEdit or owner_of_focus is TextEdit) \
			and is_ancestor_of(owner_of_focus)


static func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


static func _title_of(made: Quest) -> String:
	return made.title if not made.title.is_empty() else WorkspaceNames.words(String(made.id))


static func _stage_title(each: QuestStage) -> String:
	return each.title if not each.title.is_empty() else WorkspaceNames.words(String(each.id))
