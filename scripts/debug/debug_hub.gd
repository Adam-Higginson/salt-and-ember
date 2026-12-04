class_name DebugHub
extends CanvasLayer
## The debug tools (#325), an autoload called DebugTools. In a debug build
## (running from the editor) it gives you:
##
##   F1               the overlay: scene, player, what's playing, the flags
##                    (changed ones glow) and the event log
##   F3               the moment picker, by chapter: press a moment's key (1 to
##                    9, then A to Z), or use the arrows and Enter
##   F4 or `          the console (see [DebugCommands]); Enter runs a line,
##                    Esc closes, Up and Down bring back old lines
##   F7               restart the beat: loads the scene again with the last
##                    beat started (from F3, the console or F6)
##
## (F8, in a scene with [CutsceneKeys], replays the last cutscene in place
## after you edit its .dlg; F7 starts the whole beat clean.)
##
## The log records flags changing, cutscenes starting, cues firing and
## triggers going off. In a released game this node frees itself and nothing
## here exists.
##
## The game is paused while the console or the picker is open, so typing
## doesn't walk the player about.

## How long a flag glows after it changes, in seconds.
const GLOW_SECONDS: float = 3.0
## How long the log stays up after a console line when the overlay is off.
const LOG_SHOW_SECONDS: float = 6.0
## The size of every piece of text the tools draw.
const FONT_SIZE: int = 10
## Log lines the screen shows.
const LOG_LINES: int = 12
## How tall the picker's list can be before it scrolls, in the game's pixels.
const PICKER_HEIGHT: float = 200.0
## How often the overlay's text is rebuilt, in seconds.
const REFRESH_SECONDS: float = 0.25

## What happened. Public so tests and tools can read it.
var log: DebugLog = DebugLog.new()
## The console's commands.
var commands: DebugCommands = null
## The last beat started, with F3, the console or a scene's [StartAtBeat] (F6):
## what F7 starts again.
var last_beat: BeatPreset = null
## The beat to start in the next scene to load, if one is on its way.
var pending: BeatPreset = null
## The path of the scene [member pending] is for.
var pending_scene: String = ""
## The instance id of the scene root the hub last started a beat on. A
## [StartAtBeat] in that scene stands aside: the beat you chose wins.
var chosen_root_id: int = 0

var _flag_changed_at: Dictionary[StringName, float] = {}
var _history: PackedStringArray = PackedStringArray()
var _history_at: int = 0
var _refresh_in: float = 0.0
var _log_until: float = 0.0
var _was_paused: bool = false
var _saved_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _overlay: PanelContainer = null
var _overlay_text: RichTextLabel = null
var _log_panel: PanelContainer = null
var _log_text: RichTextLabel = null
var _picker: PanelContainer = null
var _picker_list: VBoxContainer = null
var _picker_beats: Array[BeatPreset] = []
var _console: PanelContainer = null
var _console_line: LineEdit = null


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	commands = DebugCommands.new(get_tree(), Game.dialogue, StoryRegistry.load_default(),
			Game.quests)
	commands.beat_starter = start_beat
	_build_screen()
	get_tree().node_added.connect(_on_node_added)
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	Game.quests.started.connect(_on_quest_started)
	Game.quests.stage_done.connect(_on_quest_stage_done)
	Game.quests.stage_changed.connect(_on_quest_stage_changed)
	Game.quests.finished.connect(_on_quest_finished)
	Game.quests.action_ran.connect(_on_quest_action_ran)
	log.added.connect(_on_log_added)
	log.add("debug", "F1 overlay, F3 beats, F4 console, F7 restart beat")


func _process(delta: float) -> void:
	_refresh_in -= delta
	if _refresh_in > 0.0:
		return
	_refresh_in = REFRESH_SECONDS
	var now: float = Time.get_ticks_msec() / 1000.0
	_log_panel.visible = _overlay.visible or now < _log_until
	if _overlay.visible:
		_overlay_text.text = _overlay_bbcode(now)


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F1:
		_overlay.visible = not _overlay.visible
	elif key.keycode == KEY_F3:
		_toggle_picker()
	elif key.keycode == KEY_F4 or key.physical_keycode == KEY_QUOTELEFT:
		_toggle_console()
	elif key.keycode == KEY_F7:
		_close_windows()
		restart_beat()
	elif key.keycode == KEY_ESCAPE and (_picker.visible or _console.visible):
		_close_windows()
	elif _picker.visible and picker_index(key.keycode) >= 0:
		var index: int = picker_index(key.keycode)
		if index < _picker_beats.size():
			var chosen: BeatPreset = _picker_beats[index]
			_close_windows()
			start_beat(chosen)
	else:
		return
	get_viewport().set_input_as_handled()


