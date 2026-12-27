extends GameTestSuite
## Tests for Islander, an islander's short round (#295): they stay at home a
## while, stroll to their errand spot, stay there, and stroll home; a
## conversation freezes the round; with no errand they stay put. Plus their
## animation following the place, and the home island's four islanders.

const ISLANDER: PackedScene = preload("res://scenes/prototype/people/islander.tscn")
const ISLANDERS: PackedScene = preload("res://scenes/prototype/intro/home_islanders.tscn")
const NEIGHBOURS: PackedScene = \
		preload("res://scenes/prototype/intro/home_neighbours.tscn")
const HOME: Vector3 = Vector3(0, 0, -3)
const ERRAND: Vector3 = Vector3(3, 0, -3)
const NEAR: Vector3 = Vector3(0.05, 0.05, 0.05)
## Ticks for the 3 m stroll at 0.9 m/s, with some to spare.
const STROLL_TICKS: int = 5 * 60
## Ticks for the home island's longest stroll (the fisherman's, about 5 m),
## with some to spare.
const ROUND_TICKS: int = 8 * 60

var _player: Player3D
var _person: Crewmate
var _routine: Islander
var _was_look: PlayerLook.Body


func before_test() -> void:
	Game.dialogue.reset()
	_was_look = Game.look


func after_test() -> void:
	CharacterModel.packs_enabled = false
	Game.dialogue.reset()
	Game.set_look(_was_look)


func test_they_stay_home_then_stroll_to_the_errand_and_back() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	await physics_ticks(runner, 2)
	var places: Array[Islander.Place] = []
	_routine.place_changed.connect(func(place: Islander.Place) -> void: places.append(place))
	assert_int(_routine.place).is_equal(Islander.Place.HOME)

	_routine.errand_seconds = Vector2(3.0, 3.0)
	_routine.set_off()
	await physics_ticks(runner, STROLL_TICKS)
	assert_vector(_person.global_position).is_equal_approx(ERRAND, NEAR)
	assert_int(_routine.place).is_equal(Islander.Place.ERRAND)

	# Waits at the errand, then walks home on its own.
	await physics_ticks(runner, 3 * 60 + STROLL_TICKS)
	assert_vector(_person.global_position).is_equal_approx(HOME, NEAR)
	assert_int(_routine.place).is_equal(Islander.Place.HOME)
	assert_array(places).is_equal([Islander.Place.TO_ERRAND, Islander.Place.ERRAND,
			Islander.Place.TO_HOME, Islander.Place.HOME])


func test_the_wait_runs_down_by_itself() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	await physics_ticks(runner, 2)
	var wait: float = _routine.wait_left

	await physics_ticks(runner, 60)

	assert_float(_routine.wait_left).is_less(wait - 0.5)


func test_with_no_errand_they_stay_put() -> void:
	var runner: GdUnitSceneRunner = _build(false)
	await physics_ticks(runner, 2)

	await physics_ticks(runner, 120)

	assert_bool(_routine.set_off()).is_false()
	assert_vector(_person.global_position).is_equal_approx(HOME, NEAR)
	assert_int(_routine.place).is_equal(Islander.Place.HOME)


func test_a_conversation_freezes_the_round() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	var conversation: Conversation = Conversation.find(_routine)
	await physics_ticks(runner, 2)
	var tree: DialogueTree = DialogueScript.parse("fisherman: Hm.\nfisherman: Busy.", &"test")
	assert_bool(conversation.begin_tree(tree, _player, _person)).is_true()
	var wait: float = _routine.wait_left

	await physics_ticks(runner, 60)
	assert_float(_routine.wait_left).is_equal_approx(wait, 0.001)

	conversation.stop()
	await physics_ticks(runner, 60)
	assert_float(_routine.wait_left).is_less(wait - 0.5)


func test_finishing_with_a_thing_doesnt_turn_them_from_whoever_they_talk_to() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	var conversation: Conversation = Conversation.find(_routine)
	await physics_ticks(runner, 2)
	_person.rotation.y = 2.0
	var tree: DialogueTree = DialogueScript.parse("fisherman: Hm.\nfisherman: Busy.", &"test")
	assert_bool(conversation.begin_tree(tree, _player, _person)).is_true()
	var to_player: float = _person.facing
	assert_float(absf(to_player)).is_greater(0.1)

	_routine._on_taken()
	assert_float(_person.facing).is_equal_approx(to_player, 0.001)
	_routine._on_put_back()
	assert_float(_person.facing).is_equal_approx(to_player, 0.001)

	conversation.stop()
	assert_float(_person.facing).is_equal_approx(0.0, 0.001)


