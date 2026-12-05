@tool
class_name SeStudioArea
extends SeArea
## Studio (#350): what isn't in a checkpoint yet, the backup and updates
## waiting, with a button to make a checkpoint and one to get updates. Every
## action goes through [SeStudio], which only ever runs the studio command.

const ORDER: int = 70
const TITLE: String = "Studio"
const ICON: String = "Save"

const SAVE_COMMAND: StringName = &"studio.save_checkpoint"
const UPDATE_COMMAND: StringName = &"studio.update"
const UPDATE_NOW_COMMAND: StringName = &"studio.update_now"
const NOT_NOW_COMMAND: StringName = &"studio.not_now"
const LOOK_COMMAND: StringName = &"studio.look"
const GUIDE_COMMAND: StringName = &"studio.guide"
const GUIDE: String = "res://docs/working-in-the-editor.md"
## The most update titles, and changed names in a suggested message, written out.
const TITLES_SHOWN: int = 5
const NAMES_SUGGESTED: int = 2

var _cannot: SeNotice
var _body: VBoxContainer
var _trouble: VBoxContainer
var _unsaved: SeFact
var _last: SeFact
var _backup: SeFact
var _art: SeFact
var _message: SeTextField
var _result: SeFact
var _waiting: SeFact
var _confirm: SeBanner
var _under_way: SeFact
var _last_update: SeFact
var _confirming: bool = false
# The checkpoint whose message has already been cleared from the field.
var _cleared_for: StudioStatus.Checkpoint = null


func setup(shared: SeServices) -> void:
	super(shared)
	services.studio.changed.connect(mark_stale)
	services.saved_state_checked.connect(mark_stale)


func register_commands(commands: SeCommands) -> void:
	var studio: SeStudio = services.studio
	commands.add(SeCommand.new(SeStudio.CHECKPOINT_COMMAND, "Checkpoint…", _go_to_checkpoint)
			.with_icon(&"Save").with_tooltip("save everything you've made so far, to come back to")
			.when(studio.can_checkpoint))
	commands.add(SeCommand.new(SAVE_COMMAND, "Save checkpoint", _save_checkpoint)
			.with_icon(&"Save").with_tooltip("save all, then make a checkpoint with this message")
			.when(studio.can_checkpoint))
	commands.add(SeCommand.new(UPDATE_COMMAND, "Get updates…", _ask_to_update)
			.with_icon(&"Reload").with_tooltip("bring in the game as it is now")
			.when(studio.can_update))
	commands.add(SeCommand.new(UPDATE_NOW_COMMAND, "Update and reopen", _update)
			.with_tooltip("save everything, close Godot, update and open it again")
			.when(_can_update_now))
	commands.add(SeCommand.new(NOT_NOW_COMMAND, "Not now", _not_now))
	commands.add(SeCommand.new(LOOK_COMMAND, "Look again", _look)
			.with_icon(&"Search").with_tooltip("ask what has changed and what is waiting")
			.when(_can_look))
	commands.add(SeCommand.new(GUIDE_COMMAND, "Open the guide", _open_guide)
			.with_icon(&"Help").with_tooltip("how your Studio workspace works"))


## A checkpoint message from what has changed: [param names] in plain words.
static func suggested_message(names: PackedStringArray) -> String:
	if names.is_empty():
		return "A mark to come back to"
	var shown: PackedStringArray = names.slice(0, NAMES_SUGGESTED)
	var more: int = names.size() - shown.size()
	if more > 0:
		return "Changed %s and %d more" % [", ".join(shown), more]
	return "Changed %s" % " and ".join(shown)


