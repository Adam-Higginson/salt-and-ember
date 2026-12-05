@tool
class_name SeAudioUseBlock
extends VBoxContainer
## "Use it": which conversation and line a cue goes before, how the music comes
## in or goes out, and the same for a timeline. Starting music and stopping it
## sit side by side: silence is a choice too.

signal conversation_wanted
signal line_wanted
signal timeline_wanted

## How narrow a choice of fade may get before its button goes underneath.
const WAY_WIDTH: int = 150

var _conversation: Button
var _line: Button
var _hint: Label
var _start_row: HFlowContainer
var _way: SeChoice
var _add_music: SeCommandButton
var _add_sound: SeCommandButton
var _stop_way: SeChoice
var _stop: SeCommandButton
var _timeline_box: VBoxContainer
var _timeline: Button
var _timeline_add_row: HFlowContainer
var _timeline_way: SeChoice
var _timeline_stop_way: SeChoice
var _result: SeBanner
var _timeline_result: SeBanner


func _init(commands: SeCommands, editor: SeEditor, ids: Dictionary[String, StringName]) -> void:
	add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS + 2))
	add_child(SeSectionHeader.new("Use it in a conversation"))
	_conversation = _chip()
	_conversation.pressed.connect(func() -> void: conversation_wanted.emit())
	add_child(SeField.new("Conversation", _conversation))
	_line = _chip()
	_line.pressed.connect(func() -> void: line_wanted.emit())
	add_child(SeField.new("Just before", _line))
	_hint = Label.new()
	_hint.theme_type_variation = &"SeSmall"
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)
	_start_row = _row()
	_way = _ways(WorkspaceAudioCues.music_ways())
	_start_row.add_child(_way)
	_add_music = SeCommandButton.new(commands, ids["add_music"], editor, true)
	_start_row.add_child(_add_music)
	_add_sound = SeCommandButton.new(commands, ids["add_sound"], editor, true)
	_start_row.add_child(_add_sound)
	var stop_row: HFlowContainer = _row()
	_stop_way = _ways(WorkspaceAudioCues.stop_ways())
	stop_row.add_child(_stop_way)
	_stop = SeCommandButton.new(commands, ids["stop_here"], editor)
	stop_row.add_child(_stop)
	_row().add_child(SeCommandButton.new(commands, ids["play_here"], editor))
	_result = SeBanner.new()
	_result.visible = false
	add_child(_result)
	_timeline_box = VBoxContainer.new()
	_timeline_box.add_theme_constant_override(&"separation", SeStyle.px(SeStyle.SPACE_XS))
	add_child(_timeline_box)
	_timeline_box.add_child(SeSectionHeader.new("Or on a timeline"))
	_timeline = _chip()
	_timeline.pressed.connect(func() -> void: timeline_wanted.emit())
	_timeline_box.add_child(SeField.new("Timeline (at its playhead)", _timeline))
	_timeline_add_row = _row(_timeline_box)
	_timeline_way = _ways(WorkspaceAudioCues.music_ways())
	_timeline_add_row.add_child(_timeline_way)
	_timeline_add_row.add_child(SeCommandButton.new(commands, ids["timeline"], editor))
	var timeline_stop_row: HFlowContainer = _row(_timeline_box)
	_timeline_stop_way = _ways(WorkspaceAudioCues.stop_ways())
	timeline_stop_row.add_child(_timeline_stop_way)
	timeline_stop_row.add_child(SeCommandButton.new(
			commands, ids["timeline_stop"], editor, false, "Stop the music there"))
	_timeline_result = SeBanner.new()
	_timeline_result.visible = false
	add_child(_timeline_result)


## What the chips say.
func set_target(conversation: String, line: String, line_detail: String = "") -> void:
	_conversation.text = conversation if not conversation.is_empty() else "Choose a conversation…"
	_conversation.tooltip_text = _conversation.text
	_line.text = line if not line.is_empty() else "Choose a line…"
	_line.tooltip_text = "%s (%s)" % [line, line_detail] if not line.is_empty() else ""
	_line.disabled = conversation.is_empty()