func test_a_stopped_walk_goes_back_to_try_again() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	await physics_ticks(runner, 2)
	_routine.set_off()
	await physics_ticks(runner, 30)
	assert_int(_routine.place).is_equal(Islander.Place.TO_ERRAND)

	(_person.get_node("Walker") as GroundWalker).stop()

	assert_int(_routine.place).is_equal(Islander.Place.HOME)
	assert_float(_routine.wait_left).is_equal_approx(_routine.retry_seconds, 0.001)


func test_sending_them_home_brings_them_back_from_the_errand() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	await physics_ticks(runner, 2)
	_routine.set_off()
	await physics_ticks(runner, STROLL_TICKS)
	assert_int(_routine.place).is_equal(Islander.Place.ERRAND)

	_routine.send_home()
	await physics_ticks(runner, STROLL_TICKS)

	assert_vector(_person.global_position).is_equal_approx(HOME, NEAR)
	assert_int(_routine.place).is_equal(Islander.Place.HOME)


func test_their_animation_follows_where_they_are() -> void:
	var runner: GdUnitSceneRunner = _build(true)
	await physics_ticks(runner, 2)
	var animator: CrewAnimator = _person.get_node("Animator") as CrewAnimator
	_routine.home_animation = &"mend"
	_routine.errand_animation = &"rest"
	_routine.errand_seconds = Vector2(30.0, 30.0)

	_routine.set_off()
	await physics_ticks(runner, STROLL_TICKS)

	assert_str(animator.idle_animation).is_equal("rest")


func test_the_greybox_coat_takes_its_colour() -> void:
	_build(false)

	var coat: MeshInstance3D = _person.get_node("Model/Coat") as MeshInstance3D
	var cloth: StandardMaterial3D = coat.material_override as StandardMaterial3D
	assert_object(cloth).is_not_null()
	assert_bool(cloth.albedo_color.is_equal_approx(Color(0.9, 0.1, 0.1))).is_true()


func test_the_home_island_has_its_four_islanders_to_talk_to() -> void:
	var world: Node3D = _world()
	var islanders: Node3D = ISLANDERS.instantiate() as Node3D
	world.add_child(islanders)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)

	var talks: Dictionary[String, StringName] = {
		"Fisherman": &"fisherman", "Gardener": &"gardener",
		"BellRinger": &"bell_ringer", "Twin": &"twin",
	}
	for node_name: String in talks:
		var person: Crewmate = islanders.get_node(node_name) as Crewmate
		assert_object(person).is_not_null()
		assert_str(person.talk).is_equal(talks[node_name])
		assert_str(person.prompt()).starts_with("Talk to")
		assert_object(DialogueLibrary.find(person.talk)).is_not_null()
		var head: Speaker = person.get_node("Head") as Speaker
		assert_str(head.who).is_equal(person.person.id)


