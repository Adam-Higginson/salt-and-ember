extends GameTestSuite
## The per-tick state trace and its comparison (#599): equal runs compare the
## same, and a difference is reported at its first tick.

const KNIFE: HandTool = preload("res://data/tools/chefs_knife.tres")
const TOMATO: Item = preload("res://data/items/tomato.tres")

var _folder: String = ""


func before_test() -> void:
	# user:// is shared by every copy of Godot running, so the folder is ours.
	_folder = "user://trace_test_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(_folder)


func after_test() -> void:
	for file: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)


func test_records_where_a_body_is_on_every_tick() -> void:
	var path: String = await _record("run.jsonl", 5, 1.0)
	var lines: PackedStringArray = FileAccess.get_file_as_string(path).strip_edges().split("\n")

	assert_int(lines.size()).is_greater_equal(6)
	var last: Dictionary = JSON.parse_string(lines[lines.size() - 1])
	var nodes: Dictionary = last["nodes"]
	assert_array(nodes.keys()).has_size(1)
	var body: Dictionary = nodes.values()[0]
	assert_array(body.keys()).contains(["position", "velocity", "on_floor", "hits"])


func test_two_runs_that_move_alike_compare_the_same() -> void:
	var first: String = await _record("a.jsonl", 8, 1.0)
	var second: String = await _record("b.jsonl", 8, 1.0)

	var found: Dictionary = TraceCompare.compare(first, second)

	assert_bool(found["same"]).is_true()
	assert_int(found["ticks"]).is_equal(8)


func test_reports_the_first_tick_that_differs_and_what_differs() -> void:
	var first: String = _write("a.jsonl", [1.0, 2.0, 3.0])
	var second: String = _write("b.jsonl", [1.0, 2.5, 3.5])

	var found: Dictionary = TraceCompare.compare(first, second)

	assert_bool(found["same"]).is_false()
	assert_int(found["tick"]).is_equal(1)
	assert_str(found["report"]).contains("nodes.Player.x: 2.0 | 2.5")


func test_a_shorter_run_is_not_the_same() -> void:
	var first: String = _write("a.jsonl", [1.0, 2.0])
	var second: String = _write("b.jsonl", [1.0])

	var found: Dictionary = TraceCompare.compare(first, second)

	assert_bool(found["same"]).is_false()
	assert_int(found["tick"]).is_equal(1)


func test_headers_that_differ_are_noted_but_the_ticks_decide() -> void:
	var first: String = _write("a.jsonl", [1.0], 1)
	var second: String = _write("b.jsonl", [1.0], 2)

	var found: Dictionary = TraceCompare.compare(first, second)

	assert_bool(found["same"]).is_true()
	assert_str(found["report"]).contains("seed: 1.0 | 2.0")


func test_two_empty_runs_prove_nothing() -> void:
	var first: String = _write("a.jsonl", [])
	var second: String = _write("b.jsonl", [])

	assert_bool(TraceCompare.compare(first, second)["same"]).is_false()


func test_follows_the_scene_the_game_changes_to() -> void:
	var tree: SceneTree = get_tree()
	var before: Node = tree.current_scene
	var first: Node = _world("First", "Early")
	tree.root.add_child(first)
	tree.current_scene = first
	var trace: StateTrace = StateTrace.new()
	var path: String = _folder.path_join("change.jsonl")
	trace.open(first, path)
	add_child(trace)
	while trace.ticks_written() < 2:
		await tree.process_frame

	first.free()
	var second: Node = _world("Second", "Late")
	tree.root.add_child(second)
	tree.current_scene = second
	var changed_at: int = trace.ticks_written()
	while trace.ticks_written() < changed_at + 2:
		await tree.process_frame
	trace.close()

	var lines: PackedStringArray = FileAccess.get_file_as_string(path).strip_edges().split("\n")
	var last: Dictionary = JSON.parse_string(lines[lines.size() - 1])
	var nodes: Dictionary = last["nodes"]
	tree.current_scene = before
	second.free()
	remove_child(trace)
	trace.free()
	assert_int(nodes.size()).is_equal(1)
	assert_str(str(nodes.keys()[0])).contains("Late")


func test_carried_things_keep_their_slots_and_the_selection() -> void:
	var toolbar: Toolbar = auto_free(Toolbar.new())
	var other: Toolbar = auto_free(Toolbar.new())
	toolbar.add(ItemInstance.new(TOMATO))
	other.add_tool(KNIFE)
	other.add(ItemInstance.new(TOMATO))

	var first: Dictionary = StateTrace.carried_by(toolbar)
	var second: Dictionary = StateTrace.carried_by(other)

	assert_bool(first == second).is_false()
	assert_int(second["selected"]).is_equal(1)
	var slots: PackedStringArray = second["carried"]
	assert_str(slots[1]).is_equal("tomato")
	other.select(0)
	assert_int(StateTrace.carried_by(other)["selected"]).is_equal(0)


func _world(name_of_world: String, name_of_body: String) -> Node3D:
	var world: Node3D = Node3D.new()
	world.name = name_of_world
	var body: CharacterBody3D = CharacterBody3D.new()
	body.name = name_of_body
	world.add_child(body)
	return world


# Records [param ticks] ticks of one body moving along x at [param speed].
func _record(file: String, ticks: int, speed: float) -> String:
	var world: Node3D = Node3D.new()
	world.name = "World"
	var body: CharacterBody3D = CharacterBody3D.new()
	body.name = "Walker"
	body.velocity = Vector3(speed, 0.0, 0.0)
	world.add_child(body)
	add_child(world)
	var trace: StateTrace = StateTrace.new()
	var path: String = _folder.path_join(file)
	assert_bool(trace.open(world, path)).is_true()
	add_child(trace)
	while trace.ticks_written() < ticks:
		await get_tree().process_frame
	trace.close()
	remove_child(trace)
	trace.free()
	remove_child(world)
	world.free()
	return path


# A trace written by hand, one tick for each place.
func _write(file: String, places: Array, master_seed: int = 1) -> String:
	var path: String = _folder.path_join(file)
	var out: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	out.store_line(StateTrace.to_line({"seed": master_seed}))
	for tick: int in places.size():
		out.store_line(StateTrace.to_line({"tick": tick,
				"nodes": {"Player": {"x": places[tick]}}}))
	out.close()
	return path