## What is chosen below: "music", "sound", "file" or "".
func set_mode(mode: String) -> void:
	_start_row.visible = mode == "music" or mode == "sound"
	_way.visible = mode == "music"
	_timeline_add_row.visible = not mode.is_empty()
	_timeline_way.visible = mode == "music"
	_add_music.visible = mode == "music"
	_add_sound.visible = mode == "sound"
	match mode:
		"file":
			_hint.text = "Make it music or a sound to add it. Or end the music here:"
		"":
			_hint.text = "Choose music or a sound below to add it. Or end the music here:"
		_:
			_hint.text = ""
	_hint.visible = not _hint.text.is_empty()


## The timeline a key would go on, in words, or "" to hide that part.
func set_timeline(words: String) -> void:
	_timeline_box.visible = not words.is_empty()
	_timeline.text = words
	_timeline.tooltip_text = words


## Says what was just done in the conversation, with the buttons given; ""
## hides it.
func show_result(text: String, choices: Array[Button] = []) -> void:
	_show(_result, text, choices)


## Says what was just done on a timeline; "" hides it.
func show_timeline_result(text: String) -> void:
	_show(_timeline_result, text, [])


## Brings "Or on a timeline" into view, if the location has a timeline.
func reveal_timeline() -> void:
	if _timeline_box.visible and is_inside_tree():
		# To the top, as the whole part is often taller than the view.
		_scroll_to(_timeline_box, true)


func _show(banner: SeBanner, text: String, choices: Array[Button]) -> void:
	banner.visible = not text.is_empty()
	banner.set_content(text, choices)
	if banner.visible and is_inside_tree():
		_scroll_to(banner)


func music_way() -> WorkspaceAudioCues.Way:
	return WorkspaceAudioCues.music_ways()[maxi(_way.chosen(), 0)]


func stop_way() -> WorkspaceAudioCues.Way:
	return WorkspaceAudioCues.stop_ways()[maxi(_stop_way.chosen(), 0)]


func timeline_music_way() -> WorkspaceAudioCues.Way:
	return WorkspaceAudioCues.music_ways()[maxi(_timeline_way.chosen(), 0)]


func timeline_stop_way() -> WorkspaceAudioCues.Way:
	return WorkspaceAudioCues.stop_ways()[maxi(_timeline_stop_way.chosen(), 0)]


## Picks the way by its words (tests, and keeping a choice).
func choose_music_way(words: String) -> void:
	_choose(_way, words)


func choose_stop_way(words: String) -> void:
	_choose(_stop_way, words)


func choose_timeline_music_way(words: String) -> void:
	_choose(_timeline_way, words)


func choose_timeline_stop_way(words: String) -> void:
	_choose(_timeline_stop_way, words)


# A confirmation and its Undo may be below the fold. Waits for its wrapped
# text to be laid out, which takes a couple of frames.
func _scroll_to(part: Control, to_top: bool = false) -> void:
	var tree: SceneTree = get_tree()
	for frame: int in 3:
		await tree.process_frame
	if not is_inside_tree():
		return
	var node: Node = get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	if node == null or not part.is_visible_in_tree():
		return
	var scroll: ScrollContainer = node as ScrollContainer
	if to_top:
		scroll.scroll_vertical += int(part.global_position.y - scroll.global_position.y)
	else:
		scroll.ensure_control_visible(part)


func _choose(choice: SeChoice, words: String) -> void:
	for index: int in choice.item_count:
		if choice.get_item_text(index) == words:
			choice.select(index)


# Side by side where there's room, else one under the other.
func _row(parent: Control = self) -> HFlowContainer:
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", SeStyle.px(SeStyle.SPACE_XS + 1))
	row.add_theme_constant_override(&"v_separation", SeStyle.px(SeStyle.SPACE_XS))
	parent.add_child(row)
	return row


# A choice of how the music comes in or goes out.
func _ways(ways: Array[WorkspaceAudioCues.Way]) -> SeChoice:
	var choice: SeChoice = SeChoice.new()
	var words: PackedStringArray = PackedStringArray()
	for way: WorkspaceAudioCues.Way in ways:
		words.append(way.words)
	choice.set_choices(words)
	choice.custom_minimum_size.x = SeStyle.px(WAY_WIDTH)
	return choice


# A button that shows what is chosen and opens its chooser.
func _chip() -> Button:
	var chip: Button = Button.new()
	chip.theme_type_variation = &"SeButton"
	chip.alignment = HORIZONTAL_ALIGNMENT_LEFT
	chip.clip_text = true
	chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return chip
