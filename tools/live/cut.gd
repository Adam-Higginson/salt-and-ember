extends Node
## The game's side of [code]tools/live/cut.py[/code] (#602): plays a shot of the
## New Game film and the cut out of it, while Godot's movie writer records it,
## and says at which frame the cut came. Not for running by hand.

## The longest a shot is waited for, in seconds of film.
const PATIENCE: float = 180.0
## How long a jump is given to land before it counts as a miss, in frames.
const SETTLE_FRAMES: int = 60

## Where to write the camera's reading for each drawn frame, if asked for.
var _track_to: String = ""
## One reading a drawn frame, keyed by [method Engine.get_frames_drawn] so it lines up with
## the recorded picture exactly: same run, same frames, no guessing afterwards.
var _track: Array[Dictionary] = []


func _ready() -> void:
	# The film replaces the current scene: this mustn't be it.
	_run.call_deferred()
	RenderingServer.frame_post_draw.connect(_after_draw)


## Reads the camera for the frame that has just been drawn.
##
## Taken in [method _process] instead, a reading is a frame early: the cutscene moves the
## camera after the sampler has already run, so the picture cuts one frame before the
## numbers do. Measured on a recording of [code]the_chain[/code], where the picture cut at
## frame 60 and the old reading jumped at 61.
func _after_draw() -> void:
	if _track_to.is_empty():
		return
	var eye: Camera3D = get_tree().root.get_camera_3d()
	if eye == null:
		return
	_track.append({"frame": Engine.get_frames_drawn(),
			"position": [eye.global_position.x, eye.global_position.y, eye.global_position.z],
			"rotation_degrees": [eye.global_rotation_degrees.x, eye.global_rotation_degrees.y,
					eye.global_rotation_degrees.z],
			"fov": eye.fov})


func _run() -> void:
	var options: Dictionary[String, String] = {"section": "", "after": "3", "camera": "",
			"choices": "", "read": "2.5", "patience": "180", "track": "", "player": ""}
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(0, args.size() - 1, 2):
		options[args[i].trim_prefix("--")] = args[i + 1]
	LivePreview.protect_saves()
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().current_scene = null
	var hub: DebugHub = get_tree().root.get_node(^"DebugTools") as DebugHub
	hub.start_beat(BeatLibrary.find(&"new_game_film"))
	# Which of the twins is played: the other one is the sibling.
	if not options["player"].is_empty():
		Game.set_look(PlayerLook.Body.GIRL if options["player"] == "girl"
				else PlayerLook.Body.BOY)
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
	# From here the picture is the recording, so the readings below belong to frames the
	# .avi actually holds. _process writes one a frame until the game quits.
	_track_to = options["track"]
	var waited: float = 0.0
	# A line waits to be read, and in a recording nobody is reading: a section
	# with speech in it would never end and the cut would never come. Give each
	# line its moment, then turn the page, and say how many were turned, so the
	# recording's pace is known to be this tool's and not the film's.
	var read: float = maxf(options["read"].to_float(), 0.0)
	var lines: int = 0
	var showing: float = 0.0
	# A real question stops the wait at once: it is the player's to answer, and
	# sitting here until patience runs out would film minutes of nothing first.
	var patience: float = options["patience"].to_float() if options["patience"].is_valid_float() \
			else PATIENCE
	while talk.is_cutscene() and talk.section() == section and waited < patience \
			and talk.choices_waiting() <= 1:
		await get_tree().process_frame
		waited += get_process_delta_time()
		# A lone reply is made for you, not chosen (conversation.gd), so a
		# recording turns it like a line. A real question is the player's, and
		# the loop below says so rather than answering it.
		if talk.is_waiting_for_player() and talk.choices_waiting() <= 1:
			if talk.is_typing():
				# Still appearing a letter at a time: show the rest at once. A
				# press here moves on from nothing, so it is not a turned line,
				# and the wait below is for reading the words, not watching
				# them arrive.
				talk.press()
			else:
				showing += get_process_delta_time()
				if showing >= read:
					talk.press()
					showing = 0.0
					lines += 1
		else:
			showing = 0.0
	# The film's last shot cuts back to play.
	var next: StringName = talk.section() if talk.is_cutscene() else &"play"
	if next == section:
		if talk.choices_waiting() > 1:
			_fail(("'%s' asks a question before it cuts away, and a recording cannot answer"
					+ " one: record the section after it instead.") % section)
			return
		_fail("'%s' never cut away" % section)
		return
	print("CUT %d %d %s %d" % [began, Engine.get_frames_drawn(), next, lines])
	await get_tree().create_timer(options["after"].to_float()).timeout
	_write_track()
	get_tree().quit()


func _write_track() -> void:
	if _track_to.is_empty():
		return
	var lines: PackedStringArray = PackedStringArray()
	for reading: Dictionary in _track:
		lines.append(JSON.stringify(reading))
	var file: FileAccess = FileAccess.open(_track_to, FileAccess.WRITE)
	if file == null:
		printerr("cut: could not write the camera track to %s" % _track_to)
		return
	file.store_string("\n".join(lines) + "\n")
	file.close()


func _fail(why: String) -> void:
	printerr("cut: %s" % why)
	get_tree().quit(1)
