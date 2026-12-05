@tool
class_name SeStoryArea
extends SeArea
## Story: the chapters and their moments, the problems the story check found,
## the quests (when [constant QUESTS_SECTION] is there) and the conversations.
## A card says what's chosen and what you can do with it.

const ORDER: int = 20
const TITLE: String = "Story"
const ICON: String = "Script"

const PLAY_COMMAND: StringName = &"story.play"
const OPEN_LOCATION_COMMAND: StringName = &"story.open_location"
const OPEN_CONVERSATION_COMMAND: StringName = &"story.open_conversation"
const TIMELINES_COMMAND: StringName = &"story.timelines"
const WRITE_COMMAND: StringName = &"story.write"
const PROBLEMS_COMMAND: StringName = &"story.problems"
const CHECK_COMMAND: StringName = &"story.check"
const NEW_COMMAND: StringName = &"story.new_moment"
const MAKE_COMMAND: StringName = &"story.make_moment"
const CANCEL_COMMAND: StringName = &"story.cancel_moment"
const UNDO_COMMAND: StringName = &"story.undo_moment"
## The Play area's own way to play the current moment, when it's there.
const PLAY_AREA_COMMAND: StringName = &"play.play"
## A moment's row narrower than this doesn't name its kind.
const KIND_NAMED_FROM: int = 320
## What fills the Quests part: see [method register_commands].
const QUESTS_SECTION: String = "res://addons/salt_ember/quests/quests_section.gd"
## The cues that play a move.
const CLIP_CUES: Array[StringName] = [&"play", &"start", &"queue"]

## What the card is about.
enum Focus { NONE, MOMENT, CONVERSATION }

var _focus: Focus = Focus.NONE
var _quests: Control = null
var _card: SeCard
var _hint: SeNotice
var _chapters: VBoxContainer
var _problems_title: SeSectionHeader
var _problem_state: Label
var _problem_rows: VBoxContainer
var _search: LineEdit
var _conversations: VBoxContainer
var _closed_chapters: Dictionary[String, bool] = {}
var _notes_open: bool = false
# The conversations showing their sections. Opening one closes no other, so
# the rows above a clicked one never move between the clicks of a double-click.
var _open_talks: Dictionary[StringName, bool] = {}
# What each of the last check's findings says, worked out once: it reads files.
var _said: Dictionary[StoryReport.Finding, ProblemWords.Said] = {}
var _moment_rows: Dictionary[StringName, SeListRow] = {}
var _talk_rows: Dictionary[StringName, SeListRow] = {}
var _section_rows: Dictionary[StringName, SeListRow] = {}
var _lists_stale: bool = true
var _maker: SeMomentMaker
var _form: SeNewMomentForm = null
var _making: bool = false
# The moment just made, while it can still be undone from here.
var _made: SeMomentMaker.Made = null
# The moment that was chosen before it, to go back to if it's undone.
var _before_made: StringName = &""
var _made_notice: SeNotice


func setup(shared: SeServices) -> void:
	super(shared)
	services.catalog.cleared.connect(_on_lists_changed)
	services.problems.changed.connect(_on_problems_changed)
	services.workspace.moment_changed.connect(_on_moment_changed)
	services.workspace.conversation_changed.connect(_on_conversation_changed)
	_maker = SeMomentMaker.new(services.catalog)
	_maker.files_changed.connect(_on_moment_file_changed)


## What makes new moments.
func maker() -> SeMomentMaker:
	return _maker


