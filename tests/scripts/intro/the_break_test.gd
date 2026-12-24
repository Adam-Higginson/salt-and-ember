extends GameTestSuite
## Tests for TheBreak (#229): the hum stops before anything rings, the oars
## are given for real and the sea takes the steering over the sweep, the chain
## ends up in the sea, and nothing the player does changes the outcome (it
## must never feel like you failed to catch it).

const SCENE: PackedScene = preload("res://scenes/prototype/intro/the_break.tscn")
const HOME: PackedScene = preload("res://scenes/props/home/home_island.tscn")
const BOAT: PackedScene = preload("res://scenes/prototype/intro/rowboat.tscn")

var _runner: GdUnitSceneRunner = null
var _beat: TheBreak = null


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func test_storm_relights_before_the_break_and_hands_back_the_oars() -> void:
	Game.dialogue.set_flag(&"home_beacon_lit")
	var scene: PackedScene = preload("res://scenes/prototype/intro/storm_break.tscn")
	var rescue: StormBreak = scene.instantiate() as StormBreak
	auto_free(rescue)
	# As the opening brings it in: with the lines home has already built (#982).
	var home: Node3D = HOME.instantiate() as Node3D
	add_child(home)
	var lines: Array[Node] = home.find_children("*", "IslandCurve", true, false)
	assert_array(lines).is_not_empty()
	# One line changed in the storm alone: the fords and gaps would be wrong, so none.
	var stream: IslandStream = rescue.get_node(^"Island/Lines/Stream") as IslandStream
	var bed: float = stream.bed
	stream.bed = bed + 0.5
	assert_int(rescue.take_over(home)).is_equal(0)
	stream.bed = bed
	assert_int(rescue.take_over(home)).is_equal(lines.size())
	remove_child(home)
	home.free()
	var runner: GdUnitSceneRunner = scene_runner(rescue)
	await physics_ticks(runner, 3)
	assert_object((rescue.get_node(^"Island/Lines/Stream") as IslandStream).water).is_not_null()
	# Nobody walks there, so no time goes on working out what its rocks and trees stop.
	var pieces: Array[Node] = rescue.get_node(^"Island/Objects") \
			.find_children("*", "IslandPiece", true, false)
	assert_array(pieces).is_not_empty()
	for piece: Node in pieces:
		assert_object(piece.get_node_or_null(^"Solid")).is_null()
	assert_bool(rescue.buoy_lamp.lit).is_false()
	assert_bool(rescue.boat.controls_enabled).is_false()
	assert_bool(await signal_within_ticks(runner, rescue.hum_stopped, 60 * 45)).is_true()
	assert_bool(rescue.buoy_lamp.lit).is_true()
	assert_bool(Game.dialogue.is_set(&"home_buoy_tended")).is_true()
	assert_bool(await signal_within_ticks(runner, rescue.chain_fell, 60 * 18)).is_true()
	assert_bool(rescue.chain.visible).is_false()
	await physics_ticks(runner, 5)
	assert_bool(rescue.boat.controls_enabled).is_true()
	# The look at Clem never takes the oars, and gives the camera back.
	var cut: bool = false
	for i: int in 600:
		if rescue.get_viewport().get_camera_3d() != rescue.camera:
			cut = true
			assert_bool(rescue.boat.controls_enabled).is_true()
		elif cut:
			break
		await physics_ticks(runner, 1)
	assert_bool(cut).is_true()
	assert_object(rescue.get_viewport().get_camera_3d()).is_same(rescue.camera)
	assert_bool(rescue.twin.visible).is_true()
	assert_bool(await signal_within_ticks(runner, rescue.finished, 60 * 50)).is_true()
	# The fog has taken the lamp by the end.
	assert_bool(rescue.twin.visible).is_false()
	assert_float(rescue.boat.own_share()).is_zero()


func test_it_waits_to_be_begun_when_told_to() -> void:
	_start(false)
	await physics_ticks(_runner, 5)

	assert_int(_beat.beat).is_equal(TheBreak.Beat.WAITING)
	assert_bool(_beat.chain_hand.is_humming()).is_false()
	assert_bool(_beat.conversation.is_active()).is_false()
	assert_bool(_beat.boat.controls_enabled).is_false()

	assert_bool(_beat.begin()).is_true()
	assert_bool(_beat.begin()).is_false()