# The one place a round is left running across the player's way (#592): the
# suites that walk the island hold everybody at home. The clock is seeded, so
# the islander sets off, and meets you, on the same tick every run.
func test_an_islander_crossing_your_way_waits_and_neither_of_you_is_stuck() -> void:
	var runner: GdUnitSceneRunner = _build(true, Vector2(1.0, 2.0))
	await physics_ticks(runner, 2)
	# Standing on their line: they stop short rather than walk into you.
	place_player_3d(runner, Vector3(1.5, 0, -3))
	await physics_ticks(runner, STROLL_TICKS)
	assert_int(_routine.place).is_equal(Islander.Place.TO_ERRAND)
	assert_float(_person.global_position.x).is_between(0.2, 1.2)
	# Step off it and they carry on.
	place_player_3d(runner, Vector3(1.5, 0, 0))
	await physics_ticks(runner, STROLL_TICKS)
	assert_int(_routine.place).is_equal(Islander.Place.ERRAND)
	# Now cross their line as they walk home along it, to stay there this time.
	_routine.home_seconds = Vector2(60.0, 60.0)
	assert_bool(_routine.set_off()).is_true()
	await physics_ticks(runner, 60)
	# An array, because a lambda gets a copy of a plain float.
	var nearest: Array[float] = [INF]
	var watch: Callable = func() -> void:
		nearest[0] = minf(nearest[0],
				_player.global_position.distance_to(_person.global_position))
	runner.scene().get_tree().physics_frame.connect(watch)
	assert_bool(await walk_to_3d(runner, _player, Vector3(1.5, 0, -6), 240, 0.3)) \
			.override_failure_message("stuck at %s" % _player.global_position).is_true()
	runner.scene().get_tree().physics_frame.disconnect(watch)
	# The two did meet: a crossing that misses would prove nothing.
	assert_float(nearest[0]).is_less(_routine.walker.personal_space)
	await physics_ticks(runner, STROLL_TICKS)
	assert_int(_routine.place).is_equal(Islander.Place.HOME)


func test_the_islanders_start_at_their_spots_and_the_ringer_has_nowhere_to_go() -> void:
	var world: Node3D = _world()
	var islanders: Node3D = ISLANDERS.instantiate() as Node3D
	world.add_child(islanders)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)

	var spots: Dictionary[String, String] = {
		"Fisherman": "Spots/FishermanNets", "Gardener": "Spots/GardenerBeds",
		"BellRinger": "Spots/BellTowerSpot", "Twin": "Spots/CottageDoor",
	}
	for node_name: String in spots:
		var person: Node3D = islanders.get_node(node_name) as Node3D
		var spot: Node3D = islanders.get_node(spots[node_name]) as Node3D
		assert_vector(person.global_position).is_equal_approx(spot.global_position,
				Vector3(0.05, 0.05, 0.05))
	assert_object((islanders.get_node("BellRinger/Routine") as Islander).errand).is_null()
	assert_object((islanders.get_node("Fisherman/Routine") as Islander).errand).is_not_null()


func test_every_islander_plays_the_animation_that_fits_what_they_are_doing() -> void:
	# The gardener walked on the spot at her errand forever (#318): this
	# runs each islander's whole round and checks what they play at each
	# step. (The twin's figure animates itself, so isn't checked here.)
	var world: Node3D = _world()
	var islanders: Node3D = ISLANDERS.instantiate() as Node3D
	world.add_child(islanders)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)
	var rounds: Array[Islander] = []
	for node_name: String in ["Fisherman", "Gardener", "BellRinger"]:
		var routine: Islander = islanders.get_node(node_name + "/Routine") as Islander
		_assert_playing(routine, CrewAnimator.Mood.IDLE, routine.home_animation, "at home")
		if routine.errand != null:
			routine.errand_seconds = Vector2(60.0, 60.0)
			assert_bool(routine.set_off()).is_true()
			rounds.append(routine)
	await physics_ticks(runner, 30)
	for routine: Islander in rounds:
		_assert_playing(routine, CrewAnimator.Mood.WALK, routine.animator.walk_animation,
				"on the way")

	await physics_ticks(runner, ROUND_TICKS)

	for routine: Islander in rounds:
		assert_int(routine.place).override_failure_message(
				"%s never got to their errand" % routine.crewmate.name).is_equal(Islander.Place.ERRAND)
		_assert_playing(routine, CrewAnimator.Mood.IDLE, routine.errand_animation, "at the errand")
		routine.send_home()
	await physics_ticks(runner, ROUND_TICKS)
	for routine: Islander in rounds:
		assert_int(routine.place).is_equal(Islander.Place.HOME)
		_assert_playing(routine, CrewAnimator.Mood.IDLE, routine.home_animation, "back home")


