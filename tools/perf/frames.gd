extends Node
## Says where a frame of the opening beach goes, in milliseconds. [code]draws.gd[/code] counts
## what is drawn; this times the processor's work.
##
## It starts the first voyage as Continue does, stands the player somewhere, and notes the time
## at each step of a real frame: the physics scripts, the physics engine, the frame's scripts,
## the work they put off (skeletons, moved nodes) and the drawing. It times the drawing again
## with parts of the world held still, and sets them going after. Then it puts a stopwatch
## between the parts of the world, which are updated in the order of the tree, and goes
## down into the dearest. Last, it has each kind of thing (a script, or a class of Godot's)
## take its turn together, to time them by kind. It has to be seen to be timed fairly:
##
##   py tools/quiet/godot.py --show --audio-driver Dummy --path . res://tools/perf/frames.tscn
##
## Options, after a lone --:
##   --at <place>           where the player stands: beach (by default), lookout, jetty, wood
##                          or village
##   --hour <minutes>       the time of day, in minutes since midnight, and the clock stopped there
##   --compare              only times the wildlife at rest against all of it awake, by turns in
##                          one run, which a busy machine can't skew as it does two runs
##   --without <nodes>      only times what each of these costs, by taking it out and putting it back
##                          turn about: paths from the world with commas between, such as
##                          Wildlife,Wildlife/Owl
##   --times <n>            with --without, puts in this many of each, and says what one costs: a
##                          busy machine hides half a millisecond, but not ten halves. Only for
##                          a part that is a scene of its own
##   --steps <n>            the most physics steps a frame may take (the project's by default).
##                          1 stops a slow frame from making the next one slower
##   --deep <n>             how many levels down to look (3 by default)
##   --listed <n>           how many of the dearest to name each time (20 by default)
##   --picture <file>       saves what was on screen, to check the view that was timed
##
## The player's settings and voyages are left alone: it keeps its own voyage, and deletes it.

const Watch = preload("res://scripts/first_voyage/lantern_watch.gd")
const Walk = preload("res://scripts/first_voyage/lantern_walk.gd")
const WestBay = preload("res://scripts/first_voyage/west_bay.gd")
const FRAMES: int = 70
## For --without: how many turns there are in all, and the frames in each half of one.
const TURNS: int = 90
const EACH: int = 12
## How many of the dearest parts are looked into at each level.
const OPENED: int = 7
## How far the player may settle from the spot, in metres, and still be standing on it.
const STRAYED: float = 4.0
## Where each place is: the marker in the village's day that the player stands at.
const PLACES: Dictionary[String, NodePath] = {"jetty": ^"Rest/JettyEnd", "wood": ^"Crickets/Wood",
	"village": ^"Crickets/Green"}
const STEPS: PackedStringArray = ["physics scripts", "physics engine", "frame scripts", "put off",
	"drawing", "between frames"]


## Notes when its turn comes, in the frame's scripts and the physics ones.
class Stopwatch extends Node:
	## What came just before this one in the tree. Empty only starts the clock.
	var after: String = ""
	static var last: int = 0
	static var spent: Dictionary[String, int] = {}
	static var ticked: Dictionary[String, int] = {}


	func _process(_delta: float) -> void:
		_note(spent)


	func _physics_process(_delta: float) -> void:
		_note(ticked)


	func _note(book: Dictionary[String, int]) -> void:
		var now: int = Time.get_ticks_usec()
		if not after.is_empty():
			book[after] = book.get(after, 0) + now - last
		last = Time.get_ticks_usec()


## First or last of everything, to time the whole of the scripts' turn.
class Bookend extends Node:
	var passed: Callable


	func _process(_delta: float) -> void:
		passed.call(false)


	func _physics_process(_delta: float) -> void:
		passed.call(true)


var _prefix: String = "user://perf_frames_%d" % OS.get_process_id()
var _voyage: Node
var _world: ReefWaters
var _steps: Dictionary[String, int] = {}
var _since: int = 0
var _ticks: int = 0
var _last_skeleton: int = 0
var _skeletons: Dictionary[String, int] = {}


func _ready() -> void:
	_run()


