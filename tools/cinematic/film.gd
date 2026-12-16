extends Node
## Films a cutscene as it really plays: starts a story moment, lets it run, and
## saves the picture at the times you ask for.
##
## [CaptureView] shots (tools/capture/capture.gd) are taken from a still scene,
## so nobody is sitting where the script puts them and no title has come up.
## This plays the moment instead, so what it saves is what a player sees.
##
## It is a scene, not a "-s" script, because the game's autoloads only exist
## when Godot boots a main scene: run as a script, the story and dialogue
## singletons are missing, every cutscene cue fails and the cameras never move.
## It must also run with rendering on: --headless draws nothing.
##
## Usage (Git Bash; everything after the lone "--" is this tool's):
##   C:\Godot\godot.exe --path . res://tools/cinematic/film.tscn -- \
##       --scene res://scenes/prototype/intro/home_waters.tscn \
##       --beat res://data/beats/opening_cinematic.tres \
##       --at "6,25,45,60,80,92,104,115,126,131,136" \
##       --out C:/path/to/folder
##
## Options:
##   --scene <res:// path>   the scene to play (required)
##   --beat <res:// path>    a BeatPreset to start at, as StartAtBeat would
##   --at "a,b,c"            game seconds from the moment the scene starts (required)
##   --out <folder>          absolute folder for the PNGs, outside the repo
##   --size WxH              the size of the pictures (default: the project's)
##   --log-cuts              print a CUT line whenever the shot changes
##   --skip-at <seconds>     press the skip button then, to film what a player
##                           who skips is left looking at
##
## Times are the game's own, counted in physics ticks, not the machine's clock:
## with --write-movie or --fixed-fps a slow frame can't move when a picture is
## taken or how long the skip button is held.
##
## Prints one "FILM: <seconds> <path>" line per picture, then "FILM: done".
## With --log-cuts it also prints "CUT: at <seconds> music=<seconds> <position>"
## every time the camera jumps, so a cut can be checked against the music it was
## meant to land on rather than against the wall clock. It watches where the
## camera is rather than which camera is current, because a shot is played by
## copying its transform into the player's own rig: the current camera never
## changes, only where it stands.

const EXIT_USAGE: int = 2
## Frames drawn before the clock starts, for the terrain and the first look.
const WARM_UP: int = 30


func _ready() -> void:
	_run()


func _run() -> void:
	# _ready() is still building the tree, and root won't take a child during
	# it ("Parent node is busy setting up children"), so wait one frame.
	await get_tree().process_frame
	var scene_path: String = ""
	var beat_path: String = ""
	var at_text: String = ""
	var out: String = ""
	var size: Vector2i = Vector2i.ZERO
	var skip_at: float = -1.0
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var log_cuts: bool = args.has("--log-cuts")
	var i: int = 0
	while i < args.size():
		var next: String = args[i + 1] if i + 1 < args.size() else ""
		match args[i]:
			"--scene":
				scene_path = next
				i += 1
			"--beat":
				beat_path = next
				i += 1
			"--at":
				at_text = next
				i += 1
			"--out":
				out = next
				i += 1
			"--skip-at":
				skip_at = next.to_float()
				i += 1
			"--size":
				var wh: PackedStringArray = next.split("x")
				if wh.size() == 2:
					size = Vector2i(int(wh[0]), int(wh[1]))
				i += 1
		i += 1
	if scene_path == "" or at_text == "" or out == "":
		push_error("film.gd: --scene, --at and --out are all needed.")
		get_tree().quit(EXIT_USAGE)
		return
	if args.has("--beat") and beat_path == "":
		push_error("film.gd: --beat needs a value.")
		get_tree().quit(EXIT_USAGE)
		return
	await _film(scene_path, beat_path, _read_times(at_text), out, size, log_cuts, skip_at)


## The times in [param text], written "a,b,c", in order and without repeats.
func _read_times(text: String) -> PackedFloat32Array:
	var times: PackedFloat32Array = PackedFloat32Array()
	for piece: String in text.split(",", false):
		var when: float = piece.strip_edges().to_float()
		if not times.has(when):
			times.append(when)
	times.sort()
	return times


