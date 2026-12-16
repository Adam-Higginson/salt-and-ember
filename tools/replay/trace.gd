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
##   --compare <a> <b>       compare two traces; exits 1 if they differ
##
## --fixed-fps 60 matters: without it, how many frames fall between two ticks
## is up to the machine.

const EXIT_DIFFERENT: int = 1
const EXIT_USAGE: int = 2

var _presses: Array[Press] = []
var _tick: int = 0
var _sending: bool = false


## One action held over some ticks.
class Press:
	var action: StringName
	var from: int = 0
	var to: int = 0


func _ready() -> void:
	_run()


## The presses written in [param text], "action:from-to,action:from-to". Ones
## that don't read that way are left out.
static func read_input(text: String) -> Array[Press]:
	var presses: Array[Press] = []
	for piece: String in text.split(",", false):
		var parts: PackedStringArray = piece.strip_edges().split(":")
		var span: PackedStringArray = parts[1].split("-") if parts.size() == 2 \
				else PackedStringArray()
		if span.size() != 2 or not span[0].is_valid_int() or not span[1].is_valid_int():
			push_warning("trace.gd: '%s' isn't action:from-to" % piece)
			continue
		var press: Press = Press.new()
		press.action = StringName(parts[0])
		press.from = span[0].to_int()
		press.to = span[1].to_int()
		presses.append(press)
	return presses


func _run() -> void:
	# root won't take a child while _ready() is still building the tree.
	await get_tree().process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var compare: int = args.find("--compare")
	if compare >= 0 and compare + 2 < args.size():
		var found: Dictionary = TraceCompare.compare(args[compare + 1], args[compare + 2])
		print(found["report"])
		var same: bool = found["same"]
		get_tree().quit(0 if same else EXIT_DIFFERENT)
		return
	var scene_path: String = _value(args, "--scene")
	var out: String = _value(args, "--out")
	var ticks: int = _value(args, "--ticks").to_int()
	var packed: PackedScene = null
	if not scene_path.is_empty():
		packed = load(scene_path) as PackedScene
	if packed == null or out.is_empty() or ticks <= 0:
		push_error("trace.gd: --scene, --ticks and --out are all needed.")
		get_tree().quit(EXIT_USAGE)
		return
	_presses = read_input(_value(args, "--input"))
	var scene: Node = packed.instantiate()
	var beat: String = _value(args, "--beat")
	if not beat.is_empty():
		_start_at(scene, beat)
	await _record(scene, out, ticks, {"scene": scene_path, "beat": beat,
			"input": _value(args, "--input"), "seeded": Seeding.is_on(), "seed": Seeding.master()})


func _record(scene: Node, out: String, ticks: int, header: Dictionary) -> void:
	var tree: SceneTree = get_tree()
	var trace: StateTrace = StateTrace.new()
	# Start on a tick boundary, so tick 0 is the scene's first.
	await tree.physics_frame
	tree.physics_frame.connect(_on_physics_frame)
	tree.root.add_child(scene)
	tree.current_scene = scene
	if not trace.open(scene, out, header):
		push_error("trace.gd: can't write %s" % out)
		tree.quit(EXIT_USAGE)
		return
	tree.root.add_child(trace)
	_sending = true
	while trace.ticks_written() < ticks:
		await tree.process_frame
	print("TRACE: %d ticks to %s" % [trace.ticks_written(), out])
	for key: String in Seeding.issued():
		print("SEED: %s %d" % [key, Seeding.issued()[key]])
	trace.close()
	tree.quit(0)


func _on_physics_frame() -> void:
	if not _sending:
		return
	for press: Press in _presses:
		if press.from == _tick:
			ScriptedInput.send(press.action, true)
		elif press.to == _tick:
			ScriptedInput.send(press.action, false)
	_tick += 1


func _value(args: PackedStringArray, option: String) -> String:
	var at: int = args.find(option)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else ""


# Puts the beat into the scene's [StartAtBeat], before it is ready.
func _start_at(scene: Node, beat_path: String) -> void:
	var preset: BeatPreset = load(beat_path) as BeatPreset
	for child: Node in scene.get_children():
		if child is StartAtBeat and preset != null:
			(child as StartAtBeat).preset = preset
			return
	push_warning("trace.gd: couldn't start %s in this scene" % beat_path)