## The Quests part, if ws-quests' section is there, is made now too, so it can
## add its commands: [code]setup(services)[/code] once, then
## [code]refresh()[/code] each time Story fills itself.
func register_commands(commands: SeCommands) -> void:
	commands.add(SeCommand.new(PLAY_COMMAND, "Play from here", _play_current)
			.with_icon(&"Play").with_tooltip("start the game at this moment")
			.when(func() -> bool: return _current_moment() != null))
	commands.add(SeCommand.new(OPEN_LOCATION_COMMAND, "Open location", _open_current_location)
			.with_icon(&"World3D").with_tooltip("open the place it happens in")
			.when(func() -> bool:
				var moment: SeCatalogStory.Moment = _current_moment()
				return moment != null and not moment.scene.is_empty()))
	commands.add(SeCommand.new(OPEN_CONVERSATION_COMMAND, "Open conversation",
			_open_current_conversation).with_icon(&"Script")
			.with_tooltip("write what is said")
			.when(func() -> bool: return not _wanted_conversation()[0].is_empty()))
	commands.add(SeCommand.new(TIMELINES_COMMAND, "Show timelines", _show_timelines)
			.with_icon(&"Animation").with_tooltip("show its moves in the Animation panel")
			.when(func() -> bool:
				var moment: SeCatalogStory.Moment = _current_moment()
				return moment != null and not moment.scene.is_empty()))
	commands.add(SeCommand.new(WRITE_COMMAND, "Write a conversation", _show_conversations)
			.with_icon(&"Edit").with_tooltip("find a conversation to write"))
	commands.add(SeCommand.new(PROBLEMS_COMMAND, "Show problems", _show_problems)
			.with_icon(&"StatusWarning"))
	commands.add(SeCommand.new(CHECK_COMMAND, "Check for problems",
			services.problems.check_now).with_icon(&"Reload")
			.with_tooltip("check that nothing in the story leads nowhere")
			.when(func() -> bool: return not services.problems.is_checking()))
	services.problems.changed.connect(commands.refresh)
	commands.add(SeCommand.new(NEW_COMMAND, "New moment…", _start_new_moment)
			.with_icon(&"Add").with_tooltip("make a place to play from, from what you're on"))
	commands.add(SeCommand.new(MAKE_COMMAND, "Make moment", _make_moment)
			.with_icon(&"Add").when(func() -> bool:
				return _making and not _form.draft.location.is_empty()))
	commands.add(SeCommand.new(CANCEL_COMMAND, "Cancel", _cancel_new_moment)
			.when(func() -> bool: return _making))
	commands.add(SeCommand.new(UNDO_COMMAND, "Undo", _undo_new_moment)
			.with_icon(&"UndoRedo").with_tooltip("take the new moment away again")
			.when(func() -> bool: return _made != null))
	if ResourceLoader.exists(QUESTS_SECTION):
		var script: GDScript = load(QUESTS_SECTION) as GDScript
		var made: Object = script.new()
		_quests = made as Control
		if _quests != null and _quests.has_method(&"setup"):
			_quests.call(&"setup", services)


func _notification(what: int) -> void:
	# A section never shown isn't a child of anything, so it's ours to free.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_quests) \
			and _quests.get_parent() == null:
		_quests.free()


func _build() -> void:
	_card = SeCard.new()
	add_child(_card)
	_hint = SeNotice.new("Pick a moment to play it, or a conversation to write.",
			services.editor.icon(&"Info"))
	add_child(_hint)
	_form = SeNewMomentForm.new(_maker,
			[_command_button(MAKE_COMMAND, true), _command_button(CANCEL_COMMAND)])
	_form.visible = false
	_form.changed.connect(services.commands.refresh)
	add_child(_form)
	_made_notice = SeNotice.new()
	_made_notice.visible = false
	add_child(_made_notice)
	add_child(SeSectionHeader.new("Chapters",
			SeCommandButton.new(services.commands, NEW_COMMAND, services.editor)))
	_chapters = _list()
	_problems_title = SeSectionHeader.new("Problems", SeCommandButton.new(
			services.commands, CHECK_COMMAND, services.editor, false, "Check"))
	add_child(_problems_title)
	_problem_state = Label.new()
	_problem_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_problem_state)
	_problem_rows = _list()
	if _quests != null:
		add_child(SeSectionHeader.new("Quests"))
		add_child(_quests)
	add_child(SeSectionHeader.new("Conversations"))
	_search = LineEdit.new()
	_search.placeholder_text = "Find a conversation…"
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_text: String) -> void: _fill_conversations())
	add_child(_search)
	_conversations = _list()


func _refresh() -> void:
	services.problems.check_if_never()
	if _lists_stale:
		_lists_stale = false
		_fill_chapters()
		_fill_conversations()
	_fill_problems()
	_mark_selection()
	_fill_card()
	_fill_new_moment()
	if _quests != null and _quests.has_method(&"refresh"):
		_quests.call(&"refresh")


func _list() -> VBoxContainer:
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override(&"separation", SeStyle.px(2))
	add_child(list)
	return list


# ---- chapters ---------------------------------------------------------------