func _build() -> void:
	_cannot = SeNotice.new(services.studio.why_not(), services.editor.icon(&"Info"),
			SeCommandButton.new(services.commands, GUIDE_COMMAND, services.editor))
	add_child(_cannot)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	add_child(_body)
	_trouble = VBoxContainer.new()
	_body.add_child(_trouble)
	_under_way = _fact()
	_last_update = _fact()
	_body.add_child(SeSectionHeader.new("Checkpoint"))
	_unsaved = _fact()
	_last = _fact()
	_backup = _fact()
	_art = _fact()
	_message = SeTextField.new("What this checkpoint is")
	_message.text_submitted.connect(
			func(_words: String) -> void: services.commands.run(SAVE_COMMAND))
	_body.add_child(_message)
	_body.add_child(SeCommandButton.new(services.commands, SAVE_COMMAND, services.editor, true))
	_result = _fact()
	_body.add_child(SeSectionHeader.new("Updates"))
	_waiting = _fact()
	var buttons: HFlowContainer = HFlowContainer.new()
	buttons.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	buttons.add_child(SeCommandButton.new(services.commands, UPDATE_COMMAND, services.editor))
	buttons.add_child(SeCommandButton.new(services.commands, LOOK_COMMAND, services.editor))
	_body.add_child(buttons)
	var choices: Array[Button] = [
		SeCommandButton.new(services.commands, UPDATE_NOW_COMMAND, services.editor, true),
		SeCommandButton.new(services.commands, NOT_NOW_COMMAND, services.editor),
	]
	_confirm = SeBanner.new("Godot will save everything, close, update in a window of its own "
			+ "and open again. Keep that window open until it does.", choices)
	_body.add_child(_confirm)


func _refresh() -> void:
	var studio: SeStudio = services.studio
	var why: String = studio.why_not()
	_cannot.visible = not why.is_empty()
	_body.visible = why.is_empty()
	if not why.is_empty():
		return
	studio.refresh_if_old()
	studio.look_if_old()
	_fill_trouble()
	_fill_checkpoint()
	_fill_updates()


func _fact() -> SeFact:
	var fact: SeFact = SeFact.new()
	_body.add_child(fact)
	return fact


func _fill_trouble() -> void:
	for child: Node in _trouble.get_children():
		_trouble.remove_child(child)
		child.queue_free()
	var studio: SeStudio = services.studio
	if not studio.status_problem.is_empty():
		_say_trouble("studio couldn't say how things stand.", studio.status_problem)
	if studio.busy_elsewhere:
		_say_trouble("Another studio command is running, in a terminal or an update window.",
				"Press Look again when it has finished.", SeFact.Tone.NOTICE)
	var status: StudioStatus = studio.status
	if status == null:
		_trouble.visible = _trouble.get_child_count() > 0
		return
	if status.interrupted_update:
		_say_trouble("An update was interrupted before it had been checked.",
				"Press Get updates to put things right. Until then nothing else saves.")
	if status.interrupted_go_back:
		_say_trouble("Going back to a checkpoint was interrupted partway.",
				"Close Godot, then run  .\\studio go-back %d  in your Studio folder."
				% maxi(status.go_back_number, 1))
	if status.git_unfinished:
		_say_trouble("A Git merge was left half done here.", "Ask Claude.")
	if not status.on_studio_branch:
		_say_trouble("The workspace isn't on its studio branch.", "Ask Claude.")
	_trouble.visible = _trouble.get_child_count() > 0


func _say_trouble(text: String, more: String, tone: SeFact.Tone = SeFact.Tone.BAD) -> void:
	var fact: SeFact = SeFact.new()
	_trouble.add_child(fact)
	fact.set_content(text, services.editor.icon(&"StatusWarning"), more, tone)


func _fill_checkpoint() -> void:
	var studio: SeStudio = services.studio
	var status: StudioStatus = studio.status
	var unsaved: PackedStringArray = services.save_first.waiting()
	if unsaved.is_empty():
		_unsaved.set_content("Everything is saved.", services.editor.icon(&"StatusSuccess"))
	else:
		_unsaved.set_content("Not saved yet: %s." % ", ".join(unsaved),
				services.editor.icon(&"StatusWarning"), "A checkpoint saves it all first.",
				SeFact.Tone.NOTICE)
	_last.visible = true
	_backup.visible = status != null
	_art.visible = status != null and (status.art_changes > 0 or status.art_unpushed)
	if status == null:
		_last.visible = studio.status_problem.is_empty()
		_last.set_content("Looking at your checkpoints…", services.editor.icon(&"Reload"))
	else:
		_fill_last(status)
		_fill_backup(status)
		_fill_art(status)
	_fill_result()
	_message.suggest(suggested_message(_changed_names()))