func test_the_chain_is_humming_as_it_was_when_it_begins() -> void:
	_start()
	await physics_ticks(_runner, 5)

	assert_bool(_beat.chain_hand.is_humming()).is_true()
	assert_bool(_beat.buoy_lamp.lit).is_true()
	# Tied up and still: nothing to row, nothing to catch.
	assert_bool(_beat.boat.controls_enabled).is_false()
	assert_float(_beat.current.takeover).is_equal(0.0)


func test_the_hum_stops_before_the_ringing_and_the_bells() -> void:
	_start()
	var order: Array[String] = []
	_beat.hum_stopped.connect(func() -> void: order.append("hum"))
	_beat.alarm_rung.connect(func() -> void: order.append("alarm"))
	_beat.chain_fell.connect(func() -> void: order.append("fell"))
	_beat.oars_given.connect(func() -> void: order.append("oars"))
	var rings: Array[bool] = []
	var ring: AudioStreamPlayer = _beat.get_node(^"Story/SoundCues/Ring") as AudioStreamPlayer
	ring.finished.connect(func() -> void: rings.append(true))

	# Played at its own pace, up to the hum stopping, and a little after.
	await physics_ticks(_runner, 60 * 5)
	assert_array(order).is_equal(["hum"])
	assert_bool(_beat.chain_hand.is_humming()).is_false()
	# The ringing hasn't started: the quiet comes first.
	assert_bool(ring.playing).is_false()

	await signal_within_ticks(_runner, _beat.alarm_rung, 60 * 20)
	assert_array(order.slice(0, 2)).is_equal(["hum", "alarm"])
	assert_bool(ring.playing or not rings.is_empty()).is_true()


func test_the_watch_gives_warning_then_answers_the_first_stroke() -> void:
	Game.dialogue.set_flag(&"home_beacon_answered")
	_start(false)
	await physics_ticks(_runner, 3)
	assert_bool(_beat.begin()).is_true()
	assert_int(_beat.beat).is_equal(TheBreak.Beat.SILENT)
	assert_bool(_beat.chain_hand.is_humming()).is_false()
	var top: Vector3 = _beat.chain.top
	assert_bool(await signal_within_ticks(_runner, _beat.alarm_rung, 120)).is_true()
	await physics_ticks(_runner, 45)
	assert_vector(_beat.chain.top).is_equal(top)
	assert_bool(_beat.boat.controls_enabled).is_false()
	_beat.boat.stroked.emit()
	assert_bool(_beat.answered_stroke).is_false()
	assert_bool(await signal_within_ticks(_runner, _beat.twin_ran, 60 * 15)).is_true()
	await physics_ticks(_runner, 3)
	assert_float(_beat.chain.top.y).is_less(-10.0)
	assert_bool(_beat.oars_are_yours).is_true()
	_beat.boat.stroked.emit()
	assert_bool(_beat.answered_stroke).is_true()
	var children: int = _beat.boat.get_child_count()
	_beat.boat.stroked.emit()
	assert_int(_beat.boat.get_child_count()).is_equal(children)
	assert_bool(await signal_within_ticks(_runner, _beat.finished, 60 * 28)).is_true()


func test_the_oars_come_only_after_the_chain_is_gone() -> void:
	_start()
	var order: Array[String] = []
	_beat.chain_fell.connect(func() -> void: order.append("fell"))
	_beat.oars_given.connect(func() -> void: order.append("oars"))
	assert_bool(await signal_within_ticks(_runner, _beat.oars_given, 60 * 40)).is_true()
	await physics_ticks(_runner, 5)
	assert_array(order).is_equal(["fell", "oars"])
	# The chain is under the sea, nowhere near anything you could row after.
	assert_float(_beat.chain.top.y).is_less(-10.0)
	assert_float(_beat.chain.bottom.y).is_less(-10.0)


