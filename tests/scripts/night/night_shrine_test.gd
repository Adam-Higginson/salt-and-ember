extends GameTestSuite
## Nobody can lose Clem at the stone, and stopping the scene anywhere gives the
## player back.

const SCENE_FILE: String = "res://scenes/prototype/intro/home_waters.tscn"
const Pull = preload("res://scripts/night/shrine_pull.gd")
const Night = preload("res://scripts/night/night.gd")
const Shrine = preload("res://scripts/night/night_shrine.gd")
const Follows = preload("res://scripts/night/clem_follows.gd")
const Tether = preload("res://scripts/night/night_tether.gd")
const Route = preload("res://scripts/night/night_route.gd")

var _runner: GdUnitSceneRunner
var _world: HomeWaters
var _walk: HomeWalk
var _night: Night


func after_test() -> void:
	Input.action_release(&"interact")
	Game.dialogue.reset()


func _ashore() -> void:
	Game.dialogue.reset()
	_world = (load(SCENE_FILE) as PackedScene).instantiate() as HomeWaters
	_world.title.enabled = true
	_world.title.settle_seconds = 0.1
	_world.title.pullback_seconds = 0.4
	_world.title.lettering_fade = 0.05
	_walk = _world.get_node(^"Walk") as HomeWalk
	_walk.hold_seconds = 0.5
	_walk.view_talk = &""
	_walk.hand_over_seconds = 0.3
	auto_free(_world)
	_runner = scene_runner(_world)
	hold_islanders_still(_world)
	_night = _world.get_node(^"Night") as Night
	# The night keeps a checkpoint in the player's own folder: not from a test.
	_night.shrine.rescued.disconnect(_night._rescued)
	await physics_ticks(_runner, 2)
	_world.title.press()
	_world.title.choice.choose(PlayerLook.Body.BOY)
	await wait_for_signal(_walk.came_ashore, 8.0)
	await physics_ticks(_runner, 2)


# Taps through the lines and the prompt until the scene reaches [param beat].
func _play_to(beat: Shrine.ShrineBeat) -> bool:
	for i: int in 1800:
		if _night.shrine.stage == beat:
			Input.action_release(&"interact")
			return true
		if i % 12 == 0:
			_runner.simulate_action_press("interact")
		elif i % 12 == 6:
			_runner.simulate_action_release("interact")
		await physics_ticks(_runner, 1)
	return false


# A shot or a bone misnamed in a re-bake would only leave the hands open.
func test_the_grip_covers_every_held_shot_for_either_twin() -> void:
	for shot: StringName in [&"catch", &"brace", &"hold", &"free"]:
		var recorded: Animation = Pull.FILM.get_animation(shot)
		for twin: String in ["boy", "girl"]:
			var held: StringName = StringName("%s_%s" % [shot, twin])
			assert_bool(Pull.GRIP.has_animation(held)).is_true()
			var grip: Animation = Pull.GRIP.get_animation(held)
			for track: int in grip.get_track_count():
				assert_int(recorded.find_track(grip.track_get_path(track),
						Animation.TYPE_ROTATION_3D)).is_greater_equal(0)


func test_letting_go_slows_the_pull_but_never_loses_her() -> void:
	var seconds: Array[float] = [0.0, 0.0]
	for holding: int in 2:
		var pull: Pull = Pull.new()
		add_child(pull)
		auto_free(pull)
		var camera: Camera3D = Camera3D.new()
		add_child(camera)
		auto_free(camera)
		var ends: Array[int] = []
		pull.held_on.connect(func() -> void: ends.append(1))
		pull.ready_up(null, null, Transform3D.IDENTITY)
		pull.begin(camera)
		pull.set_process(false)
		while pull.playing and seconds[holding] < 60.0:
			pull.advance(1.0 / 30.0, holding == 1)
			seconds[holding] += 1.0 / 30.0
		assert_int(ends.size()).is_equal(1)
		pull.stop()
		assert_object(camera.attributes).is_null()
		# Their hands only slide while nobody is hauling.
		assert_bool(pull.give > 0.0).is_equal(holding == 0)
	assert_float(seconds[0]).is_greater(seconds[1])