func _film(scene_path: String, beat_path: String, times: PackedFloat32Array,
		out: String, size: Vector2i, log_cuts: bool, skip_at: float = -1.0) -> void:
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		push_error("film.gd: couldn't load %s" % scene_path)
		get_tree().quit(EXIT_USAGE)
		return
	if size != Vector2i.ZERO:
		DisplayServer.window_set_size(size)
	var scene: Node = packed.instantiate()
	if beat_path != "":
		var problem: String = ToolRequest.put_beat(scene, scene_path, beat_path)
		if not problem.is_empty():
			scene.free()
			push_error("film.gd: %s" % problem)
			get_tree().quit(EXIT_USAGE)
			return
	var tree: SceneTree = get_tree()
	tree.root.add_child(scene)
	tree.current_scene = scene
	# The clock starts with the scene, not after the warm-up: StartAtBeat sets
	# the cutscene going one frame after the scene is ready, so the script is
	# already running while the first frames are drawn. It counts the game's
	# own ticks, so a frame that hitched in a real-time run counts for no more
	# than the game moved in it (the music, on the sound card, carries on).
	var started: int = Engine.get_physics_frames()
	for frame: int in WARM_UP:
		await tree.process_frame
	DirAccess.make_dir_recursive_absolute(out)
	var next: int = 0
	var was: Vector3 = Vector3.INF
	var skipped: bool = skip_at < 0.0
	while next < times.size():
		await tree.process_frame
		if beat_path != "" and not ToolRequest.beat_failure(tree).is_empty():
			push_error("film.gd: %s" % ToolRequest.beat_failure(tree))
			tree.quit(EXIT_USAGE)
			return
		var clock: float = float(Engine.get_physics_frames() - started) \
				/ Engine.physics_ticks_per_second
		if not skipped and clock >= skip_at:
			skipped = true
			await _press_skip()
			print("SKIP: at %.2f music=%.2f" % [clock, _music_at(tree)])
		if log_cuts:
			var now: Camera3D = tree.root.get_camera_3d()
			if now != null:
				var here: Vector3 = now.global_position
				if was == Vector3.INF or here.distance_to(was) > 1.5:
					print("CUT: at %.2f music=%.2f (%.1f, %.1f, %.1f)"
							% [clock, _music_at(tree), here.x, here.y, here.z])
				was = here
		while next < times.size() and clock >= times[next]:
			var path: String = "%s/film_%06.2f.png" % [out, times[next]]
			var shot: Image = await _picture()
			if shot != null and shot.save_png(path) == OK:
				print("FILM: %.2f music=%.2f %s"
						% [times[next], _music_at(tree), path])
			next += 1
	if beat_path != "" and not ToolRequest.beat_applied(tree, beat_path):
		push_error("film.gd: %s was never set up." % beat_path)
		tree.quit(EXIT_USAGE)
		return
	print("FILM: done")
	tree.quit(0)


## Holds the button a player would hold to skip a cutscene, so that what
## skipping leaves behind can be filmed: a clip still playing over the game, a
## camera that never came back, someone left sitting down.
##
## It is a hold, not a press: [constant Conversation.SKIP_HOLD_SECONDS] of it,
## and a tap does nothing at all.
func _press_skip() -> void:
	await ScriptedInput.hold(get_tree(), Conversation.SKIP_ACTION,
			ScriptedInput.ticks_in(Conversation.SKIP_HOLD_SECONDS + 0.4))


## How far into the music we are, or -1 when nothing is playing. The cue sheet
## is written in track seconds, so this is the number a cut has to be judged by.
##
## It asks the same place @sync asks, so the tool and the cutscene cannot
## disagree. An earlier version went looking for the longest stream playing and
## found the sea, which is a longer loop than the music and starts when the
## scene does: every cut then looked a constant two and a half seconds late
## when it was in fact landing exactly on the beat.
func _music_at(_tree: SceneTree) -> float:
	var playing: Dictionary = Audio.now_playing()
	if not playing.has("music"):
		return -1.0
	var music: Dictionary = playing["music"]
	if not music.has("position"):
		return -1.0
	var at: float = music["position"]
	return at


## The picture on screen now.
func _picture() -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_tree().root.get_texture().get_image()