## Starts at [param preset]: sets it to be applied to the scene it names (or
## the running one) and loads that scene afresh, so the beat always starts the
## same way.
func start_beat(preset: BeatPreset) -> void:
	last_beat = preset
	var path: String = preset.scene
	if path == "" and get_tree().current_scene != null:
		path = get_tree().current_scene.scene_file_path
	if path == "":
		log.add("beat", "%s: no scene to load" % preset.id())
		return
	pending = preset
	pending_scene = path
	log.add("beat", "%s (%s)" % [preset.id(), path.get_file()])
	get_tree().paused = false
	get_tree().change_scene_to_file(path)


## Starts the last beat again (F7), clean: the scene loads afresh. Returns
## whether there was a beat to restart.
func restart_beat() -> bool:
	if last_beat == null:
		log.add("beat", "no beat to restart (F3 to pick one)")
		return false
	start_beat(last_beat)
	return true


## Does the part of the preset that needs a ready scene: the spawn and the
## cutscene. Logs what each said.
func settle(preset: BeatPreset) -> void:
	last_beat = preset
	for said: String in BeatStarter.settle(preset, commands):
		log.add("beat", said)



## The moment a key picks in the F3 picker: 1 to 9 for the first nine, then A
## to Z. -1 for any other key.
static func picker_index(keycode: Key) -> int:
	if keycode >= KEY_1 and keycode <= KEY_9:
		return keycode - KEY_1
	if keycode >= KEY_A and keycode <= KEY_Z:
		return 9 + keycode - KEY_A
	return -1


## The key named on the picker's [param index]th moment, or "" past the end of
## the keys (click it, or use the arrows).
static func picker_key_name(index: int) -> String:
	if index < 9:
		return str(index + 1)
	if index < 35:
		return char("A".unicode_at(0) + index - 9)
	return ""


func _on_node_added(node: Node) -> void:
	if pending != null and node.get_parent() == get_tree().root \
			and node.scene_file_path == pending_scene:
		var preset: BeatPreset = pending
		pending = null
		chosen_root_id = node.get_instance_id()
		BeatStarter.prepare(preset, node, Game.dialogue, Game.quests)
		node.ready.connect(_settle_after_ready.bind(preset), CONNECT_ONE_SHOT)
		return
	var conversation: Conversation = node as Conversation
	if conversation != null:
		conversation.started.connect(_on_talk_started)
		conversation.ended.connect(_on_talk_ended)
		conversation.cue.connect(_on_cue)
		return
	var guide: QuestGuide = node as QuestGuide
	if guide != null:
		guide.led_to.connect(_on_guide_led_to)
		guide.nudged.connect(_on_guide_nudged)
		return
	var trigger: StoryTrigger = node as StoryTrigger
	if trigger != null:
		trigger.played.connect(_on_trigger_played.bind(trigger))


func _settle_after_ready(preset: BeatPreset) -> void:
	# A frame later, so every node's own start-up has finished.
	await get_tree().process_frame
	settle(preset)


func _on_flag_changed(flag: StringName, value: int) -> void:
	_flag_changed_at[flag] = Time.get_ticks_msec() / 1000.0
	log.add("flag", "%s = %d" % [flag, value])


func _on_quest_started(quest: Quest) -> void:
	log.add("quest", "%s started" % quest.id)


func _on_quest_stage_done(quest: Quest, stage: QuestStage) -> void:
	log.add("quest", "%s: %s done" % [quest.id, stage.id])


func _on_quest_stage_changed(quest: Quest, stage: QuestStage) -> void:
	log.add("quest", "%s now at %s" % [quest.id, stage.id if stage != null else "(end)"])


func _on_quest_finished(quest: Quest) -> void:
	log.add("quest", "%s finished" % quest.id)


func _on_quest_action_ran(quest: Quest, action: QuestAction) -> void:
	log.add("quest", "%s runs: %s" % [quest.id, action.describe()])


