class_name DebugHub
extends CanvasLayer
## The debug tools (#325), an autoload called DebugTools. In a debug build
## (running from the editor) it gives you:
##
##   F1               the overlay: scene, player, what's playing, the flags
##                    (changed ones glow) and the event log; again for the
##                    performance page (frame times, rendering, memory, see
##                    [FrameSampler]); a third time to hide it
##   F3               the moment picker, by chapter: press a moment's key (1 to
##                    9, then A to Z), or use the arrows and Enter
##   F4 or `          the console (see [DebugCommands]); Enter runs a line,
##                    Esc closes, Up and Down bring back old lines
##   F7               restart the moment: loads the scene again with the last
##                    moment started (from F3, the console, F6 or the editor
##                    workspace)
##   F8               replay the last cutscene or conversation in place, after
##                    you edit its .dlg
##
## F7 and F8 are also Godot's own Pause and Stop keys: with Godot's defaults,
## F8 closes the game. The workspace (#350) offers to move Godot's keys.
##
## The editor workspace drives the same functions over a live link (see
## [WorkspaceLink]), and can start the game at a moment (see [LaunchRequest]).
##
## The log records flags changing, cutscenes starting, cues firing and
## triggers going off. In a released game this node frees itself and nothing
## here exists.
##
## The game is paused while the console or the picker is open, so typing
## doesn't walk the player about.

## What the overlay shows: F1 steps through them in this order.
enum Page { HIDDEN, STORY, PERFORMANCE }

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
## How many frames the performance page's graph and average cover.
const GRAPH_FRAMES: int = 120
## The files an author saves as text, which a restart in a linked run reads
## again. Imported art and scripts stay as they were: art needs an import, and
## Godot can't swap a script under a running game.
const AUTHORED: PackedStringArray = ["tscn", "tres", "gdshader"]
## Where the game's shaders and their includes live.
const SHADERS: String = "res://shaders"
## Where the files the game may hold live, listed by a scene or found by name.
const CONTENT: Array[String] = [
	"res://data", "res://scenes", "res://ui", "res://shaders", "res://assets",
]

## What happened. Public so tests and tools can read it.
@warning_ignore("shadowed_global_identifier")
var log: DebugLog = DebugLog.new()
## The console's commands.
var commands: DebugCommands = null
## The last beat started, with F3, the console or a scene's [StartAtBeat] (F6):
## what F7 starts again.
var last_beat: BeatPreset = null
## What the last start asked for beyond its moment (a section, a quest stage),
## or null: F7 asks for the same again.
var last_request: LaunchRequest = null
## The beat to start in the next scene to load, if one is on its way.
var pending: BeatPreset = null
## The extras to settle [member pending] with, or null.
var pending_request: LaunchRequest = null
## The path of the scene [member pending] is for.
var pending_scene: String = ""
## The instance id of the scene root the hub last started a beat on. A
## [StartAtBeat] in that scene stands aside: the beat you chose wins.
var chosen_root_id: int = 0
## The live link to the editor workspace, or null (no debugger, or a test).
var link: WorkspaceLink = null
## Replays and moves about a running film for the link (#602); null without one.
var preview: LivePreview = null
## Talks shown and stepped through for the link, without counting.
var talk: TalkPreview = null
## What the last restart in a linked run couldn't read afresh: the game may be
## running older copies of these.
var stale_files: Array[String] = []
## Whether the last start got as far as changing scene.
var scene_changed: bool = true
## When this game began: what has changed on disk since is read again.
var began: int = int(Time.get_unix_time_from_system() - Time.get_ticks_msec() / 1000.0)
## What the overlay is showing.
var page: Page = Page.HIDDEN
## The recent frame times, kept whichever page is showing so the performance
## page opens with them already there.
var frames: FrameSampler = FrameSampler.new()

# Why the seed asked for on the command line can't be used, or nothing.
var _seed_problem: String = ""
var _flag_changed_at: Dictionary[StringName, float] = {}
var _history: PackedStringArray = PackedStringArray()
var _history_at: int = 0
var _refresh_in: float = 0.0
var _log_until: float = 0.0
var _was_paused: bool = false
var _saved_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _overlay: PanelContainer = null
var _overlay_text: RichTextLabel = null
var _graph: FrameGraph = null
var _last_frame_usec: int = 0
var _log_panel: PanelContainer = null
var _log_text: RichTextLabel = null
var _picker: PanelContainer = null
var _picker_list: VBoxContainer = null
var _picker_beats: Array[BeatPreset] = []
var _console: PanelContainer = null
var _console_line: LineEdit = null


