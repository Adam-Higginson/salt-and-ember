extends Node
## The game's side of [code]tools/live/cut.py[/code] (#602): plays a shot of the
## New Game film and the cut out of it, while Godot's movie writer records it,
## and says at which frame the cut came. Not for running by hand.

## The longest a shot is waited for, in seconds of film.
const PATIENCE: float = 180.0
## How long a jump is given to land before it counts as a miss, in frames.
const SETTLE_FRAMES: int = 60


func _ready() -> void:
	# The film replaces the current scene: this mustn't be it.
	_run.call_deferred()


func _run() -> void:
	var options: Dictionary[String, String] = {"section": "", "after": "3", "camera": "",
			"choices": ""}
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(0, args.size() - 1, 2):
		options[args[i].trim_prefix("--")] = args[i + 1]
	LivePreview.protect_saves()
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene = null
	var hub: DebugHub = get_tree().root.get_node(^"DebugTools") as DebugHub
	hub.start_beat(BeatLibrary.find(&"new_game_film"))
	var preview: LivePreview = LivePreview.new()
	get_tree().root.add_child(preview)
	var talk: Conversation = null
	while talk == null or not talk.is_cutscene():
		await get_tree().process_frame
		talk = Conversation.find(preview)
	var section: StringName = StringName(options["section"])
	if not talk.last_film().has_section(section):
		_fail("the film has no section '%s'" % section)
		return
	# Camera changes to try, one line of the live tool's camera values each.
	if not options["camera"].is_empty():
		for line: String in FileAccess.get_file_as_string(options["camera"]).split("\n", false):
			var values: Dictionary = JSON.parse_string(line)
			preview.camera(str(values.get("shot", "")), values)
	# Which reply to give at each question on the way: the New Game film asks a
	# real one on the bench, and nothing after it can be reached without this.
	var answers: PackedInt32Array = PackedInt32Array()
	for one: String in options["choices"].split(",", false):
		answers.append(int(one.to_float()))
	await preview.jump(section, answers)
	# A refused jump leaves the film playing where it was, so without this the
	# recording is of whatever happened to be on screen: a cut that looks like
	# evidence and is of the wrong shot.
	# The rewind lands over the next few frames, so give it a moment before
	# calling it a miss.
	var settle: int = 0
	while talk.is_cutscene() and talk.section() != section and settle < SETTLE_FRAMES:
		await get_tree().process_frame
		settle += 1
	if not talk.is_cutscene() or talk.section() != section:
		var at: StringName = talk.section() if talk.is_cutscene() else &"play"
		_fail("%s The film is at '%s'." % [preview.last_refusal if not preview.last_refusal.is_empty()
				else "The jump to '%s' did not land." % section, at])
		return
	var began: int = Engine.get_frames_drawn()
	var waited: float = 0.0
	while talk.is_cutscene() and talk.section() == section and waited < PATIENCE:
		await get_tree().process_frame
		waited += get_process_delta_time()
	# The film's last shot cuts back to play.
	var next: StringName = talk.section() if talk.is_cutscene() else &"play"
	if next == section:
		_fail("'%s' never cut away" % section)
		return
	print("CUT %d %d %s" % [began, Engine.get_frames_drawn(), next])
	await get_tree().create_timer(options["after"].to_float()).timeout
	get_tree().quit()


func _fail(why: String) -> void:
	printerr("cut: %s" % why)
	get_tree().quit(1)