func _fill_chapters() -> void:
	_clear(_chapters)
	_moment_rows.clear()
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	if story.moments().is_empty():
		_chapters.add_child(SeNotice.new(
				"There are no moments yet. A moment is a place in the story you can play from.",
				services.editor.icon(&"Info")))
		return
	for heading: String in story.headings():
		var moments: Array[SeCatalogStory.Moment] = story.moments_under(heading)
		var open: bool = not _closed_chapters.has(heading)
		var head: SeListRow = SeListRow.new(heading, _count(moments.size(), "moment"),
				services.editor.icon(_fold_icon(open)))
		head.one_click = true
		head.activated.connect(_toggle_chapter.bind(heading))
		_chapters.add_child(head)
		if not open:
			continue
		for moment: SeCatalogStory.Moment in moments:
			var icon: Texture2D = services.editor.icon(_kind_icon(moment.kind))
			var row: SeListRow = SeListRow.new(title_under(moment.title, heading),
					moment.kind_name(), icon)
			row.resized.connect(_fit_moment_row.bind(row, moment, icon))
			_fit_moment_row(row, moment, icon)
			row.chosen.connect(_choose_moment.bind(moment.id))
			row.activated.connect(_open_moment_location.bind(moment.id))
			row.add_action(services.editor.icon(&"Play"), "Play from here",
					_play_moment.bind(moment.id))
			_moment_rows[moment.id] = row
			_chapters.add_child(SeIndent.wrap(row))


# A moment's row names its kind where there's room for it. In a narrow dock the
# title has the room, and the icon, the tooltip and the card say the kind.
func _fit_moment_row(row: SeListRow, moment: SeCatalogStory.Moment, icon: Texture2D) -> void:
	var narrow: bool = row.size.x > 0.0 and row.size.x < SeStyle.px(KIND_NAMED_FROM)
	var kind: String = "" if narrow else moment.kind_name()
	if row.secondary() != kind:
		row.set_content(row.title(), kind, icon)
	row.tooltip_text = "%s\n%s" % [moment.title, moment.kind_name()]


func _toggle_chapter(heading: String) -> void:
	if _closed_chapters.has(heading):
		_closed_chapters.erase(heading)
	else:
		_closed_chapters[heading] = true
	# Rows are remade a moment later: the one clicked is still handling it.
	_on_lists_changed()
	mark_stale()


func _choose_moment(id: StringName) -> void:
	_focus = Focus.MOMENT
	if _made != null and _made.id != id:
		_made = null
	services.workspace.set_moment(id)
	mark_stale()


# ---- conversations ----------------------------------------------------------

func _fill_conversations() -> void:
	_clear(_conversations)
	_talk_rows.clear()
	_section_rows.clear()
	var query: String = _search.text.strip_edges().to_lower()
	var shown: int = 0
	for talk: SeCatalogStory.Talk in SeCatalogStory.of(services.catalog).conversations():
		if not _matches(talk, query):
			continue
		shown += 1
		var open: bool = _open_talks.has(talk.id) and not talk.remarks
		var about: String = "said in passing" if talk.remarks \
				else _count(talk.sections.size(), "section")
		var row: SeListRow = SeListRow.new(talk.title, about,
				services.editor.icon(_fold_icon(open)))
		row.chosen.connect(_choose_talk.bind(talk.id))
		row.activated.connect(services.open_conversation.bind(talk.id))
		_talk_rows[talk.id] = row
		_conversations.add_child(row)
		if not open:
			continue
		for section: String in talk.sections:
			var part: SeListRow = SeListRow.new(WorkspaceNames.words(section))
			part.chosen.connect(_choose_section.bind(talk.id, StringName(section)))
			part.activated.connect(services.open_conversation.bind(talk.id, StringName(section)))
			_section_rows[StringName("%s/%s" % [talk.id, section])] = part
			_conversations.add_child(SeIndent.wrap(part))
	if shown == 0:
		_conversations.add_child(SeNotice.new("No conversation is called that.",
				services.editor.icon(&"Search")))


func _matches(talk: SeCatalogStory.Talk, query: String) -> bool:
	if query.is_empty() or talk.title.to_lower().contains(query):
		return true
	for section: String in talk.sections:
		if WorkspaceNames.words(section).to_lower().contains(query):
			return true
	return false


# A conversation's own row: choose it, and show its sections; again hides them.
func _choose_talk(id: StringName) -> void:
	var current: bool = services.workspace.conversation == id \
			and services.workspace.section == &"start"
	var again: bool = current and _open_talks.has(id)
	_choose_section(id, &"start")
	if again:
		_open_talks.erase(id)
	else:
		_open_talks[id] = true
	_on_lists_changed()