func _fill_last(status: StudioStatus) -> void:
	if status.checkpoint_time <= 0:
		_last.set_content("No checkpoint yet.", services.editor.icon(&"Time"))
		return
	var since: String = "Nothing has changed since."
	if status.changed > 0:
		since = "%d file%s changed since." % [status.changed, "" if status.changed == 1 else "s"]
	var ago: String = SeStoryArea.ago(services.studio.now() - status.checkpoint_time)
	_last.set_content("Last checkpoint: “%s”" % status.checkpoint_message,
			services.editor.icon(&"Time"), "%s (%s). %s" % [status.checkpoint_when, ago, since])


func _fill_backup(status: StudioStatus) -> void:
	if not status.has_backup:
		_backup.set_content("Nothing is backed up yet.", services.editor.icon(&"StatusWarning"),
				"The next checkpoint backs up too.", SeFact.Tone.NOTICE)
	elif status.not_backed_up > 0:
		_backup.set_content("%d checkpoint%s not backed up yet." % [status.not_backed_up,
				" is" if status.not_backed_up == 1 else "s are"],
				services.editor.icon(&"StatusWarning"), "The next checkpoint tries again.",
				SeFact.Tone.NOTICE)
	else:
		_backup.set_content("The backup has every checkpoint.",
				services.editor.icon(&"StatusSuccess"))


func _fill_art(status: StudioStatus) -> void:
	if status.art_changes > 0:
		_art.set_content("%d art file%s not in the art backup." % [status.art_changes,
				" is" if status.art_changes == 1 else "s are"],
				services.editor.icon(&"StatusWarning"), "Ask Claude to back up the art.",
				SeFact.Tone.NOTICE)
	elif status.art_unpushed:
		_art.set_content("Some art isn't on GitHub yet.", services.editor.icon(&"StatusWarning"),
				"Ask Claude to back up the art.", SeFact.Tone.NOTICE)


# What the last checkpoint made here said, in the command's own words.
func _fill_result() -> void:
	var studio: SeStudio = services.studio
	var said: StudioStatus.Checkpoint = studio.last_checkpoint
	_result.visible = studio.is_checkpointing() or said != null
	if studio.is_checkpointing():
		_result.set_content("Saving a checkpoint…", services.editor.icon(&"Reload"))
		return
	if said == null:
		return
	var lines: PackedStringArray = PackedStringArray()
	for line: String in said.text:
		if not (said.saved() and line.begins_with("Checkpoint saved:")):
			lines.append(line)
	var words: String = "\n".join(lines)
	if said.saved():
		_result.set_content("Checkpoint saved: “%s”" % said.message,
				services.editor.icon(&"StatusSuccess"), words, SeFact.Tone.GOOD)
		if _cleared_for != said:
			_cleared_for = said
			_message.forget()
	else:
		_result.set_content("No checkpoint was made.", services.editor.icon(&"StatusError"),
				words, SeFact.Tone.BAD)


func _fill_updates() -> void:
	var studio: SeStudio = services.studio
	_fill_waiting()
	_confirm.visible = _confirming and studio.can_update()
	_under_way.visible = studio.is_updating()
	if studio.is_updating():
		_under_way.set_content(studio.update_note, services.editor.icon(&"Reload"))
	var report: StudioStatus.UpdateReport = studio.last_update
	_last_update.visible = report != null
	if report != null:
		var good: bool = SeStudio.GOOD_RESULTS.has(report.result)
		_last_update.set_content(report.summary,
				services.editor.icon(&"StatusSuccess" if good else &"StatusWarning"),
				"The last update, %s." % report.when,
				SeFact.Tone.GOOD if good else SeFact.Tone.NOTICE)