func test_every_animation_an_islander_names_is_in_their_files() -> void:
	# The test base turns the pack files off; these need the real characters.
	CharacterModel.packs_enabled = true
	# Only with the art there (not in CI): each islander's model has every
	# clip their animator and routine ask for, borrowed ones included.
	var world: Node3D = _world()
	var islanders: Node3D = ISLANDERS.instantiate() as Node3D
	world.add_child(islanders)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)
	for node_name: String in ["Fisherman", "Gardener", "BellRinger"]:
		var cast: CharacterModel = islanders.get_node_or_null(
				node_name + "/Model/Character") as CharacterModel
		if cast != null:
			_assert_cast_has_its_clips(islanders, node_name, cast)
			continue
		var model: ThirdPartyModel = islanders.get_node(node_name + "/Model/Meshy") as ThirdPartyModel
		if model.model == null:
			continue
		var player: AnimationPlayer = model.model.find_children(
				"*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var animator: CrewAnimator = islanders.get_node(node_name + "/Animator") as CrewAnimator
		var routine: Islander = islanders.get_node(node_name + "/Routine") as Islander
		var wanted: Array[StringName] = animator.talk_animations.duplicate()
		wanted.append_array([routine.home_animation, animator.listen_animation,
				animator.walk_animation])
		if routine.errand != null:
			wanted.append(routine.errand_animation)
		for clip: StringName in wanted:
			assert_bool(player.has_animation(clip)).override_failure_message(
					"%s's model hasn't got %s" % [node_name, clip]).is_true()


func test_your_twin_is_the_kid_you_didnt_choose() -> void:
	var boy: CharacterParts = load("res://data/characters/cast/twin_boy.tres") as CharacterParts
	var girl: CharacterParts = load("res://data/characters/cast/twin_girl.tres") as CharacterParts

	assert_object(TwinLook.parts_for(PlayerLook.Body.BOY, boy, girl)).is_same(girl)
	assert_object(TwinLook.parts_for(PlayerLook.Body.GIRL, boy, girl)).is_same(boy)


func test_the_twins_model_is_set_to_the_other_kid_and_follows_a_change() -> void:
	Game.set_look(PlayerLook.Body.BOY)
	var world: Node3D = _world()
	var islanders: Node3D = ISLANDERS.instantiate() as Node3D
	world.add_child(islanders)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)
	var figure: CharacterModel = islanders.get_node("Twin/Model/Character") as CharacterModel
	assert_object(figure.parts_override).is_same(figure.girl)

	Game.set_look(PlayerLook.Body.GIRL)
	assert_object(figure.parts_override).is_same(figure.boy)


func test_your_twin_finds_a_face_with_the_art_and_none_without() -> void:
	CharacterModel.packs_enabled = true
	Game.set_look(PlayerLook.Body.BOY)
	var world: Node3D = _world()
	var islanders: Node3D = ISLANDERS.instantiate() as Node3D
	world.add_child(islanders)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)
	var figure: CharacterModel = islanders.get_node("Twin/Model/Character") as CharacterModel
	var face: FacePerformer = FacePerformer.of(islanders.get_node("Twin"))
	if figure.parts_override.is_whole():
		assert_object(face).is_not_null()
		assert_int(face.set_mood(&"smile", 1.0, 0.0)).is_not_equal(FaceMoods.Support.NONE)
	else:
		assert_object(face).is_null()


# A cast islander's character has every clip their animator and routine ask
# for, in the cast file (only checked with the art there).
func test_the_bell_ringer_keeps_his_rope_pull_for_the_bells() -> void:
	# The rope pull (#426) is in his cast file as data, so this holds without the art; with it,
	# the cast test above checks the clip really plays.
	var world: Node3D = _world()
	var islanders: Node3D = ISLANDERS.instantiate() as Node3D
	world.add_child(islanders)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)

	var routine: Islander = islanders.get_node("BellRinger/Routine") as Islander
	var cast: CharacterModel = islanders.get_node("BellRinger/Model/Character") as CharacterModel
	assert_str(String(routine.home_animation)).is_equal("Idle")
	assert_bool(cast.parts_override.quiet_idle).is_true()
	assert_bool(cast.parts_override.whole_clips.has(HomeErrand.PULL)).is_true()