func _choose_section(id: StringName, section: StringName) -> void:
	_focus = Focus.CONVERSATION
	services.workspace.set_conversation(id, section)
	mark_stale()


# ---- problems ---------------------------------------------------------------

func _fill_problems() -> void:
	_clear(_problem_rows)
	var problems: SeProblems = services.problems
	var errors: Array[StoryReport.Finding] = []
	var notes: Array[StoryReport.Finding] = []
	for finding: StoryReport.Finding in problems.findings:
		(errors if finding.is_error() else notes).append(finding)
	_problem_state.text = problem_summary(problems, Time.get_unix_time_from_system())
	_problem_state.theme_type_variation = &"SeSmall"
	if not problems.is_checking() and problems.state == SeProblems.State.CHECKED:
		_problem_state.theme_type_variation = &"SeOk" if errors.is_empty() else &"SeBad"
	if problems.state == SeProblems.State.FAILED and not problems.is_checking():
		_problem_rows.add_child(SeNotice.new(problems.failure,
				services.editor.icon(&"StatusWarning"),
				SeCommandButton.new(services.commands, CHECK_COMMAND, services.editor)))
	for finding: StoryReport.Finding in errors:
		_problem_rows.add_child(_problem_row(finding))
	if notes.is_empty():
		return
	var toggle: SeListRow = SeListRow.new("%s worth a look" % _count(notes.size(), "thing"), "",
			services.editor.icon(_fold_icon(_notes_open)))
	toggle.one_click = true
	toggle.activated.connect(func() -> void:
			_notes_open = not _notes_open
			mark_stale())
	_problem_rows.add_child(toggle)
	if _notes_open:
		for finding: StoryReport.Finding in notes:
			_problem_rows.add_child(SeIndent.wrap(_problem_row(finding)))


func _problem_row(finding: StoryReport.Finding) -> SeMessageRow:
	if not _said.has(finding):
		_said[finding] = ProblemWords.describe(finding)
	var said: ProblemWords.Said = _said[finding]
	var row: SeMessageRow = SeMessageRow.new(said.sentence, said.where, services.editor.icon(
			&"StatusError" if finding.is_error() else &"StatusWarning"))
	row.set_hint("%s\n%s\n%s" % [said.sentence, finding.message, finding.place])
	row.activated.connect(services.open_problem.bind(said))
	return row


## The one line that says how the story check stands, as of [param now].
static func problem_summary(problems: SeProblems, now: float) -> String:
	if problems.is_checking():
		return "Checking the story…"
	if problems.state == SeProblems.State.NEVER:
		return "Not checked yet."
	if problems.state == SeProblems.State.FAILED:
		return "The story couldn't be checked."
	var errors: int = problems.error_count()
	var when: String = ago(now - problems.checked_at)
	if errors == 0:
		return "✓ Nothing leads nowhere · checked %s" % when
	return "%s · checked %s" % [_count(errors, "problem"), when]


## [param title] as it reads under the chapter [param chapter], without saying
## the chapter again: "Home: the stew" under Home is "The stew".
static func title_under(title: String, chapter: String) -> String:
	var lead: String = chapter + ": "
	if not title.begins_with(lead) or title.length() == lead.length():
		return title
	var rest: String = title.substr(lead.length())
	return rest[0].to_upper() + rest.substr(1)


## [param seconds] ago in words.
static func ago(seconds: float) -> String:
	if seconds < 60.0:
		return "just now"
	if seconds < 3600.0:
		return "%d min ago" % floori(seconds / 60.0)
	if seconds < 86400.0:
		return "%d h ago" % floori(seconds / 3600.0)
	return "%s ago" % _count(floori(seconds / 86400.0), "day")


# ---- the card ---------------------------------------------------------------

func _fill_card() -> void:
	var focus: Focus = _focus
	if focus == Focus.MOMENT and _current_moment() == null \
			or focus == Focus.CONVERSATION and _current_talk() == null:
		focus = Focus.NONE
	if focus == Focus.NONE:
		if _current_moment() != null:
			focus = Focus.MOMENT
		elif _current_talk() != null:
			focus = Focus.CONVERSATION
	_card.visible = focus != Focus.NONE
	_hint.visible = not _card.visible
	if focus == Focus.MOMENT:
		_fill_moment_card(_current_moment())
	elif focus == Focus.CONVERSATION:
		_fill_talk_card(_current_talk())


