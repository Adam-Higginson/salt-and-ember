@tool
class_name SeAudioForm
extends PanelContainer
## The form for a new music track or sound: a recording, a name and how it
## plays. It only gathers; [SeAudioFiles] makes the file.

## The user wants to choose the recording.
signal recording_wanted
## The user wants to hear it as it is set.
signal listen_wanted
signal create_wanted
signal cancelled

## Whether it makes music (else a sound).
var music: bool = true
var recording: String = ""

var _heading: SeSectionHeader
var _file: Button
var _name: LineEdit
var _loud: SeChoice
var _loop: CheckBox
var _duck: CheckBox
var _problem: Label
var _create: Button
var _titles: VBoxContainer
# The name we put in, so a name the user typed isn't replaced.
var _suggested: String = ""


func _init(editor: SeEditor) -> void:
	theme_type_variation = &"SeNotice"
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_S))
	add_child(lines)
	_titles = VBoxContainer.new()
	lines.add_child(_titles)
	_file = _button("Choose a sound file…", editor.icon(&"AudioStreamPlayer"), &"SeButton")
	_file.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_file.clip_text = true
	_file.pressed.connect(func() -> void: recording_wanted.emit())
	lines.add_child(SeField.new("Sound file", _file))
	_name = LineEdit.new()
	_name.placeholder_text = "What to call it"
	_name.text_changed.connect(func(_text: String) -> void: _check())
	lines.add_child(SeField.new("Name", _name))
	_loud = SeChoice.new()
	_loud.set_choices(SeAudioFiles.LOUDNESS_WORDS)
	lines.add_child(SeField.new("Loudness", _loud))
	_loop = CheckBox.new()
	_loop.text = "Goes round until something else is asked for"
	_loop.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_loop)
	_duck = CheckBox.new()
	_duck.text = "Quieter while people talk"
	_duck.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_duck)
	_problem = Label.new()
	_problem.theme_type_variation = &"SeBad"
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_problem)
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	lines.add_child(row)
	_create = _button("Create", null, &"SePrimary")
	_create.pressed.connect(func() -> void: create_wanted.emit())
	row.add_child(_create)
	var listen: Button = _button("Listen", editor.icon(&"Play"), &"SeButton")
	listen.pressed.connect(func() -> void: listen_wanted.emit())
	row.add_child(listen)
	var cancel: Button = _button("Cancel", null, &"SeButton")
	cancel.pressed.connect(func() -> void: cancelled.emit())
	row.add_child(cancel)


## Starts a fresh form, for a track or a sound, from [param file] if given.
func start(for_music: bool, file: String = "") -> void:
	music = for_music
	for child: Node in _titles.get_children():
		_titles.remove_child(child)
		child.queue_free()
	_heading = SeSectionHeader.new("New music track" if music else "New sound")
	_titles.add_child(_heading)
	_loop.visible = music
	_loop.button_pressed = true
	_duck.visible = music
	_duck.button_pressed = false
	_loud.select(0)
	_name.text = ""
	_suggested = ""
	_create.text = "Create the track" if music else "Create the sound"
	recording = ""
	_file.text = "Choose a sound file…"
	_file.tooltip_text = ""
	if not file.is_empty():
		set_recording(file)
	_check()


func set_recording(path: String) -> void:
	recording = path
	var words: String = WorkspaceNames.words(path.get_file().get_basename())
	_file.text = words
	_file.tooltip_text = path
	if _name.text.is_empty() or _name.text == _suggested:
		_suggested = words
		_name.text = words
	_check()


func title() -> String:
	return _name.text.strip_edges()


func set_title(text: String) -> void:
	_name.text = text
	_check()


func loops() -> bool:
	return _loop.button_pressed


func ducks() -> bool:
	return _duck.button_pressed


func volume_db() -> float:
	return SeAudioFiles.LOUDNESS_DB[maxi(_loud.chosen(), 0)]


## Says why it couldn't be made.
func show_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = not text.is_empty()


func se_report() -> Dictionary:
	return {
		"kind": "form", "title": "New music track" if music else "New sound",
		"file": recording, "name": _name.text, "loudness": _loud.chosen_words(),
		"problem": _problem.text if _problem.visible else "", "can_create": not _create.disabled,
	}


func _check() -> void:
	var why: String = SeAudioFiles.problem(title(), recording)
	_create.disabled = not why.is_empty()
	show_problem("")
	_create.tooltip_text = why


func _button(text: String, icon: Texture2D, variation: StringName) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.icon = icon
	button.theme_type_variation = variation
	return button