func _exit_tree() -> void:
	for file: String in DirAccess.get_files_at("user://"):
		if file.begins_with(_prefix.get_file()):
			DirAccess.remove_absolute("user://" + file)


func _run() -> void:
	await get_tree().process_frame
	GameSettings.path = ""
	GameSettings.restore_defaults()
	DisplayServer.window_set_size(Vector2i(1440, 810))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var watch: Watch = Watch.new()
	watch.resume_walk = true
	_voyage = watch.voyage
	# Before it can keep anything, so nobody's own voyage is written over.
	_voyage.tree_entered.connect(func() -> void: watch.voyage.book.prefix = _prefix)
	add_child(watch)
	await watch.voyage.island_ready
	_world = watch.voyage.world
	await FrameSettle.wait(get_tree())
	var hero: Player3D = _world.walk.player
	var at: String = _option("--at", "beach")
	var days: VoyageDays = (watch.voyage as Walk).days
	var spot: Vector3 = WestBay.SHORE
	if PLACES.has(at):
		spot = (days.village.get_node(PLACES[at]) as Node3D).global_position
		# Some are only for a sound, and lie under the grass.
		var ground: float = GroundSnap.height_or_sea(GroundSnap.terrain_in(get_tree()), spot.x, spot.z)
		spot.y = maxf(spot.y, ground) + 0.3
	if at != "lookout":
		# Until the twins set off for the beach, the voyage puts anybody who leaves the den back in it.
		var walk: Walk = watch.voyage as Walk
		walk.hung = true
		walk.stage = Walk.Stage.BEACH
		walk.room.arrange(true, false)
		walk.shoal.settle(true)
		hero.global_position = spot
		hero.reset_motion()
		hero.reset_physics_interpolation()
		hero.camera_rig.look_along(Vector3(0.7, 0.0, 0.7))
	var hour: String = _option("--hour", "")
	if not hour.is_empty():
		days.opening_step = Callable()
		days.go_to(hour.to_int())
		days.clock.pause(self)
	var most: String = _option("--steps", "")
	if not most.is_empty():
		Engine.max_physics_steps_per_frame = most.to_int()
	await _pass(FRAMES)
	var stood: Vector3 = hero.global_position
	if at != "lookout" and stood.distance_to(spot) > STRAYED:
		print("FRAMES the player was moved off the %s, to %s: nothing timed" % [at, stood])
		get_tree().quit(1)
		return
	print("FRAMES the player is at %s" % stood)
	var picture: String = _option("--picture", "")
	if not picture.is_empty():
		get_viewport().get_texture().get_image().save_png(picture)
	var parts: String = _option("--without", "")
	if not parts.is_empty():
		await _time_without(parts.split(","))
		get_tree().quit(0)
		return
	if OS.get_cmdline_user_args().has("--compare"):
		await _compare()
		get_tree().quit(0)
		return
	_watch_the_frame()
	var began: int = Time.get_ticks_usec()
	await _pass(FRAMES)
	_say_the_frame((Time.get_ticks_usec() - began) / 1000.0 / FRAMES)
	_unwatch_the_frame()
	await _say_the_drawing()
	_take_turns()
	await _open_up(watch, _option("--deep", "3").to_int())
	await _by_kind()
	get_tree().quit(0)


# The same view with the wildlife resting and awake, turn about.
func _compare() -> void:
	var frames: Dictionary[bool, PackedFloat64Array] = {true: [], false: []}
	var scripts: Dictionary[bool, PackedFloat64Array] = {true: [], false: []}
	_watch_the_frame()
	for turn: int in 16:
		var rests: bool = turn % 2 == 0
		InSight.is_resting_allowed = rests
		await _pass(6)
		for i: int in 25:
			var before: int = _steps.get("frame scripts", 0) + _steps.get("put off", 0)
			var began: int = Time.get_ticks_usec()
			await get_tree().process_frame
			frames[rests].append((Time.get_ticks_usec() - began) / 1000.0)
			scripts[rests].append((_steps["frame scripts"] + _steps["put off"] - before) / 1000.0)
	_unwatch_the_frame()
	InSight.is_resting_allowed = true
	for rests: bool in [false, true]:
		frames[rests].sort()
		scripts[rests].sort()
		print("FRAMES %s %s: middle frame %.2f ms, scripts and skeletons %.2f ms" % [
				_option("--at", "beach"), "resting" if rests else "awake",
				frames[rests][frames[rests].size() / 2], scripts[rests][scripts[rests].size() / 2]])