func _fill_moment_card(moment: SeCatalogStory.Moment) -> void:
	var details: PackedStringArray = PackedStringArray()
	if not moment.note.is_empty():
		details.append(moment.note)
	var where: PackedStringArray = PackedStringArray()
	if not moment.scene.is_empty():
		where.append("In [b]%s[/b]" % SeCatalogPlaces.of(services.catalog).name_of(moment.scene))
	if moment.spawn != &"":
		where.append("from [b]%s[/b]" % WorkspaceNames.words(String(moment.spawn)))
	if not where.is_empty():
		details.append(", ".join(where))
	var run: PackedStringArray = _split_run(moment.run)
	if not run[0].is_empty():
		var talk: String = WorkspaceNames.words(run[0])
		details.append("Runs [b]%s[/b]%s" % [talk,
				"" if run[1] == "start" else " › %s" % WorkspaceNames.words(run[1])])
	if moment.quest != &"":
		details.append("Quest [b]%s[/b]%s" % [WorkspaceNames.words(String(moment.quest)),
				"" if moment.stage == &""
				else ", at %s" % WorkspaceNames.words(String(moment.stage))])
	_card.set_content("Moment · %s" % moment.kind_name(), moment.title, "\n".join(details))
	var others: Array[Button] = [
		_command_button(OPEN_LOCATION_COMMAND),
		_command_button(OPEN_CONVERSATION_COMMAND),
		_command_button(TIMELINES_COMMAND),
	]
	_card.set_actions(_command_button(PLAY_COMMAND, true), others)


func _fill_talk_card(talk: SeCatalogStory.Talk) -> void:
	var section: StringName = services.workspace.section
	var kicker: String = "Conversation"
	var title: String = talk.title
	var details: PackedStringArray = PackedStringArray()
	if section != &"start" and section != &"":
		kicker = "Section"
		title = WorkspaceNames.words(String(section))
		details.append("In [b]%s[/b]" % talk.title)
	elif talk.remarks:
		details.append("Things said in passing")
	else:
		details.append(_count(talk.sections.size(), "section"))
	var used: PackedStringArray = PackedStringArray()
	for moment: SeCatalogStory.Moment in SeCatalogStory.of(services.catalog) \
			.moments_running(talk.id):
		used.append("[b]%s[/b]" % moment.title)
	if not used.is_empty():
		details.append("Played by %s" % ", ".join(used))
	_card.set_content(kicker, title, "\n".join(details))
	_card.set_actions(_command_button(OPEN_CONVERSATION_COMMAND, true))


func _command_button(id: StringName, primary: bool = false) -> SeCommandButton:
	return SeCommandButton.new(services.commands, id, services.editor, primary)


func _mark_selection() -> void:
	var moment: StringName = services.workspace.moment
	for id: StringName in _moment_rows:
		_moment_rows[id].selected = _focus != Focus.CONVERSATION and id == moment
	var talk: StringName = services.workspace.conversation
	var section: StringName = services.workspace.section
	var talk_chosen: bool = _focus != Focus.MOMENT
	for id: StringName in _talk_rows:
		_talk_rows[id].selected = talk_chosen and id == talk and section == &"start"
	for key: StringName in _section_rows:
		_section_rows[key].selected = talk_chosen \
				and key == StringName("%s/%s" % [talk, section]) and section != &"start"


# ---- a new moment -----------------------------------------------------------

# The form takes the card's place while a moment is being made.
func _fill_new_moment() -> void:
	_form.visible = _making
	if _making:
		_card.visible = false
		_hint.visible = false
		_form.refresh()
	_made_notice.visible = _made != null and not _making
	if _made_notice.visible:
		_made_notice.set_content(
				"Made “%s”, under %s. Rename it in the Inspector." % [_made.title, _made.chapter],
				services.editor.icon(&"StatusSuccess"),
				SeCommandButton.new(services.commands, UNDO_COMMAND, services.editor))