func _on_guide_led_to(quest: Quest, target: StringName) -> void:
	log.add("quest", "lantern leans to %s%s" % [target if target != &"" else "nothing",
			" (%s)" % quest.id if quest != null else ""])


func _on_guide_nudged(quest: Quest, moment: StringName) -> void:
	log.add("quest", "%s nudge: %s" % [quest.id, moment])


func _on_talk_started(tree_id: StringName) -> void:
	log.add("talk", "%s started" % tree_id)


func _on_talk_ended(tree_id: StringName) -> void:
	log.add("talk", "%s ended" % tree_id)


func _on_cue(cue_name: StringName, args: PackedStringArray) -> void:
	log.add("cue", "@%s %s" % [cue_name, " ".join(args)])


func _on_trigger_played(cutscene: StringName, trigger: StoryTrigger) -> void:
	log.add("trigger", "%s fired %s" % [trigger.name, cutscene])


func _on_log_added(_line: String) -> void:
	if _log_text == null:
		return
	_log_text.text = "\n".join(log.tail(LOG_LINES))


# What the overlay says: where you are, what's playing, the flags.
func _overlay_bbcode(now: float) -> String:
	var scene: Node = get_tree().current_scene
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[b]%s[/b]  %d fps" % [
			scene.name if scene != null else "(no scene)", Engine.get_frames_per_second()])
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	if player != null and player.visible:
		var near: String = _nearest_mark(player.global_position)
		lines.append("player %s  %s" % [_vec(player.global_position), near])
	lines.append(_talk_line())
	for quest: Quest in Game.quests.all():
		if Game.quests.is_active(quest.id):
			lines.append("quest %s" % Game.quests.status(quest.id))
	var shown: Dictionary = Game.dialogue.to_dict()
	var names: Array = shown.keys()
	names.sort()
	lines.append("flags (%d):" % names.size())
	for flag_name: String in names:
		var glowing: bool = now - _flag_changed_at.get(StringName(flag_name), -99.0) < GLOW_SECONDS
		var text: String = "  %s = %s" % [flag_name, shown[flag_name]]
		lines.append("[color=#ffd866]%s[/color]" % text if glowing else text)
	return "\n".join(lines)


func _talk_line() -> String:
	var conversation: Conversation = get_tree().get_first_node_in_group(Conversation.GROUP) \
			as Conversation
	if conversation == null or not conversation.is_active():
		return "talk: idle"
	return "talk: playing, section '%s'" % conversation.section()


func _nearest_mark(at: Vector3) -> String:
	var best: String = ""
	var best_distance: float = INF
	for node: Node in get_tree().get_nodes_in_group(&"marks"):
		var mark: Node3D = node as Node3D
		if mark != null and mark.global_position.distance_to(at) < best_distance:
			best_distance = mark.global_position.distance_to(at)
			best = mark.name
	if best.is_empty():
		return ""
	return "near %s (%.1f m)" % [best, best_distance]


func _vec(point: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [point.x, point.y, point.z]


func _toggle_picker() -> void:
	if _picker.visible:
		_close_windows()
		return
	_close_windows()
	for child: Node in _picker_list.get_children():
		_picker_list.remove_child(child)
		child.queue_free()
	var presets: Array[BeatPreset] = BeatLibrary.all()
	_picker_beats = []
	_picker_list.add_child(_picker_text("Start at a moment (press its key, or use arrows and Enter)"))
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 1)
	var first: Button = null
	for chapter: String in BeatLibrary.chapters_in(presets):
		var heading: Label = _picker_text(chapter)
		heading.add_theme_color_override(&"font_color", Color("#ffd866"))
		column.add_child(heading)
		for preset: BeatPreset in BeatLibrary.in_chapter_of(presets, chapter):
			var button: Button = _picker_button(preset, _picker_beats.size())
			_picker_beats.append(preset)
			column.add_child(button)
			if first == null:
				first = button
	if presets.is_empty():
		column.add_child(_picker_text("No moments in data/beats yet."))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(column)
	_picker_list.add_child(scroll)
	_open(_picker)
	scroll.custom_minimum_size = Vector2(
			column.get_combined_minimum_size().x + 8.0,
			minf(column.get_combined_minimum_size().y, PICKER_HEIGHT))
	if first != null:
		first.grab_focus.call_deferred()