func test_stopping_in_the_pull_frees_the_player_and_keeps_clem() -> void:
	await _ashore()
	_night.shrine.begin()
	assert_bool(_walk.player.controls_enabled).is_false()
	assert_bool(await _play_to(Shrine.ShrineBeat.PULL)).is_true()
	await physics_ticks(_runner, 20)
	_night.shrine.reset()
	await physics_ticks(_runner, 3)
	assert_bool(_walk.player.controls_enabled).is_true()
	assert_bool(duellist_of(_walk.player).is_processing()).is_true()
	assert_object(_world.get_viewport().get_camera_3d()).is_same(_walk.player.camera_rig.camera)
	assert_bool((_world.get_node(^"Islanders/Twin") as Crewmate).is_present()).is_true()


func test_the_second_hum_comes_by_itself_and_the_clear_air_goes_with_them() -> void:
	await _ashore()
	var shrine: Shrine = _night.shrine
	var glass: ShaderMaterial = (_walk.player.get_node(^"LanternSpirit") as LanternSpirit) \
			.face().get_node(^"Glass").get(&"material_override")
	var drawn: int = glass.render_priority
	shrine.begin()
	assert_bool(await _play_to(Shrine.ShrineBeat.PULL)).is_true()
	while shrine._pull.playing:
		shrine._pull.advance(0.1, true)
	# Nobody touches the button.
	assert_bool(await _comes(Shrine.ShrineBeat.AGAIN, 5.0)).is_true()
	assert_bool(await _comes(Shrine.ShrineBeat.RESCUE, Shrine.PATIENCE + 2.0)).is_true()
	shrine._finish()
	await physics_ticks(_runner, 2)
	assert_bool(_walk.player.controls_enabled).is_true()
	assert_int(glass.render_priority).is_equal(drawn)
	var ring: Node3D = shrine._kept
	assert_bool(is_instance_valid(ring)).is_true()
	shrine.reset()
	await physics_ticks(_runner, 2)
	assert_bool(is_instance_valid(ring)).is_false()


func _comes(beat: Shrine.ShrineBeat, seconds: float) -> bool:
	for i: int in ceili(seconds * 60.0):
		if _night.shrine.stage == beat:
			return true
		await physics_ticks(_runner, 1)
	return false


func test_she_keeps_up_on_the_path_down_from_the_stone() -> void:
	await _ashore()
	var twin: Crewmate = _world.get_node(^"Islanders/Twin") as Crewmate
	var player: Player3D = _walk.player
	var path: PackedVector3Array = Route.to_stone(_world)
	path.reverse()
	var way: Curve3D = Curve3D.new()
	for point: Vector3 in path:
		way.add_point(point)
	var ground: Terrain3D = GroundSnap.terrain_in(_world.get_tree())
	player.controls_enabled = false
	_put(player, way, ground, 0.0)
	await physics_ticks(_runner, 5)
	_night.companion.appear(way.sample_baked(1.0) - way.sample_baked(0.0))
	var worst: float = 0.0
	for i: int in 900:
		_put(player, way, ground, i * 4.0 / 60.0)
		_night.companion.step(1.0 / 60.0, false)
		await physics_ticks(_runner, 1)
		worst = maxf(worst, twin.global_position.distance_to(player.global_position))
	assert_float(worst).is_less(Follows.LOST)
	for i: int in 180:
		_night.companion.step(1.0 / 60.0, false)
		await physics_ticks(_runner, 1)
	assert_float(twin.global_position.distance_to(player.global_position)) \
			.is_less(Follows.FAR + 0.5)


func test_she_comes_along_while_the_next_foe_is_only_waiting() -> void:
	await _ashore()
	var twin: Crewmate = _world.get_node(^"Islanders/Twin") as Crewmate
	var player: Player3D = _walk.player
	var path: PackedVector3Array = Route.to_stone(_world)
	path.reverse()
	var way: Curve3D = Curve3D.new()
	for point: Vector3 in path:
		way.add_point(point)
	var ground: Terrain3D = GroundSnap.terrain_in(_world.get_tree())
	_put(player, way, ground, 0.0)
	_night.companion.appear(way.sample_baked(1.0) - way.sample_baked(0.0))
	_night.fights.start_hollow()
	_night.part = Night.Part.DOOR
	assert_bool(player.controls_enabled).is_true()
	for i: int in 420:
		_put(player, way, ground, i * 4.0 / 60.0)
		await physics_ticks(_runner, 1)
	assert_int(_night.fights.phase).is_equal(Night.Encounters.Phase.LISTEN)
	assert_float(twin.global_position.distance_to(player.global_position)) \
			.is_less(Follows.LOST * 0.5)
	player.global_position = Night.Encounters.DOOR + Vector3(0.0, 0.0, 8.0)
	assert_bool(_night.fights.is_near()).is_true()