# What's being looked at and worked on fills in as much as it can.
func _context_draft() -> SeMomentMaker.Draft:
	var draft: SeMomentMaker.Draft = SeMomentMaker.Draft.new()
	var moment: SeCatalogStory.Moment = _current_moment()
	for place: SeCatalogPlaces.Location in SeCatalogPlaces.of(services.catalog).locations():
		if place.path == services.workspace.location:
			draft.location = place.path
	if draft.location.is_empty() and moment != null:
		draft.location = moment.scene
	if moment != null:
		draft.story_from = moment.id
		if moment.scene == draft.location:
			draft.spawn = moment.spawn
			draft.run = moment.run
			draft.quest = moment.quest
			draft.stage = moment.stage
	var selected: WorkspaceThing = services.workspace.selection
	if selected != null and selected.kind == WorkspaceThing.MARK \
			and draft.location == services.workspace.location:
		draft.spawn = StringName(selected.node_path.get_file())
	var talk: SeCatalogStory.Talk = _current_talk()
	if _focus == Focus.CONVERSATION and talk != null and not talk.remarks:
		var section: StringName = services.workspace.section
		draft.run = String(talk.id) if section == &"start" or section == &"" \
				else "%s.%s" % [talk.id, section]
	return draft


func _start_new_moment() -> void:
	services.show_area(&"story")
	if not is_built():
		return
	_making = true
	_made = null
	_form.start(_context_draft())
	services.commands.refresh()
	mark_stale()
	_reveal_top.call_deferred()


func _cancel_new_moment() -> void:
	_making = false
	services.commands.refresh()
	mark_stale()


func _make_moment() -> void:
	var made: SeMomentMaker.Made = _maker.make(_form.draft)
	if made == null:
		services.say("The moment couldn't be written.", true)
		return
	_making = false
	_before_made = services.workspace.moment
	_made = made
	services.editor.record_undoable("Salt & Ember: new moment", _maker, &"write", &"unwrite",
			[made.path, made.text])
	_choose_moment(made.id)
	services.editor.edit_resource(made.path)
	services.commands.refresh()
	services.say("Made “%s”." % made.title)


func _undo_new_moment() -> void:
	var made: SeMomentMaker.Made = _made
	if made == null:
		return
	if _maker.unwrite(made.path, made.text):
		services.say("Removed “%s”. It's in the recycle bin." % made.title)
	else:
		services.say("“%s” has changed since it was made, so it was left." % made.title, true)
	_made = null
	services.commands.refresh()
	mark_stale()


func _on_moment_file_changed(path: String) -> void:
	services.editor.file_changed(path)
	services.catalog.clear()
	# Undone, by the button or by Ctrl+Z: back to what was chosen before.
	if _made != null and not FileAccess.file_exists(_made.path):
		if services.workspace.moment == _made.id:
			services.workspace.set_moment(_before_made)
		_made = null
		services.commands.refresh()
	mark_stale()


func _reveal_top() -> void:
	var parent: Node = get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	var scroll: ScrollContainer = parent as ScrollContainer
	if scroll != null:
		scroll.scroll_vertical = int(position.y)


# ---- what's chosen ----------------------------------------------------------

func _current_moment() -> SeCatalogStory.Moment:
	return SeCatalogStory.of(services.catalog).moment(services.workspace.moment)


func _current_talk() -> SeCatalogStory.Talk:
	return SeCatalogStory.of(services.catalog).conversation(services.workspace.conversation)


# The conversation and section Open conversation means: the chosen one, or the
# one the chosen moment runs. ["", ""] for none.
func _wanted_conversation() -> PackedStringArray:
	var moment: SeCatalogStory.Moment = _current_moment()
	if _focus != Focus.CONVERSATION and moment != null:
		return _split_run(moment.run)
	var talk: SeCatalogStory.Talk = _current_talk()
	if talk != null:
		return PackedStringArray([String(talk.id), String(services.workspace.section)])
	return PackedStringArray(["", ""])


static func _split_run(run: String) -> PackedStringArray:
	var parts: PackedStringArray = run.split(".", false, 1)
	if parts.is_empty():
		return PackedStringArray(["", ""])
	return PackedStringArray([parts[0], parts[1] if parts.size() > 1 else "start"])


func _on_moment_changed(moment: StringName) -> void:
	if moment != &"":
		_focus = Focus.MOMENT


func _on_conversation_changed(conversation: StringName, _section: StringName) -> void:
	if conversation == &"":
		return
	_focus = Focus.CONVERSATION
	if not _open_talks.has(conversation):
		_open_talks[conversation] = true
		_on_lists_changed()


func _on_problems_changed() -> void:
	_said.clear()
	mark_stale()


func _on_lists_changed() -> void:
	_lists_stale = true


# ---- doing things -----------------------------------------------------------

