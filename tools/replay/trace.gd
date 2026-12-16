extends Node
## Plays a scene with scripted input and writes down its state on every
## physics tick (#599), or compares two such files.
##
## Like film.gd it is a scene, so that the autoloads exist. It draws nothing of
## its own, so it runs headless:
##
##   C:\Godot\godot_console.exe --headless --path . --fixed-fps 60 \
##       res://tools/replay/trace.tscn -- --repro-seed=7 \
##       --scene res://scenes/prototype/intro/home_waters.tscn \
##       --beat res://data/beats/home_ashore.tres \
##       --ticks 600 --input "move_up:60-240,interact:300-302" \
##       --out C:/path/to/run.jsonl
##
##   C:\Godot\godot_console.exe --headless --path . res://tools/replay/trace.tscn -- \
##       --compare C:/path/to/run1.jsonl C:/path/to/run2.jsonl
##
## Options:
##   --scene <res:// path>   the scene to play
##   --beat <res:// path>    a BeatPreset to start at, as StartAtBeat would
##   --ticks <n>             how many physics ticks to record (60 a second)
##   --input "a:from-to,..." hold action a from tick "from" until tick "to"
##   --out <path>            the file to write, outside the repo
##   --repro-seed=<n>        the master seed (see [Seeding]); without it the
##                           game is as random as usual
##   --compare <a> <b>       compare two traces; exits 1 if they differ, 3 if
##                           they can't be compared
##
## --fixed-fps 60 matters: without it, how many frames fall between two ticks
## is up to the machine.

const EXIT_DIFFERENT: int = 1
const EXIT_USAGE: int = 2
const EXIT_NOT_COMPARABLE: int = 3


func _ready() -> void:
	_run()


func _run() -> void:
	# root won't take a child while _ready() is still building the tree.
	await get_tree().process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var wrong: String = ToolRequest.option_problem(args)
	if not wrong.is_empty():
		_give_up(wrong)
		return
	var compare: int = args.find("--compare")
	if compare >= 0 and compare + 2 < args.size():
		var found: Dictionary = TraceCompare.compare(args[compare + 1], args[compare + 2])
		print(found["report"])
		var comparable: bool = found["comparable"]
		var same: bool = found["same"]
		if not comparable:
			get_tree().quit(EXIT_NOT_COMPARABLE)
		else:
			get_tree().quit(0 if same else EXIT_DIFFERENT)
		return
	var scene_path: String = _value(args, "--scene")
	var out: String = _value(args, "--out")
	var ticks: int = _value(args, "--ticks").to_int()
	var packed: PackedScene = null
	if not scene_path.is_empty():
		packed = load(scene_path) as PackedScene
	if packed == null or out.is_empty() or ticks <= 0:
		_give_up("--scene, --ticks and --out are all needed.")
		return
	var input: String = _value(args, "--input")
	var presses: PressSchedule = PressSchedule.read(input)
	if not presses.error.is_empty():
		_give_up("--input %s" % presses.error)
		return
	var scene: Node = packed.instantiate()
	var beat: String = _value(args, "--beat")
	if args.has("--beat"):
		var problem: String = ToolRequest.put_beat(scene, scene_path, beat)
		if not problem.is_empty():
			scene.free()
			_give_up(problem)
			return
	await _record(scene, out, ticks, presses, {"scene": scene_path,
			"beat": beat, "input": input, "seeded": Seeding.is_on(), "seed": Seeding.master()})


func _record(scene: Node, out: String, ticks: int, presses: PressSchedule,
		header: Dictionary) -> void:
	var tree: SceneTree = get_tree()
	var trace: StateTrace = StateTrace.new()
	# Start on a tick boundary, so tick 0 is the scene's first.
	await tree.physics_frame
	tree.root.add_child(scene)
	tree.current_scene = scene
	# Frames and ticks needn't come one for one, so the trace counts for itself.
	trace.limit = ticks
	if not trace.open(scene, out, header):
		push_error("trace.gd: can't write %s" % out)
		tree.quit(EXIT_USAGE)
		return
	tree.root.add_child(trace)
	presses.start(tree)
	var beat: String = header["beat"]
	while trace.ticks_written() < ticks:
		await tree.process_frame
		if not beat.is_empty() and not ToolRequest.beat_failure(tree).is_empty():
			break
	if not beat.is_empty():
		var failed: String = ToolRequest.beat_failure(tree)
		if failed.is_empty() and not ToolRequest.beat_applied(tree, beat):
			failed = "%s was never set up (is --ticks too few?)" % beat
		if not failed.is_empty():
			# Nothing is left behind to be compared.
			trace.close()
			DirAccess.remove_absolute(out)
			_give_up(failed)
			return
	print("TRACE: %d ticks to %s" % [trace.ticks_written(), out])
	for key: String in Seeding.issued():
		print("SEED: %s %d" % [key, Seeding.issued()[key]])
	trace.close()
	tree.quit(0)


func _value(args: PackedStringArray, option: String) -> String:
	var at: int = args.find(option)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else ""


func _give_up(why: String) -> void:
	push_error("trace.gd: %s" % why)
	get_tree().quit(EXIT_USAGE)