func _init() -> void:
	# Before the main scene is made, so its first roll is already seeded (#599).
	if OS.is_debug_build():
		_seed_problem = Seeding.begin_from_args(OS.get_cmdline_user_args())
	# Before the main scene loads, so problems while it loads are sent too.
	if OS.is_debug_build() and not Engine.is_editor_hint() and _link_wanted():
		WorkspaceLink.collect_problems()


# Autoloads join the tree before the main scene does, and are ready after it:
# so anything that must see the scene arrive is set up here.
func _enter_tree() -> void:
	if not OS.is_debug_build():
		return
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)
	# Only the real hub talks to the editor: tests make their own.
	if get_parent() != get_tree().root or name != &"DebugTools":
		return
	if _link_wanted() and link == null:
		_open_link()
	take_launch_request(LaunchRequest.PATH, EngineDebugger.is_active())


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Asked for a seed it can't use, a run mustn't carry on unseeded.
	if not _seed_problem.is_empty():
		push_error("DebugTools: %s" % _seed_problem)
		get_tree().quit(2)
	commands = DebugCommands.new(get_tree(), Game.dialogue, StoryRegistry.load_default(),
			Game.quests)
	commands.beat_starter = start_beat
	_build_screen()
	Game.dialogue.flag_changed.connect(_on_flag_changed)
	Game.quests.started.connect(_on_quest_started)
	Game.quests.stage_done.connect(_on_quest_stage_done)
	Game.quests.stage_changed.connect(_on_quest_stage_changed)
	Game.quests.finished.connect(_on_quest_finished)
	Game.quests.action_ran.connect(_on_quest_action_ran)
	log.added.connect(_on_log_added)
	log.add("debug", "F1 overlay (again: performance), F3 moments, F4 console, F7 restart, F8 replay")


func _process(delta: float) -> void:
	_record_frame()
	_refresh_in -= delta
	if _refresh_in > 0.0:
		return
	_refresh_in = REFRESH_SECONDS
	var now: float = Time.get_ticks_msec() / 1000.0
	_log_panel.visible = page == Page.STORY or now < _log_until
	if page == Page.STORY:
		_overlay_text.text = _overlay_bbcode(now)
	elif page == Page.PERFORMANCE:
		_overlay_text.text = _performance_bbcode()
		_graph.show_frames(frames.recent(GRAPH_FRAMES))


## Steps the overlay on to its next page: story, performance, hidden.
func next_page() -> void:
	page = ((page + 1) % Page.size()) as Page
	_overlay.visible = page != Page.HIDDEN
	_graph.visible = page == Page.PERFORMANCE
	# The GPU's time is only measured while the page shows it: measuring costs.
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),
			page == Page.PERFORMANCE)
	_refresh_in = 0.0


func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	# F7 and F8 with Shift or Ctrl are Godot's own once its keys are moved.
	if key.keycode == KEY_F1:
		next_page()
	elif key.keycode == KEY_F3:
		_toggle_picker()
	elif key.keycode == KEY_F4 or key.physical_keycode == KEY_QUOTELEFT:
		_toggle_console()
	elif key.get_keycode_with_modifiers() == KEY_F7:
		restart_beat()
	elif InputMap.has_action(CutsceneKeys.REPLAY_ACTION) \
			and key.is_action_pressed(CutsceneKeys.REPLAY_ACTION, false, true):
		replay_cutscene()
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
## same way. [param request], if given, names a section or quest stage in place
## of the moment's own. The picker, the console, F7 and the editor all end here.
func start_beat(preset: BeatPreset, request: LaunchRequest = null) -> void:
	keep_real_save()
	_close_windows()
	last_beat = preset
	last_request = request
	var path: String = moment_scene(preset)
	if path == "" and get_tree().current_scene != null:
		path = get_tree().current_scene.scene_file_path
	if path == "":
		report("%s: there's no scene to load." % preset.id())
		scene_changed = false
		return
	pending = preset
	pending_request = request
	pending_scene = path
	log.add("beat", "%s (%s)" % [preset.id(), path.get_file()])
	get_tree().paused = false
	_load_scene(path)