func _picker_text(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	return label


func _picker_button(preset: BeatPreset, index: int) -> Button:
	var button: Button = Button.new()
	button.text = "%s  %s: %s" % [picker_key_name(index), preset.id(), preset.title]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	button.add_theme_constant_override(&"h_separation", 4)
	button.pressed.connect(_on_picked.bind(preset))
	return button


func _on_picked(preset: BeatPreset) -> void:
	_close_windows()
	start_beat(preset)


func _toggle_console() -> void:
	if _console.visible:
		_close_windows()
		return
	_close_windows()
	_open(_console)
	_console_line.clear()
	_console_line.grab_focus.call_deferred()
	_history_at = _history.size()


func _on_console_submitted(text: String) -> void:
	var line: String = text.strip_edges()
	_close_windows()
	if line.is_empty():
		return
	_history.append(line)
	log.add("cmd", "> %s" % line)
	for answer: String in commands.execute(line).split("\n", false):
		log.add("cmd" if commands.ok else "error", answer)
	_log_until = Time.get_ticks_msec() / 1000.0 + LOG_SHOW_SECONDS


func _on_console_key(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or _history.is_empty():
		return
	if key.keycode == KEY_UP:
		_history_at = maxi(_history_at - 1, 0)
	elif key.keycode == KEY_DOWN:
		_history_at = mini(_history_at + 1, _history.size())
	else:
		return
	_console_line.text = _history[_history_at] if _history_at < _history.size() else ""
	_console_line.caret_column = _console_line.text.length()
	_console_line.accept_event()


# Shows one of the windows and holds the game still behind it.
func _open(window: Control) -> void:
	_was_paused = get_tree().paused
	_saved_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	window.visible = true


func _close_windows() -> void:
	if not (_picker.visible or _console.visible):
		return
	_picker.visible = false
	_console.visible = false
	get_tree().paused = _was_paused
	Input.mouse_mode = _saved_mouse
	_console_line.release_focus()


func _build_screen() -> void:
	_overlay = _panel(Vector2(0.0, 0.0), Vector2(12, 12), true)
	_overlay_text = _rich(Vector2(300, 0))
	_overlay.add_child(_overlay_text)
	_overlay.visible = false
	_log_panel = _panel(Vector2(0.0, 1.0), Vector2(12, -64), true)
	_log_text = _rich(Vector2(380, 0))
	_log_panel.add_child(_log_text)
	_log_panel.visible = false
	_picker = _panel(Vector2(0.5, 0.5), Vector2(0, 0), false)
	_picker_list = VBoxContainer.new()
	_picker.add_child(_picker_list)
	_picker.visible = false
	_console = _panel(Vector2(0.0, 1.0), Vector2(12, -12), false)
	_console_line = LineEdit.new()
	_console_line.custom_minimum_size = Vector2(320, 0)
	_console_line.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_console_line.placeholder_text = "help, flag set, goto, run, beat"
	_console_line.text_submitted.connect(_on_console_submitted)
	_console_line.gui_input.connect(_on_console_key)
	_console.add_child(_console_line)
	_console.visible = false


# A dark box anchored at [param anchor] (0 or 1 for an edge, 0.5 for the
# middle), [param margin] in from that edge. [param see_through] lets clicks
# pass through it.
func _panel(anchor: Vector2, margin: Vector2, see_through: bool) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.08, 0.78)
	style.set_content_margin_all(5.0)
	panel.add_theme_stylebox_override(&"panel", style)
	if see_through:
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.anchor_left = anchor.x
	panel.anchor_right = anchor.x
	panel.anchor_top = anchor.y
	panel.anchor_bottom = anchor.y
	panel.offset_left = margin.x
	panel.offset_top = margin.y
	panel.offset_right = margin.x
	panel.offset_bottom = margin.y
	if anchor.x > 0.4:
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if anchor.y > 0.4:
		if anchor.y < 0.6:
			panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		else:
			panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return panel


func _rich(size_hint: Vector2) -> RichTextLabel:
	var text: RichTextLabel = RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.scroll_active = false
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.custom_minimum_size = Vector2(size_hint.x, 0)
	text.add_theme_font_size_override(&"normal_font_size", FONT_SIZE)
	text.add_theme_font_size_override(&"bold_font_size", FONT_SIZE)
	return text