# A stop's job is only a name. One their cast file doesn't have leaves them standing idle.
func test_every_job_on_a_round_is_a_move_that_person_has() -> void:
	var world: Node3D = _world()
	var villages: Array[Node] = [ISLANDERS.instantiate(), NEIGHBOURS.instantiate()]
	for village: Node in villages:
		world.add_child(village)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)

	var jobs: int = 0
	for node: Node in world.find_children("*", "", true, false):
		var routine: Islander = node as Islander
		if routine == null or routine.stops == null:
			continue
		var person: Node = routine.get_parent()
		var body: CharacterModel = person.get_node("Model/Character") as CharacterModel
		for place: Node in routine.stops.get_children():
			var stop: IslanderStop = place as IslanderStop
			if stop == null or stop.animation == &"":
				continue
			jobs += 1
			assert_bool(body.parts_override.whole_clips.has(stop.animation)) \
					.override_failure_message("%s has no %s for %s" % [
							person.name, stop.animation, stop.name]).is_true()
	assert_int(jobs).is_greater(0)


func _assert_cast_has_its_clips(islanders: Node3D, node_name: String,
		cast: CharacterModel) -> void:
	if cast.character == null:
		return
	var animator: CrewAnimator = islanders.get_node(node_name + "/Animator") as CrewAnimator
	var routine: Islander = islanders.get_node(node_name + "/Routine") as Islander
	var wanted: Array[StringName] = animator.talk_animations.duplicate()
	wanted.append_array([routine.home_animation, animator.listen_animation,
			animator.walk_animation])
	if routine.errand != null:
		wanted.append(routine.errand_animation)
	for clip: StringName in wanted:
		assert_float(cast.clip_length(clip)).override_failure_message(
				"%s's cast file hasn't got %s" % [node_name, clip]).is_greater(0.0)


func test_island_cast_has_faces_and_matching_clips_when_installed() -> void:
	# The test base turns the pack files off; these need the real characters.
	CharacterModel.packs_enabled = true
	var world: Node3D = _world()
	var islanders: Node3D = ISLANDERS.instantiate() as Node3D
	world.add_child(islanders)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)
	for node_name: String in ["Fisherman", "Gardener", "BellRinger", "Neighbours/Nell",
			"Neighbours/Kit", "Neighbours/Fern", "Neighbours/May", "Neighbours/Len",
			"Neighbours/Tess", "Neighbours/Mara", "Neighbours/Sol", "Neighbours/Otis",
			"Neighbours/Ada", "Neighbours/Dot", "Neighbours/Ash"]:
		var cast: CharacterModel = islanders.get_node(node_name + "/Model/Character") as CharacterModel
		assert_object(cast.parts_override).is_not_null()
		assert_object((islanders.get_node(node_name + "/Animator") as CrewAnimator).character).is_same(cast)
		# Only with the art there (not in CI) does the character show.
		if not cast.parts_override.is_whole():
			continue
		assert_object(cast.character).is_not_null()
		var face: FacePerformer = FacePerformer.of(islanders.get_node(node_name))
		assert_object(face).is_not_null()
		if node_name == "Neighbours/Fern":
			assert_object((face as ShapeFace).mouth_material).is_not_null()
		# The cue @mood <who> smile finds this face and it can wear it.
		assert_int(face.set_mood(&"smile", 1.0, 0.0)).is_not_equal(FaceMoods.Support.NONE)
		assert_float(cast.stride_speed()).is_greater(0.0)
		assert_float(cast.clip_length(&"Idle")).is_greater(0.0)


func test_a_conversation_keeps_the_villagers_stance_under_the_gesture() -> void:
	var idle: Animation = Animation.new()
	var talk: Animation = Animation.new()
	for joint: String in ["LeftFoot", "RightUpperLeg", "LeftUpperArm"]:
		for clip: Animation in [idle, talk]:
			var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, NodePath("Body:" + joint))
			clip.rotation_track_insert_key(track, 0.0, Quaternion.IDENTITY)
			if clip == talk:
				clip.rotation_track_insert_key(track, 0.5, Quaternion(Vector3.RIGHT, 0.5))
	CharacterModel._standing_gesture(talk, idle)
	for track: int in 2:
		var foot: Quaternion = talk.rotation_track_interpolate(track, 0.5)
		assert_float(foot.angle_to(Quaternion.IDENTITY)).is_less(0.001)
	var arm: Quaternion = talk.rotation_track_interpolate(2, 0.5)
	assert_float(arm.angle_to(Quaternion.IDENTITY)).is_between(0.35, 0.45)