## The scene [param preset] names. With the link, as its file says now: the
## moment may have been saved since, and name another.
func moment_scene(preset: BeatPreset) -> String:
	if link != null and not preset.resource_path.is_empty():
		ResourceLoader.load(preset.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	return scene_path(preset.scene)


## Starts the last beat again (F7), clean: the scene loads afresh. Returns
## whether there was a beat to restart.
func restart_beat() -> bool:
	_close_windows()
	if last_beat == null:
		log.add("beat", "no beat to restart (F3 to pick one)")
		if link != null:
			link.report("No moment to restart yet: start one first.")
			# Answered all the same: whoever asked is waiting.
			link.restarted(true)
		return false
	if link != null:
		# As a game just started: the conversations may have been saved since.
		DialogueLibrary.forget()
	start_beat(last_beat, last_request)
	if link != null:
		link.restart_asked()
	return true


## Starts the moment [param request] names, as the editor workspace asks.
## Returns whether there is such a moment. The conversations are read afresh,
## as in a game just started: they may have been saved since this one read them.
func start_launch(request: LaunchRequest) -> bool:
	var preset: BeatPreset = BeatLibrary.find(request.moment)
	if preset == null:
		report("There's no moment called '%s'." % request.moment)
		return false
	DialogueLibrary.forget()
	start_beat(preset, request)
	return true


## Replays the last cutscene or conversation in place, reading its file afresh
## (F8; see [method Conversation.replay]). Returns whether anything started.
func replay_cutscene() -> bool:
	keep_real_save()
	_close_windows()
	var conversation: Conversation = Conversation.find(self)
	if conversation != null and conversation.replay():
		log.add("beat", "replaying %s" % conversation.talking)
		return true
	report("Nothing to replay: no cutscene or conversation has played here yet.")
	return false


## Called as the game starts, before the main scene's nodes are ready: if the
## editor left a request (see [LaunchRequest]), the scene it is starting is
## set up for that moment, so it is up in one load. Returns whether it was.
func take_launch_request(path: String, debugger_active: bool) -> bool:
	var request: LaunchRequest = LaunchRequest.take(path, debugger_active,
			Time.get_unix_time_from_system())
	if request == null:
		return false
	var preset: BeatPreset = BeatLibrary.find(request.moment)
	if preset == null:
		report("There's no moment called '%s'." % request.moment)
		return false
	var main: Node = get_tree().current_scene
	var running: String = main.scene_file_path if main != null else ""
	var wanted: String = scene_path(preset.scene)
	if running.is_empty() or (not wanted.is_empty() and wanted != running):
		report("%s starts in %s, but the game started %s, so it wasn't applied."
				% [preset.id(), wanted.get_file(), running.get_file()])
		return false
	keep_real_save()
	last_beat = preset
	last_request = request
	pending = preset
	pending_request = request
	pending_scene = running
	log.add("beat", "%s (%s), asked for by the editor" % [preset.id(), running.get_file()])
	return true


# With the link open the scene's files may have changed since the game started,
# and a plain reload would play the old clips, resources and shaders alongside
# the new nodes. So everything the scene uses is read again. Scripts are not:
# Godot can't swap them under a running game (see WorkspaceLink.restarted).
func _load_scene(path: String) -> void:
	if link != null:
		if preview != null:
			preview.forget()
		var fresh: PackedScene = refresh(path)
		if fresh != null and get_tree().change_scene_to_packed(fresh) == OK:
			scene_changed = true
			return
		# The copy already loaded is better than nothing: the reply says so.
		if not stale_files.has(path):
			stale_files.append(path)
	scene_changed = get_tree().change_scene_to_file(path) == OK


## Reads the scene at [param path] afresh for a restart, noting in [member
## stale_files] whatever couldn't be, and telling the workspace.
func refresh(path: String) -> PackedScene:
	stale_files.clear()
	read_changed(CONTENT, began, stale_files)
	var fresh: PackedScene = read_afresh(path, stale_files)
	if preview != null:
		preview.mark_stale(stale_files)
	if not stale_files.is_empty():
		report("Couldn't be read again, so what's running may be old: %s"
				% ", ".join(stale_files))
	return fresh


## The scene at [param path] with it and every text file it uses (see
## [constant AUTHORED]) read from disk again. Adds to [param stale] each file
## that failed: the game may still have an older copy of it.
static func read_afresh(path: String, stale: Array[String],
		shaders: String = SHADERS) -> PackedScene:
	var errors: LoadErrors = LoadErrors.new()
	OS.add_logger(errors)
	_read_includes(shaders, errors, stale)
	_read_again(path, {}, errors, stale)
	var fresh: PackedScene = _reread(path, "PackedScene", errors, stale) as PackedScene
	OS.remove_logger(errors)
	return fresh


## Call before putting the game somewhere the player didn't play to. A run the
## link is in saves as any playtest does until then, and from then on to a copy
## (see [method LivePreview.protect_saves]).
func keep_real_save() -> void:
	if link != null:
		LivePreview.protect_saves()


## Something the tools couldn't do: logged, and told to the workspace.
func report(text: String) -> void:
	log.add("error", text)
	if link != null:
		link.report(text)


## [param scene] as a [code]res://[/code] path: the Inspector may save a
## [code]uid://[/code] one.
static func scene_path(scene: String) -> String:
	return ResourceUID.ensure_path(scene) if scene.begins_with("uid://") else scene


## Does the part of the preset that needs a ready scene: the spawn, the quest
## stage and the cutscene. Logs what each said.
func settle(preset: BeatPreset, request: LaunchRequest = null) -> void:
	last_beat = preset
	last_request = request
	for said: String in BeatStarter.settle(preset, commands, request):
		log.add("beat", said)
	if link != null:
		link.moment_started(preset.id())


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


# The live link, for a run the editor (or a tool) is driving. Saves go to a
# copy first: nothing done while previewing may reach the player's own (#602).
func _open_link() -> void:
	link = WorkspaceLink.new()
	link.hub = self
	add_child(link)
	preview = LivePreview.new()
	preview.link = link
	add_child(preview)
	talk = TalkPreview.new()
	talk.link = link
	talk.hub = self
	add_child(talk)


static func _link_wanted() -> bool:
	return OS.is_debug_build() \
			and WorkspaceLink.is_wanted(EngineDebugger.is_active(), OS.get_cmdline_args())


func _on_node_added(node: Node) -> void:
	if link != null:
		link.watch(node)
	if pending != null and node.get_parent() == get_tree().root \
			and node.scene_file_path == pending_scene:
		var preset: BeatPreset = pending
		var request: LaunchRequest = pending_request
		pending = null
		pending_request = null
		chosen_root_id = node.get_instance_id()
		BeatStarter.prepare(preset, node, Game.dialogue, Game.quests, request)
		node.ready.connect(_settle_after_ready.bind(preset, request), CONNECT_ONE_SHOT)
		return
	var conversation: Conversation = node as Conversation
	if conversation != null:
		conversation.started.connect(_on_talk_started)
		conversation.ended.connect(_on_talk_ended)
		conversation.set_aside.connect(_on_talk_ended)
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


func _settle_after_ready(preset: BeatPreset, request: LaunchRequest) -> void:
	# A frame later, so every node's own start-up has finished.
	await get_tree().process_frame
	settle(preset, request)


func _on_flag_changed(flag: StringName, value: int) -> void:
	_flag_changed_at[flag] = Time.get_ticks_msec() / 1000.0
	log.add("flag", "%s = %d" % [flag, value])


func _on_quest_started(quest: Quest) -> void:
	log.add("quest", "%s started" % quest.id)


func _on_quest_stage_done(quest: Quest, stage: QuestStage) -> void:
	log.add("quest", "%s: %s done" % [quest.id, stage.id])


func _on_quest_stage_changed(quest: Quest, stage: QuestStage) -> void:
	log.add("quest", "%s now at %s" % [quest.id, String(stage.id) if stage != null else "(end)"])


func _on_quest_finished(quest: Quest) -> void:
	log.add("quest", "%s finished" % quest.id)


func _on_quest_action_ran(quest: Quest, action: QuestAction) -> void:
	log.add("quest", "%s runs: %s" % [quest.id, action.describe()])


func _on_guide_led_to(quest: Quest, target: StringName) -> void:
	log.add("quest", "lantern leans to %s%s" % [String(target) if target != &"" else "nothing",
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
			String(scene.name) if scene != null else "(no scene)", Engine.get_frames_per_second()])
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


# Real time between frames, so neither time scale nor a pause hides a slow one.
func _record_frame() -> void:
	var now_usec: int = Time.get_ticks_usec()
	if _last_frame_usec > 0:
		frames.record((now_usec - _last_frame_usec) / 1000.0, now_usec / 1000000.0)
	_last_frame_usec = now_usec


func _performance_bbcode() -> String:
	var lines: PackedStringArray = PackedStringArray()
	var average: float = frames.average_ms(GRAPH_FRAMES)
	lines.append("[b]performance[/b]  %d fps  %.1f ms a frame" % [
			Engine.get_frames_per_second(), average])
	var hitches: int = frames.hitches()
	var stutter: String = "worst %.1f ms, %d over %.0f ms, in the last %d s" % [
			frames.worst_ms(), hitches, FrameSampler.HITCH_MS, FrameSampler.WINDOW_SECONDS]
	lines.append("[color=#ff7a66]%s[/color]" % stutter if hitches > 0 else stutter)
	lines.append("process %.1f ms  physics %.1f ms" % [
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	var viewport: RID = get_viewport().get_viewport_rid()
	lines.append("drawing: cpu %.1f ms  gpu %.1f ms" % [
			RenderingServer.viewport_get_measured_render_time_cpu(viewport),
			RenderingServer.viewport_get_measured_render_time_gpu(viewport)])
	lines.append("draw calls %d  objects %d  triangles %s" % [
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			_count(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
	lines.append("video memory %s  game memory %s" % [
			_megabytes(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
			_megabytes(Performance.get_monitor(Performance.MEMORY_STATIC))])
	lines.append("nodes %d  orphans %d  awake physics bodies %d" % [
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])
	var adapter: String = RenderingServer.get_video_adapter_name()
	# The window, not the viewport: the game draws to a small canvas stretched up.
	var window: Vector2i = get_window().size
	lines.append("%s, %s, window %dx%d, 3D at %d%%" % [
			adapter if not adapter.is_empty() else "no graphics card",
			RenderingServer.get_current_rendering_method(), window.x, window.y,
			roundi(get_viewport().scaling_3d_scale * 100.0)])
	return "\n".join(lines)


static func _megabytes(bytes: float) -> String:
	return "%d MB" % roundi(bytes / 1048576.0) if bytes > 0.0 else "n/a"


static func _count(amount: float) -> String:
	if amount >= 1000000.0:
		return "%.2f M" % (amount / 1000000.0)
	if amount >= 1000.0:
		return "%.1f k" % (amount / 1000.0)
	return "%d" % amount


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
	if _picker == null or not (_picker.visible or _console.visible):
		return
	_picker.visible = false
	_console.visible = false
	get_tree().paused = _was_paused
	Input.mouse_mode = _saved_mouse
	_console_line.release_focus()


func _build_screen() -> void:
	_overlay = _panel(Vector2(0.0, 0.0), Vector2(12, 12), true)
	_overlay_text = _rich(Vector2(300, 0))
	var stack: VBoxContainer = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_overlay_text)
	_graph = FrameGraph.new()
	_graph.capacity = GRAPH_FRAMES
	_graph.visible = false
	stack.add_child(_graph)
	_overlay.add_child(stack)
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


# What [param path] uses, leaves first, so that each holder gets what its files
# say now.
static func _read_again(path: String, seen: Dictionary[String, bool], errors: LoadErrors,
		stale: Array[String]) -> void:
	seen[path] = true
	for dependency: String in ResourceLoader.get_dependencies(path):
		var inner: String = dependency.get_slice("::", 2) if dependency.contains("::") \
				else dependency
		if seen.has(inner):
			continue
		_read_again(inner, seen, errors, stale)
		if AUTHORED.has(inner.get_extension()):
			_reread(inner, "", errors, stale)


## Reads again, in place, each file under [param folders] that has changed since
## [param since] and is loaded, so whatever holds it from before shows the new
## one. Art has to have been imported first: a changed source that hasn't been
## goes in [param stale], loaded or not, as anything asking would get the old.
static func read_changed(folders: Array[String], since: int, stale: Array[String],
		shaders: String = SHADERS) -> void:
	var errors: LoadErrors = LoadErrors.new()
	OS.add_logger(errors)
	# Includes first: a changed shader may call what its include has only just gained.
	_read_includes(shaders, errors, stale)
	for folder: String in folders:
		_read_changed_in(folder, since, errors, stale)
	OS.remove_logger(errors)


static func _read_changed_in(folder: String, since: int, errors: LoadErrors,
		stale: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(folder):
		var imported: bool = file.ends_with(".import")
		if not imported and not AUTHORED.has(file.get_extension()):
			continue
		var path: String = folder.path_join(file.trim_suffix(".import"))
		var changed: bool = FileAccess.get_modified_time(path) > since
		# New import settings leave the source alone.
		if imported and not changed:
			changed = _newer(folder.path_join(file), since) or _newer(_import_record(path), since)
		if not changed:
			continue
		if imported and not _imported(path):
			if not stale.has(path):
				stale.append(path)
		elif ResourceLoader.has_cached(path):
			_reread(path, "", errors, stale)
	for inner: String in DirAccess.get_directories_at(folder):
		_read_changed_in(folder.path_join(inner), since, errors, stale)


static func _import_record(source: String) -> String:
	return "res://.godot/imported/%s-%s.md5" % [source.get_file(), source.md5_text()]


static func _newer(path: String, since: int) -> bool:
	return FileAccess.file_exists(path) and FileAccess.get_modified_time(path) > since


# Whether what Godot imported was made from the source as it is now. A source
# only touched since, by a checkout say, still counts.
static func _imported(source: String) -> bool:
	var record: ConfigFile = ConfigFile.new()
	if record.load(_import_record(source)) != OK:
		return false
	var made_from: String = str(record.get_value("", "source_md5", ""))
	return made_from == FileAccess.get_md5(source)


# Godot lists no dependencies for a shader, so the includes of those in memory
# are read here. One that has changed leaves every shader using it broken until
# that is read again too, so all of them are.
static func _read_includes(folder: String, errors: LoadErrors, stale: Array[String]) -> void:
	var held: Array[String] = []
	var used: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		var path: String = folder.path_join(file)
		if file.get_extension() == "gdshader" and ResourceLoader.has_cached(path):
			held.append(path)
			_add_includes((load(path) as Shader).code, path, used)
	var changed: bool = false
	for path: String in used:
		var text: String = FileAccess.get_file_as_string(path)
		var include: ShaderInclude = load(path) as ShaderInclude
		if include != null and include.code == text:
			continue
		changed = true
		# Godot logs a false error as it loads this, so go by what was read.
		include = ResourceLoader.load(path, "",
				ResourceLoader.CACHE_MODE_REPLACE) as ShaderInclude
		if (include == null or include.code != text) and not stale.has(path):
			stale.append(path)
	if changed:
		for path: String in held:
			_reread(path, "", errors, stale)


# Adds to [param used] each file [param code] includes, and what those include.
static func _add_includes(code: String, from: String, used: Array[String]) -> void:
	var includes: RegEx = RegEx.create_from_string('(?m)^\\s*#include\\s+"([^"]+)"')
	for found: RegExMatch in includes.search_all(code):
		var path: String = found.get_string(1)
		if not path.contains("://"):
			path = from.get_base_dir().path_join(path)
		if used.has(path):
			continue
		used.append(path)
		var include: ShaderInclude = load(path) as ShaderInclude
		if include != null:
			_add_includes(include.code, path, used)


# A failed load of a file already in memory hands back the old copy, not
# nothing: only the errors logged meanwhile tell. A shader is judged by its own
# errors and its text, as rereading one an include had broken logs others.
static func _reread(path: String, type: String, errors: LoadErrors,
		stale: Array[String]) -> Resource:
	var before: int = errors.count
	var shader_before: int = errors.shader_count
	var loaded: Resource = ResourceLoader.load(path, type, ResourceLoader.CACHE_MODE_REPLACE)
	var shader: Shader = loaded as Shader
	var failed: bool = loaded == null or errors.count != before
	if shader != null:
		failed = errors.shader_count != shader_before \
				or shader.code != FileAccess.get_file_as_string(path)
	if failed and not stale.has(path):
		stale.append(path)
	return loaded


# Counts the engine's errors, warnings aside.
class LoadErrors extends Logger:
	var count: int = 0
	var shader_count: int = 0


	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			count += 1
		if error_type == Logger.ERROR_TYPE_SHADER:
			shader_count += 1
