extends GameTestSuite
## Reproducibility mode (#599): off unless asked for, and the same seed for the
## same thing when it's on.


func after_test() -> void:
	Seeding.off()


func test_is_off_by_default_and_every_shuffle_differs() -> void:
	var node: Node = _node("Gull")

	assert_bool(Seeding.is_on()).is_false()
	assert_int(Seeding.seed_for(node, &"gull")).is_equal(0)
	assert_int(Seeding.new_rng(node, &"gull").seed) \
			.is_not_equal(Seeding.new_rng(node, &"gull").seed)


func test_the_same_master_seed_gives_the_same_rolls_again() -> void:
	var node: Node = _node("Gull")
	Seeding.use(7)
	var first: int = Seeding.new_rng(node, &"gull").randi()
	var global_first: int = randi()
	Seeding.use(7)

	assert_int(Seeding.new_rng(node, &"gull").randi()).is_equal(first)
	assert_int(randi()).is_equal(global_first)


func test_each_site_and_master_seed_has_its_own_rolls() -> void:
	var gull: Node = _node("Gull")
	var tern: Node = _node("Tern")
	Seeding.use(7)
	var seed_of_gull: int = Seeding.seed_for(gull, &"gull")

	assert_int(Seeding.seed_for(tern, &"gull")).is_not_equal(seed_of_gull)
	assert_int(Seeding.seed_for(gull, &"waits")).is_not_equal(seed_of_gull)
	Seeding.use(8)
	assert_int(Seeding.seed_for(gull, &"gull")).is_not_equal(seed_of_gull)


func test_a_node_the_engine_named_is_known_by_its_place() -> void:
	var parent: Node = _node("Ship")
	var unnamed: Node = Node.new()
	parent.add_child(unnamed)

	assert_str(Seeding.key_of(unnamed, &"spray")).ends_with("/Ship/Node#0")


func test_reads_the_seed_from_the_command_line() -> void:
	Seeding.begin_from_args(PackedStringArray(["--scene", "res://a.tscn"]))
	assert_bool(Seeding.is_on()).is_false()

	Seeding.begin_from_args(PackedStringArray(["--repro-seed=12"]))
	assert_int(Seeding.master()).is_equal(12)

	Seeding.begin_from_args(PackedStringArray(["--repro-seed", "13"]))
	assert_int(Seeding.master()).is_equal(13)


func test_a_seed_that_is_not_a_whole_number_is_refused() -> void:
	for args: PackedStringArray in [PackedStringArray(["--repro-seed=abc"]),
			PackedStringArray(["--repro-seed="]), PackedStringArray(["--repro-seed=1.5"]),
			PackedStringArray(["--repro-seed"]),
			PackedStringArray(["--repro-seed", "--ticks"])]:
		assert_str(Seeding.begin_from_args(args)).override_failure_message(str(args)) \
				.contains("needs a whole number")
		assert_bool(Seeding.is_on()).is_false()


func test_a_good_seed_or_none_is_no_problem() -> void:
	assert_str(Seeding.problem_in(PackedStringArray(["--scene", "res://a.tscn"]))).is_empty()
	assert_str(Seeding.begin_from_args(PackedStringArray(["--repro-seed=-3"]))).is_empty()
	assert_int(Seeding.master()).is_equal(-3)


func test_a_flame_wavers_the_same_both_times() -> void:
	Seeding.use(3)
	var first: float = _waver_of_a_new_flame()
	Seeding.use(3)

	assert_float(_waver_of_a_new_flame()).is_equal(first)
	Seeding.use(4)
	assert_float(_waver_of_a_new_flame()).is_not_equal(first)


func test_making_a_flame_leaves_the_shared_stream_alone() -> void:
	Seeding.use(3)
	var untouched: int = randi()
	Seeding.use(3)

	_waver_of_a_new_flame()
	var candle: CandleFlame = auto_free(CandleFlame.new())
	add_child(candle)
	remove_child(candle)

	assert_int(randi()).is_equal(untouched)


func test_a_rod_gets_its_bite_at_the_same_moment_both_times() -> void:
	Seeding.use(3)
	var first: int = _ticks_until_a_bite()
	Seeding.use(3)

	assert_int(_ticks_until_a_bite()).is_equal(first)
	Seeding.use(4)
	assert_int(_ticks_until_a_bite()).is_not_equal(first)


func test_the_clock_counts_physics_ticks_while_it_is_on() -> void:
	Seeding.use(1)
	var before: float = Seeding.seconds()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for tick: int in 30:
		await tree.physics_frame

	assert_float(Seeding.seconds() - before) \
			.is_equal_approx(30.0 / Engine.physics_ticks_per_second, 0.0001)


# Casts a rod put out just now and counts sixtieths of a second to the bite.
func _ticks_until_a_bite() -> int:
	var rod: PackedScene = load("res://scenes/prototype/props/fishing_spot.tscn")
	var spot: FishingSpot = rod.instantiate() as FishingSpot
	auto_free(spot)
	spot.name = "Rod"
	add_child(spot)
	spot.line.cast()
	var ticks: int = 0
	while spot.line.state == FishingLine.State.WAITING and ticks < 100000:
		spot.line.step(1.0 / 60.0, true)
		ticks += 1
	remove_child(spot)
	return ticks


# How bright a flame made just now is a second on.
func _waver_of_a_new_flame() -> float:
	var flame: Flicker = Flicker.new()
	auto_free(flame)
	flame.name = "Candle"
	add_child(flame)
	var energy: float = flame.energy_at(1.3)
	remove_child(flame)
	return energy


func _node(node_name: String) -> Node:
	var node: Node = Node.new()
	auto_free(node)
	node.name = node_name
	add_child(node)
	return node