# The same view whole and with each of [param parts] gone, turn about. Each turn is set against
# the one beside it, so what drifts over the run falls out. Half the turns came between the two
# numbers in brackets: if they are far apart, don't believe the one before them.
func _time_without(parts: PackedStringArray) -> void:
	var times: int = _option("--times", "1").to_int()
	for part: String in parts:
		_put_in_more(part, times - 1)
	await _pass(FRAMES)
	_watch_the_frame()
	for part: String in parts:
		var frames: PackedFloat64Array = []
		var scripts: PackedFloat64Array = []
		var turns: int = TURNS / parts.size()
		for turn: int in turns:
			var spent: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
			# Which goes first takes turns too.
			for half: int in 2:
				var gone: int = (turn + half) % 2
				_take_out(part, gone == 1)
				await _pass(3)
				var whole: PackedFloat64Array = []
				var ours: PackedFloat64Array = []
				for i: int in EACH:
					var before: int = _script_time()
					var began: int = Time.get_ticks_usec()
					await get_tree().process_frame
					whole.append((Time.get_ticks_usec() - began) / 1000.0)
					ours.append((_script_time() - before) / 1000.0)
				# The middle one, so a single slow frame doesn't speak for the rest.
				whole.sort()
				ours.sort()
				spent[gone] = Vector2(whole[EACH / 2], ours[EACH / 2])
			_take_out(part, false)
			frames.append((spent[0].x - spent[1].x) / times)
			scripts.append((spent[0].y - spent[1].y) / times)
		print("FRAMES %s %s costs %s of the frame, %s in scripts and skeletons" % [
				_option("--at", "beach"), part, _middle(frames), _middle(scripts)])
	_unwatch_the_frame()


func _take_out(part: String, out: bool) -> void:
	var nodes: Array[Node] = get_tree().get_nodes_in_group(_copies_of(part))
	nodes.append(_world.get_node(part))
	for node: Node in nodes:
		(node as Node3D).visible = not out
		node.process_mode = Node.PROCESS_MODE_DISABLED if out else Node.PROCESS_MODE_INHERIT


# Lays [param count] more of [param part] over it, at the same hour of the day.
func _put_in_more(part: String, count: int) -> void:
	var first: Node3D = _world.get_node(part) as Node3D
	for i: int in count:
		var another: Node3D = (load(first.scene_file_path) as PackedScene).instantiate() as Node3D
		another.add_to_group(_copies_of(part))
		first.get_parent().add_child(another)
		another.global_transform = first.global_transform
	if count > 0 and not _option("--hour", "").is_empty():
		get_tree().call_group(Hours.GROUP, &"show_hour", _option("--hour", "").to_int() / 60.0)


func _copies_of(part: String) -> StringName:
	return StringName("timed " + part)


func _middle(of: PackedFloat64Array) -> String:
	of.sort()
	return "%.2f ms (%.2f to %.2f)" % [of[of.size() / 2], of[of.size() / 4], of[of.size() * 3 / 4]]


func _script_time() -> int:
	return _steps.get("physics scripts", 0) + _steps.get("frame scripts", 0) \
			+ _steps.get("put off", 0)


func _option(called: String, otherwise: String) -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = args.find(called)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else otherwise