func _play_moment(id: StringName) -> void:
	_choose_moment(id)
	_play_current()


func _play_current() -> void:
	var moment: SeCatalogStory.Moment = _current_moment()
	if moment == null:
		return
	if services.commands.find(PLAY_AREA_COMMAND) != null:
		services.commands.run(PLAY_AREA_COMMAND)
		return
	if moment.scene.is_empty():
		services.say("This moment names no location to play.", true)
		return
	# Without the Play area: leave the game its note and start it ourselves.
	if LaunchRequest.make(moment.id).write() != OK:
		services.say("The game couldn't be told where to start.", true)
		return
	services.editor.play_scene(moment.scene)
	services.say("Playing %s." % moment.title)


func _open_moment_location(id: StringName) -> void:
	_choose_moment(id)
	_open_current_location()


func _open_current_location() -> void:
	var moment: SeCatalogStory.Moment = _current_moment()
	if moment == null or moment.scene.is_empty():
		return
	var select: String = ""
	if moment.spawn != &"":
		var wanted: String = String(moment.spawn).to_snake_case()
		for mark: WorkspaceThing in SeCatalogDirect.of(services.catalog).marks(moment.scene):
			if mark.id == wanted:
				select = mark.node_path
	services.open_location(moment.scene, select)


func _open_current_conversation() -> void:
	var wanted: PackedStringArray = _wanted_conversation()
	if not wanted[0].is_empty():
		services.open_conversation(StringName(wanted[0]), StringName(wanted[1]))


func _show_timelines() -> void:
	var moment: SeCatalogStory.Moment = _current_moment()
	if moment == null or moment.scene.is_empty():
		return
	var moves: Array[SeCatalogDirect.Move] = SeCatalogDirect.of(services.catalog) \
			.moves(moment.scene)
	if moves.is_empty():
		services.say("%s has no moves to show on a timeline."
				% SeCatalogPlaces.of(services.catalog).name_of(moment.scene))
		return
	var used: PackedStringArray = moves_used(moment.run)
	var chosen: SeCatalogDirect.Move = moves[0]
	for name: String in used:
		for move: SeCatalogDirect.Move in moves:
			if String(move.id) == name:
				chosen = move
				break
		if String(chosen.id) == name:
			break
	services.show_timeline(moment.scene, chosen.player_path, chosen.id, chosen.title)


## The moves the conversation [param run] ("file" or "file.section") plays, in
## the order written.
static func moves_used(run: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var id: String = _split_run(run)[0]
	var path: String = "%s/%s.dlg" % [ProblemWords.DIALOGUE, id]
	if id.is_empty() or not FileAccess.file_exists(path):
		return found
	var tree: DialogueTree = DialogueScript.parse(FileAccess.get_file_as_string(path),
			StringName(id), DialogueLibrary.is_remarks(StringName(id)))
	for step: DialogueStep in tree.steps:
		if step.kind == DialogueStep.Kind.CUE and CLIP_CUES.has(step.cue) \
				and not step.args.is_empty() and not found.has(step.args[0]):
			found.append(step.args[0])
	return found


func _show_conversations() -> void:
	services.show_area(&"story")
	_reveal.call_deferred(false)


func _show_problems() -> void:
	services.show_area(&"story")
	_reveal.call_deferred(true)


# Scrolls to the problems, or to the conversation search with it ready to type.
func _reveal(problems: bool) -> void:
	if not is_built() or not is_inside_tree():
		return
	var target: Control = _problems_title if problems else _search
	var parent: Node = get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	var scroll: ScrollContainer = parent as ScrollContainer
	if scroll != null:
		scroll.scroll_vertical = int(position.y + target.position.y)
	if not problems:
		_search.grab_focus()


# ---- small helpers ----------------------------------------------------------

static func _count(number: int, word: String) -> String:
	return "%d %s%s" % [number, word, "" if number == 1 else "s"]


static func _fold_icon(open: bool) -> StringName:
	return &"GuiTreeArrowDown" if open else &"GuiTreeArrowRight"


static func _kind_icon(kind: BeatPreset.Kind) -> StringName:
	match kind:
		BeatPreset.Kind.CUTSCENE:
			return &"AnimationPlayer"
		BeatPreset.Kind.CONVERSATION:
			return &"RichTextLabel"
		BeatPreset.Kind.QUEST:
			return &"CheckBox"
	return &"CharacterBody3D"


static func _clear(list: Node) -> void:
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()