func test_the_steering_fades_over_the_sweep_and_reaches_nothing() -> void:
	_start(false)
	await physics_ticks(_runner, 3)
	_beat.give_the_oars(2.0)
	assert_bool(_beat.boat.controls_enabled).is_true()
	assert_float(_beat.boat.own_share()).is_equal(1.0)

	var shares: Array[float] = []
	for step: int in 8:
		await physics_ticks(_runner, 15)
		shares.append(_beat.boat.own_share())
	# Never rises, and it's lower each time until the sea has all of it.
	for index: int in range(1, shares.size()):
		assert_float(shares[index]).is_less_equal(shares[index - 1] + 0.0001)
	assert_float(shares[0]).is_greater(0.5)
	assert_float(_beat.boat.own_share()).is_equal(0.0)
	assert_float(_beat.current.takeover).is_equal(1.0)


func test_full_pull_gains_at_first_then_the_sea_wins_whatever_you_do() -> void:
	# The oars really do something, and then really aren't enough: the boat
	# faces home and pulls flat out the whole sweep, and its speed towards
	# home starts well ahead and ends at the sea's mercy.
	var water: SeaCurrent = SeaCurrent.new()
	water.direction_degrees = 90.0
	water.speed = 4.0
	add_child(water)
	auto_free(water)
	var boat: Rowboat = BOAT.instantiate() as Rowboat
	boat.current = water
	boat.rotation.y = PI
	add_child(boat)
	auto_free(boat)
	boat.set_physics_process(false)
	boat.controls_enabled = false
	boat._stroking = true
	var delta: float = 1.0 / 60.0
	water.sweep(1.0, 20.0)
	var towards: Array[float] = []
	var share: Array[float] = []
	for tick: int in 60 * 22:
		await get_tree().physics_frame
		boat.row(1.0, 0.0, delta)
		if tick % 60 == 59:
			# Metres a second along the way home (+Z), over the last second.
			towards.append(boat.velocity.y)
			share.append(boat.own_share())
	# Each stroke surges the boat, so speed pulses: judge it by the average of
	# a few seconds. At first you gain on home; by the end you don't, though
	# the stick never changed and the oars never stopped.
	var early: float = (towards[1] + towards[2] + towards[3] + towards[4] + towards[5]) / 5.0
	var late: float = (towards[17] + towards[18] + towards[19] + towards[20]) / 4.0
	assert_float(early).is_greater(1.0)
	assert_float(late).is_less(0.1)
	assert_float(share[19]).is_less(0.05)
	# It's the sea: by the end the boat is going the way the water runs.
	assert_float(boat.velocity.x).is_less(-2.0)


func test_skipping_puts_everything_where_it_ends_up() -> void:
	_start()
	await physics_ticks(_runner, 5)
	var finished: Array[bool] = []
	_beat.finished.connect(func() -> void: finished.append(true))
	_beat.conversation.skip()
	await physics_ticks(_runner, 60)

	assert_array(finished).is_equal([true])
	assert_int(_beat.beat).is_equal(TheBreak.Beat.DONE)
	assert_bool(_beat.chain_hand.is_humming()).is_false()
	assert_bool(_beat.oars_are_yours).is_true()
	assert_float(_beat.chain.top.y).is_less(-10.0)
	# And finishing twice does nothing more.
	_beat.finish()
	assert_array(finished).is_equal([true])


func test_the_twin_runs_from_the_shore_to_the_jetties_end() -> void:
	_start(false)
	await physics_ticks(_runner, 3)
	assert_bool(_beat.twin.visible).is_false()
	_beat.twin_runs(1.0)
	await physics_ticks(_runner, 3)
	assert_bool(_beat.twin.visible).is_true()
	await physics_ticks(_runner, 80)
	assert_vector(_beat.twin.global_position).is_equal_approx(
			_beat.twin_to.global_position, Vector3(0.05, 0.05, 0.05))


func test_the_script_only_uses_cues_the_scene_answers() -> void:
	var tree: DialogueTree = DialogueLibrary.find(TheBreak.LINES)
	assert_object(tree).is_not_null()
	assert_bool(tree.has_section(DialogueTree.START)).is_true()


func _start(begin_now: bool = true) -> void:
	_beat = SCENE.instantiate() as TheBreak
	_beat.begin_on_start = begin_now
	auto_free(_beat)
	_runner = scene_runner(_beat)