func _fill_waiting() -> void:
	var studio: SeStudio = services.studio
	var updates: StudioStatus.Updates = studio.updates
	if studio.is_looking():
		_waiting.set_content("Asking whether updates are waiting…",
				services.editor.icon(&"Reload"))
	elif not studio.updates_problem.is_empty():
		_waiting.set_content("studio couldn't look for updates.",
				services.editor.icon(&"StatusWarning"), studio.updates_problem, SeFact.Tone.BAD)
	elif updates == null:
		_waiting.set_content("Not looked yet.", services.editor.icon(&"Info"))
	elif not updates.checked:
		_waiting.set_content("Couldn't ask GitHub about updates.",
				services.editor.icon(&"StatusWarning"), "Look again when you're online.",
				SeFact.Tone.NOTICE)
	elif updates.waiting == 0 and not updates.art_waiting:
		_waiting.set_content("You're up to date.", services.editor.icon(&"StatusSuccess"))
	else:
		var titles: PackedStringArray = updates.changes.slice(0, TITLES_SHOWN)
		if updates.changes.size() > titles.size():
			titles.append("…")
		if updates.art_waiting:
			titles.append("New art is waiting too.")
		var heading: String = "New art is waiting."
		if updates.waiting > 0:
			heading = "%d update%s waiting." % [updates.waiting,
					" is" if updates.waiting == 1 else "s are"]
		_waiting.set_content(heading, services.editor.icon(&"MoveDown"), "\n".join(titles),
				SeFact.Tone.NOTICE)


# What has changed since the last checkpoint, saved or not, in plain words.
func _changed_names() -> PackedStringArray:
	var names: Array[String] = []
	var status: StudioStatus = services.studio.status
	if status != null:
		for entry: String in status.files:
			var path: String = entry.substr(entry.find(" ") + 1)
			# These follow the file they belong to.
			if path.ends_with(".import") or path.ends_with(".uid"):
				continue
			_add_name(names, _name_of("res://" + path))
	for unsaved: String in services.save_first.waiting():
		_add_name(names, unsaved.trim_suffix(" (the scene)"))
	return PackedStringArray(names)


func _name_of(path: String) -> String:
	if path.ends_with(".tscn"):
		return SeCatalogPlaces.of(services.catalog).name_of(path)
	var file: String = path.get_file().get_basename()
	var story: SeCatalogStory = SeCatalogStory.of(services.catalog)
	if path.ends_with(".dlg"):
		var talk: SeCatalogStory.Talk = story.conversation(StringName(file))
		if talk != null:
			return talk.title
	if path.begins_with("res://data/beats/"):
		var moment: SeCatalogStory.Moment = story.moment(StringName(file))
		if moment != null:
			return moment.title
	return WorkspaceNames.words(file)


static func _add_name(names: Array[String], name_said: String) -> void:
	if not name_said.is_empty() and not names.has(name_said):
		names.append(name_said)


func _go_to_checkpoint() -> void:
	services.show_area(&"studio")
	_focus_message.call_deferred()


func _focus_message() -> void:
	if _message != null and _message.is_visible_in_tree():
		_message.grab_focus()
		_message.select_all()


func _save_checkpoint() -> void:
	# From a key or the footer before the area was ever shown: show it first, so
	# the message that goes with the checkpoint is one the user has seen.
	if _message == null:
		_go_to_checkpoint()
		return
	services.studio.checkpoint(_message.text)


func _ask_to_update() -> void:
	services.show_area(&"studio")
	_set_confirming(true)
	_reveal_confirm()


# The panel scrolls, and the question can be below what is on screen. It is
# brought up once the panel has laid itself out again.
func _reveal_confirm() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var above: Node = get_parent()
	while above != null and not above is ScrollContainer:
		above = above.get_parent()
	if above != null and _confirm != null and _confirm.is_visible_in_tree():
		(above as ScrollContainer).ensure_control_visible(_confirm)


func _can_update_now() -> bool:
	return _confirming and services.studio.can_update()


func _update() -> void:
	_set_confirming(false)
	services.studio.update(OS.get_process_id(), OS.get_executable_path())


func _not_now() -> void:
	_set_confirming(false)


func _set_confirming(confirming: bool) -> void:
	_confirming = confirming
	services.commands.refresh()
	mark_stale()


func _can_look() -> bool:
	return services.studio.available() and not services.studio.is_looking()


func _look() -> void:
	services.studio.refresh()
	services.studio.look_for_updates()


func _open_guide() -> void:
	if services.editor.open_text_file(GUIDE):
		services.say("Opened the guide in Notepad. Look for “Your workspace”.")