func _pass(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


func _watch_the_frame() -> void:
	for last: bool in [false, true]:
		var end: Bookend = Bookend.new()
		end.name = "LastOfAll" if last else "FirstOfAll"
		end.process_priority = 1 << 20 if last else -(1 << 20)
		end.process_physics_priority = end.process_priority
		end.passed = func(tick: bool) -> void:
			if last:
				_mark("physics scripts" if tick else "frame scripts")
			else:
				# What came before this is the engine's work, if the frame has had a step already.
				_mark("physics engine" if _ticks > 0 else "between frames")
				_ticks = _ticks + 1 if tick else 0
		add_child(end)
	RenderingServer.frame_pre_draw.connect(_mark.bind("put off"))
	RenderingServer.frame_post_draw.connect(_mark.bind("drawing"))
	for node: Node in get_tree().root.find_children("*", "Skeleton3D", true, false):
		var rig: Skeleton3D = node as Skeleton3D
		rig.skeleton_updated.connect(_on_skeleton.bind(_owner_of(rig)))
	_since = Time.get_ticks_usec()


func _unwatch_the_frame() -> void:
	RenderingServer.frame_pre_draw.disconnect(_mark.bind("put off"))
	RenderingServer.frame_post_draw.disconnect(_mark.bind("drawing"))
	for node: Node in get_tree().root.find_children("*", "Skeleton3D", true, false):
		for link: Dictionary in node.get_signal_connection_list(&"skeleton_updated"):
			var heard: Callable = link["callable"]
			if heard.get_object() == self:
				node.disconnect(&"skeleton_updated", heard)
	for named: String in ["FirstOfAll", "LastOfAll"]:
		get_node(named).free()


func _mark(step: String) -> void:
	var now: int = Time.get_ticks_usec()
	_steps[step] = _steps.get(step, 0) + now - _since
	_since = now
	_last_skeleton = now


# Skeletons are worked out one after another once the scripts are done, so each took about as
# long as it has been since the one before.
func _on_skeleton(whose: String) -> void:
	var now: int = Time.get_ticks_usec()
	_skeletons[whose] = _skeletons.get(whose, 0) + now - _last_skeleton
	_last_skeleton = now


func _owner_of(rig: Node) -> String:
	if not _world.is_ancestor_of(rig):
		return str(rig.name)
	return "/".join(str(_world.get_path_to(rig)).split("/").slice(0, 3))


func _say_the_frame(frame: float) -> void:
	var known: float = 0.0
	print("FRAMES %s, %d steps at most: %.2f ms a frame" % [_option("--at", "beach"),
			Engine.max_physics_steps_per_frame, frame])
	for step: String in STEPS:
		var took: float = _steps.get(step, 0) / 1000.0 / FRAMES
		known += took
		print("FRAMES   %6.2f ms  %s" % [took, step])
	print("FRAMES   %.0f%% of the frame accounted for" % (100.0 * known / frame))
	_say("skeletons, after the scripts", _skeletons)


# What the drawing is made of, and what it comes down to with parts of the world held still.
func _say_the_drawing() -> void:
	var view: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var people: Array[Node] = [_world.get_node(^"Islanders")]
	var animated: Array[Node] = _world.find_children("*", "AnimationMixer", true, false)
	var all: Array[Node] = [_world]
	var held: Dictionary[String, Array] = {
		"as it is": [], "villagers held still": people, "all clips held still": animated,
		"as it is again": [], "the whole world held still": all}
	for label: String in held:
		var modes: Array[Node.ProcessMode] = []
		for node: Node in held[label]:
			modes.append(node.process_mode)
			node.process_mode = Node.PROCESS_MODE_DISABLED
		await _pass(8)
		var sums: PackedFloat64Array = [0.0, 0.0, 0.0, 0.0]
		var started: Array[int] = [0]
		var start: Callable = func() -> void: started[0] = Time.get_ticks_usec()
		var end: Callable = func() -> void: sums[0] += (Time.get_ticks_usec() - started[0]) / 1000.0
		RenderingServer.frame_pre_draw.connect(start)
		RenderingServer.frame_post_draw.connect(end)
		for i: int in 40:
			await get_tree().process_frame
			sums[1] += RenderingServer.get_frame_setup_time_cpu()
			sums[2] += RenderingServer.viewport_get_measured_render_time_cpu(view)
			sums[3] += RenderingServer.viewport_get_measured_render_time_gpu(view)
		RenderingServer.frame_pre_draw.disconnect(start)
		RenderingServer.frame_post_draw.disconnect(end)
		print("FRAMES drawing %6.2f ms (getting ready %.2f, the view %.2f; graphics card %.2f)  %s" % [
				sums[0] / 40.0, sums[1] / 40.0, sums[2] / 40.0, sums[3] / 40.0, label])
		for i: int in modes.size():
			var node: Node = held[label][i]
			node.process_mode = modes[i]


# Has everything of one kind take its turn together, with a stopwatch after each kind. Last of
# all, as it changes the order things are updated in.
func _by_kind() -> void:
	var kinds: Dictionary[String, int] = {}
	var count: Dictionary[String, int] = {}
	for node: Node in get_tree().root.find_children("*", "", true, false):
		if not node.can_process() or not (node.is_processing() or node.is_processing_internal() \
				or node.is_physics_processing() or node.is_physics_processing_internal()):
			continue
		var script: Script = node.get_script()
		var kind: String = node.get_class()
		if script != null:
			kind = script.resource_path.trim_prefix("res://") if not script.resource_path.is_empty() \
					else "a class inside a script"
		if not kinds.has(kind):
			kinds[kind] = kinds.size() + 1
		count[kind] = count.get(kind, 0) + 1
		node.process_priority = kinds[kind] * 2
		node.process_physics_priority = kinds[kind] * 2
	_kind_clock("", 1)
	for kind: String in kinds:
		_kind_clock("%s (%d)" % [kind, count[kind]], kinds[kind] * 2 + 1)
	await _pass(10)
	Stopwatch.spent.clear()
	Stopwatch.ticked.clear()
	await _pass(FRAMES)
	_say("by kind, frame scripts", Stopwatch.spent)
	_say("by kind, physics scripts", Stopwatch.ticked)


func _kind_clock(after: String, turn: int) -> void:
	var clock: Stopwatch = _clock(self, 0, after)
	clock.process_priority = turn
	clock.process_physics_priority = turn


func _say(title: String, book: Dictionary[String, int]) -> void:
	var total: int = 0
	var names: Array[String] = []
	for named: String in book:
		total += book[named]
		names.append(named)
	names.sort_custom(func(a: String, b: String) -> bool: return book[a] > book[b])
	print("FRAMES %s: %.2f ms a frame" % [title, total / 1000.0 / FRAMES])
	for named: String in names.slice(0, _option("--listed", "20").to_int()):
		print("FRAMES   %6.2f ms  %s" % [book[named] / 1000.0 / FRAMES, named])


# Has everything take its turn in the order of the tree, so that nothing asked to go early or late
# is missed by the stopwatch round its parent.
func _take_turns() -> void:
	for node: Node in get_tree().root.find_children("*", "", true, false):
		node.process_priority = 0
		node.process_physics_priority = 0


# Times each child of [param top], then the children of the dearest, and so on down.
func _open_up(top: Node, levels: int) -> void:
	var open: Array[Node] = [top]
	for level: int in levels:
		Stopwatch.spent.clear()
		Stopwatch.ticked.clear()
		var clocks: Array[Stopwatch] = []
		var named: Dictionary[String, Node] = {}
		for parent: Node in open:
			clocks.append(_clock(parent, 0, ""))
			for child: Node in parent.get_children():
				if child is Stopwatch:
					continue
				var path: String = str(top.get_path_to(child))
				named[path] = child
				clocks.append(_clock(parent, child.get_index() + 1, path))
		await _pass(10)
		Stopwatch.spent.clear()
		Stopwatch.ticked.clear()
		await _pass(FRAMES)
		_say("level %d, frame scripts" % (level + 1), Stopwatch.spent)
		_say("level %d, physics scripts" % (level + 1), Stopwatch.ticked)
		for clock: Stopwatch in clocks:
			if is_instance_valid(clock):
				clock.free()
		var dear: Array[String] = named.keys()
		dear.sort_custom(func(a: String, b: String) -> bool: return _cost(a) > _cost(b))
		open.clear()
		for path: String in dear.slice(0, OPENED):
			if is_instance_valid(named[path]) and named[path].get_child_count() > 0:
				open.append(named[path])


func _cost(path: String) -> int:
	return Stopwatch.spent.get(path, 0) + Stopwatch.ticked.get(path, 0)


func _clock(parent: Node, at: int, after: String) -> Stopwatch:
	var clock: Stopwatch = Stopwatch.new()
	clock.after = after
	parent.add_child(clock)
	parent.move_child(clock, at)
	return clock