func test_a_gesture_leaves_and_returns_to_the_arms_they_stand_with() -> void:
	var idle: Animation = Animation.new()
	var talk: Animation = Animation.new()
	talk.length = 4.0
	var stands: Quaternion = Quaternion(Vector3.RIGHT, 0.3)
	var gesture: Quaternion = Quaternion(Vector3.RIGHT, 1.3)
	for joint: String in ["LeftUpperArm", "RightHand", "Chest"]:
		for clip: Animation in [idle, talk]:
			var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, NodePath("Body:" + joint))
			clip.rotation_track_insert_key(track, 0.0, stands if clip == idle else gesture)
	var out: Vector4 = Vector4(0.5, 1.0, 3.0, 3.5)
	CharacterModel.arms_from_standing(talk, idle, out, out)
	for arm: int in 2:
		# The same at both ends, so it comes round without a snap.
		for time: float in [0.0, talk.length]:
			assert_float(talk.rotation_track_interpolate(arm, time).angle_to(stands)).is_less(0.01)
		assert_float(talk.rotation_track_interpolate(arm, 2.0).angle_to(gesture)).is_less(0.01)
	# Only the arms: the back keeps the clip.
	assert_float(talk.rotation_track_interpolate(2, 0.0).angle_to(gesture)).is_less(0.01)


func test_the_animator_plays_idle_talk_and_walk_on_a_character() -> void:
	# The test base turns the pack files off; these need the real characters.
	CharacterModel.packs_enabled = true
	var world: Node3D = _world()
	var islanders: Node3D = ISLANDERS.instantiate() as Node3D
	world.add_child(islanders)
	var runner: GdUnitSceneRunner = scene_runner(world)
	await physics_ticks(runner, 2)
	var cast: CharacterModel = islanders.get_node("Fisherman/Model/Character") as CharacterModel
	if cast.character == null:
		return
	var animator: CrewAnimator = islanders.get_node("Fisherman/Animator") as CrewAnimator
	assert_str(cast.idle_animation).is_equal(&"Idle")
	animator.hear_line(animator.crewmate.person)
	assert_bool(cast.is_directed()).is_true()
	assert_str(cast.current_clip()).is_equal(animator.animation)
	animator.hear_choices()
	assert_bool(cast.is_directed()).is_false()
	animator.hear_line(animator.crewmate.person)
	assert_bool(cast.is_directed()).is_false()
	animator.hear_end()
	assert_bool(cast.is_directed()).is_false()
	animator.hear_walking(true)
	assert_bool(cast.walks).is_true()
	animator.hear_walking(false)
	assert_bool(cast.walks).is_false()


# Asserts [param routine]'s islander is in [param mood], playing [param clip].
func _assert_playing(routine: Islander, mood: CrewAnimator.Mood, clip: StringName,
		when: String) -> void:
	var who: String = routine.crewmate.name
	assert_int(routine.animator.mood).override_failure_message(
			"%s is in mood %d %s" % [who, routine.animator.mood, when]).is_equal(mood)
	assert_str(routine.animator.animation).override_failure_message(
			"%s plays %s %s, not %s" % [who, routine.animator.animation, when, clip]) \
			.is_equal(clip)


# A world with a player and a conversation on a floor.
func _world() -> Node3D:
	_player = new_player_3d_on_floor()
	new_conversation(_player)
	return _player.get_parent() as Node3D


# An islander at HOME; with [param with_errand], an errand spot at ERRAND.
# Dyed red, for the coat test.
func _build(with_errand: bool, home_seconds: Vector2 = Vector2.ZERO) -> GdUnitSceneRunner:
	var world: Node3D = _world()
	_person = ISLANDER.instantiate() as Crewmate
	_person.position = HOME
	var routine: Islander = _person.get_node("Routine") as Islander
	routine.coat_colour = Color(0.9, 0.1, 0.1)
	routine.rng = RandomNumberGenerator.new()
	routine.rng.seed = 7
	if home_seconds != Vector2.ZERO:
		routine.home_seconds = home_seconds
	if with_errand:
		routine.errand = new_marker(world, &"marks", "Errand",
				Transform3D(Basis.IDENTITY, ERRAND))
	world.add_child(_person)
	_routine = routine
	return scene_runner(world)