func test_nobody_meets_the_knocker_without_a_pan_and_the_walk_after_it_has_no_fight() -> void:
	await _ashore()
	var player: Player3D = _walk.player
	_night.part = Night.Part.DOOR
	_night._wait_at_the_door()
	assert_bool(duellist_of(player).has_pan()).is_false()
	# Down towards the harbour without going to Nell's: the fog hands you back.
	player.controls_enabled = true
	player.global_position = Vector3(13.3, 14.6, 31.7)
	await physics_ticks(_runner, 20)
	player.global_position = Vector3(17.5, 10.4, 23.3)
	player.reset_motion()
	await physics_ticks(_runner, 5)
	# Not before there has been time to hear why.
	assert_bool(player.controls_enabled).is_true()
	assert_float(player.wade_factor).is_less(1.0)
	for i: int in 240:
		if not player.controls_enabled:
			break
		await physics_ticks(_runner, 1)
	assert_bool(player.controls_enabled).is_false()
	assert_bool(await _given_back(player)).is_true()
	assert_float(Tether.astray(_night._path, player.global_position)).is_less(Tether.CLOSES)
	assert_float(player.wade_factor).is_equal(1.0)

	# Straight past it, up to the door.
	var ground: Terrain3D = GroundSnap.terrain_in(_world.get_tree())
	for x: int in range(-14, -25, -1):
		var spot: Vector3 = Vector3(x, 0.0, 31.6)
		spot.y = GroundSnap.height_or_sea(ground, spot.x, spot.z) + 0.05
		player.global_position = spot
		await physics_ticks(_runner, 3)
		if not player.controls_enabled:
			# Finding it is a scene, and it lets you go again. Clem stands still for it.
			await physics_ticks(_runner, 5)
			assert_bool(_night._walker.is_walking).is_false()
			assert_bool((_night._twin.get_node(^"Animator") as CrewAnimator).is_directed()).is_false()
			assert_bool(await _given_back(player)).is_true()
	assert_bool(duellist_of(player).has_pan()).is_true()
	assert_int(_night.fights.phase).is_equal(Night.Encounters.Phase.TURN)

	_night.fights.reset()
	_night._sightings = Night.Sightings.new()
	_night.add_child(_night._sightings)
	# Winning at the door: they stand and hear why the beacon is next, then move again.
	_night.part = Night.Part.DOOR
	player.controls_enabled = true
	_night._cleared()
	await physics_ticks(_runner, 3)
	assert_bool(_walk.conversation.is_active()).is_true()
	assert_bool(player.controls_enabled).is_false()
	assert_bool(await _given_back(player)).is_true()
	assert_int(_night.part).is_equal(Night.Part.QUAY)
	player.global_position = Night.QUAY + Vector3.UP * 0.2
	await physics_ticks(_runner, 40)
	assert_int(_night.part).is_equal(Night.Part.PIER)
	assert_bool(Game.dialogue.is_set(&"home_night_quay")).is_true()
	assert_int(_night.fights.phase).is_equal(Night.Encounters.Phase.OFF)


# Reads through whatever is being said until the player can move.
func _given_back(player: Player3D) -> bool:
	for i: int in 1800:
		if player.controls_enabled:
			return true
		if i % 6 == 0 and _walk.conversation.is_active():
			_walk.conversation.press()
		await physics_ticks(_runner, 1)
	return false


func _put(player: Player3D, way: Curve3D, ground: Terrain3D, along: float) -> void:
	var spot: Vector3 = way.sample_baked(along)
	spot.y = GroundSnap.height_or_sea(ground, spot.x, spot.z)
	player.global_position = spot
	player.velocity = Vector3.ZERO
