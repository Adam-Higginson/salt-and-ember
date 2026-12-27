extends GameTestSuite
## People start at the knife, thrown things and fly-pasts (#949). The rules:
## near and in sight, one speaker, cross and then fed up, quiet in conversations
## and cutscenes, and nothing lost afterwards. It runs without the art.

const ISLANDER: PackedScene = preload("res://scenes/prototype/people/islander.tscn")
const PEOPLE: String = "res://data/people"
const CAST: String = "res://data/characters/cast"
## Longer than the slowest to start.
const START_TICKS: int = 45

var _runner: GdUnitSceneRunner = null
var _world: Node3D = null
var _player: Player3D = null


func before_test() -> void:
	Game.dialogue.reset()


func after_test() -> void:
	Game.dialogue.reset()


func test_everybody_in_the_game_has_a_voice_for_a_fright() -> void:
	for file: String in _resources_in(PEOPLE):
		var person: Person = load("%s/%s" % [PEOPLE, file]) as Person
		assert_int(person.reaction_voice) \
				.override_failure_message("%s: set reaction_voice (SILENT if they make no noise)" % file) \
				.is_not_equal(Person.Voice.UNSET)


func test_every_character_has_every_reaction_clip() -> void:
	for file: String in _resources_in(CAST):
		var parts: CharacterParts = load("%s/%s" % [CAST, file]) as CharacterParts
		for clip: StringName in Onlooker.CLIPS.values():
			assert_bool(parts.whole_clips.has(clip)) \
					.override_failure_message("%s has no %s (see the character-artist skill)" \
					% [file, clip]).is_true()


func test_somebody_new_reacts_without_being_told_to() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(0, 0, -2))
	assert_object(Onlooker.of(person)).is_not_null()

	var deaf: Crewmate = ISLANDER.instantiate() as Crewmate
	deaf.reacts = false
	_world.add_child(deaf)
	assert_object(Onlooker.of(deaf)).is_null()


func test_a_swing_of_the_knife_startles_only_those_near_and_in_sight() -> void:
	_start()
	var near: Crewmate = await _person(Vector3(0, 0, -2))
	var far: Crewmate = await _person(Vector3(0, 0, -9))
	var hidden: Crewmate = await _person(Vector3(2.4, 0, 0))
	_world.add_child(static_box(Vector3(0.2, 4, 3), Vector3(1.2, 2, 0)))
	await physics_ticks(_runner, 2)
	var seen: Dictionary[Crewmate, Array] = _watch([near, far, hidden])

	assert_bool(duellist_of(_player).strike()).is_true()
	await physics_ticks(_runner, START_TICKS)

	assert_array(seen[near]).contains_exactly([Commotion.Kind.KNIFE])
	assert_array(seen[far]).is_empty()
	assert_array(seen[hidden]).is_empty()


func test_food_thrown_past_is_ducked_and_food_that_hits_is_felt() -> void:
	_start()
	var passed: Crewmate = await _person(Vector3(1.0, 0, -4))
	var hit: Crewmate = await _person(Vector3(-4, 0, -4))
	var seen: Dictionary[Crewmate, Array] = _watch([passed, hit])
	var herring: Item = load("res://data/items/herring.tres") as Item

	ThrownFood.throw(_world, Vector3(0, 1.3, -1), Vector3(0, 1.5, -9), ItemInstance.new(herring))
	ThrownFood.throw(_world, Vector3(-4, 1.3, -1), Vector3(0, 1.5, -9), ItemInstance.new(herring))
	await physics_ticks(_runner, 60)

	assert_array(seen[passed]).contains_exactly([Commotion.Kind.NEAR_MISS])
	assert_array(seen[hit]).contains([Commotion.Kind.STRUCK])


func test_heads_turn_for_somebody_flying_past_but_not_walking() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(0, 0, -5))
	var seen: Dictionary[Crewmate, Array] = _watch([person])

	Commotion.flying(_runner.scene().get_tree(), Vector3(2, 2, -5), Vector3(2, 0, 0))
	await physics_ticks(_runner, START_TICKS)
	assert_array(seen[person]).is_empty()

	Commotion.flying(_runner.scene().get_tree(), Vector3(2, 2, -5), Vector3(14, 0, 0))
	await physics_ticks(_runner, START_TICKS)
	assert_array(seen[person]).contains_exactly([Commotion.Kind.FLY_PAST])


func test_keeping_on_makes_them_cross_then_they_give_up_and_later_forget() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(0, 0, -2))
	var onlooker: Onlooker = Onlooker.of(person)
	var settings: ReactionSettings = onlooker.settings.duplicate() as ReactionSettings
	settings.body_wait = 0.2
	settings.forget_seconds = 2.0
	onlooker.settings = settings
	var seen: Dictionary[Crewmate, Array] = _watch([person])

	for i: int in settings.enough:
		Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
		await physics_ticks(_runner, 20)
	assert_bool(onlooker.is_fed_up).is_true()
	var count: int = seen[person].size()

	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, 20)
	assert_int(seen[person].size()).is_equal(count)

	await physics_ticks(_runner, int(settings.forget_seconds * settings.enough * 60))
	assert_bool(onlooker.is_fed_up).is_false()


func test_only_one_of_them_speaks() -> void:
	_start()
	var one: Crewmate = await _person(Vector3(-1, 0, -2))
	var two: Crewmate = await _person(Vector3(1, 0, -2))

	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)

	var speaking: int = 0
	for person: Crewmate in [one, two]:
		if Onlooker.of(person).is_speaking():
			speaking += 1
	assert_int(speaking).is_equal(1)


func test_whoever_is_hit_speaks_over_somebody_talking_about_it() -> void:
	_start()
	var near: Crewmate = await _person(Vector3(-1, 0, -2))
	var far: Crewmate = await _person(Vector3(1, 0, -3))
	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)
	assert_bool(Onlooker.of(near).is_speaking()).is_true()

	var food: Node3D = Node3D.new()
	_world.add_child(food)
	Commotion.struck(far, food)
	await physics_ticks(_runner, 2)

	assert_bool(Onlooker.of(far).is_speaking()).is_true()
	assert_bool(Onlooker.of(near).is_speaking()).is_false()


func test_a_hit_takes_the_floor_from_a_line_still_on_its_way() -> void:
	_start()
	var first: Crewmate = await _person(Vector3(-20, 0, 0))
	var second: Crewmate = await _person(Vector3(20, 0, 0))
	var food: Node3D = Node3D.new()
	_world.add_child(food)

	Commotion.flying(_runner.scene().get_tree(), Vector3(-20, 2, 2), Vector3(14, 0, 0))
	Commotion.struck(second, food)
	await physics_ticks(_runner, START_TICKS)

	assert_bool(Onlooker.of(second).is_speaking()).is_true()
	assert_bool(Onlooker.of(first).is_speaking()).is_false()


func test_there_is_a_line_anybody_can_say_for_every_moment() -> void:
	var said: Array[StringName] = []
	for remark: Remark in DialogueLibrary.remarks(Onlooker.FILE):
		if remark.speakers.size() == 1 and remark.speakers[0] == Onlooker.ANYONE:
			said.append(remark.moment)

	for moment: StringName in Onlooker.SHARED_MOMENTS:
		assert_array(said).contains([moment])


func test_a_line_on_its_way_keeps_anybody_else_from_taking_one() -> void:
	_start()
	var first: Crewmate = await _person(Vector3(-20, 0, 0))
	var second: Crewmate = await _person(Vector3(20, 0, 0))
	var tree: SceneTree = _runner.scene().get_tree()

	Commotion.flying(tree, Vector3(-20, 2, 2), Vector3(14, 0, 0))
	Commotion.flying(tree, Vector3(20, 2, 2), Vector3(14, 0, 0))
	await physics_ticks(_runner, START_TICKS)

	assert_bool(Onlooker.of(first).is_speaking()).is_true()
	assert_bool(Onlooker.of(second).is_speaking()).is_false()


func test_a_conversation_breaking_in_leaves_them_facing_it() -> void:
	_start()
	var conversation: Conversation = new_conversation(_player)
	var person: Crewmate = await _person(Vector3(2, 0, 0))
	var bystander: Crewmate = await _person(Vector3(-2, 0, 0))
	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)
	var turned: float = person.facing
	var bystander_turned: float = bystander.facing
	assert_float(absf(turned)).is_greater(0.1)
	assert_float(absf(bystander_turned)).is_greater(0.1)

	# A conversation turns whoever it's with before it starts.
	person.face_towards(Vector3.ZERO)
	conversation.started.emit(&"test")

	assert_float(person.facing).is_equal_approx(turned, 0.001)
	assert_float(bystander.facing).is_equal(0.0)


func test_nobody_stirs_in_a_cutscene_or_a_conversation() -> void:
	_start()
	var conversation: Conversation = new_conversation(_player)
	var directed: Crewmate = await _person(Vector3(0, 0, -2))
	var free: Crewmate = await _person(Vector3(1.5, 0, -2))
	directed.directed = true
	var seen: Dictionary[Crewmate, Array] = _watch([directed, free])

	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)
	assert_array(seen[directed]).is_empty()
	assert_array(seen[free]).is_not_empty()

	seen[free].clear()
	play_cutscene(conversation, _player, "~ start\nlantern: Listen.\n")
	await physics_ticks(_runner, 120)
	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)
	assert_array(seen[free]).is_empty()


func test_somebody_a_cutscene_only_left_standing_reacts_until_it_wants_them_again() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(0, 0, -2))
	person.directed = true
	person.at_ease = true
	assert_bool(person.is_performing()).is_false()
	var seen: Dictionary[Crewmate, Array] = _watch([person])
	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)
	assert_array(seen[person]).is_not_empty()
	# Directed anew, they're the cutscene's at once.
	person.directed = true
	assert_bool(person.is_performing()).is_true()
	await physics_ticks(_runner, 2)
	assert_bool(Onlooker.of(person).is_reacting()).is_false()


func test_somebody_with_their_hands_full_only_looks_round() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(2, 0, 0))
	person.hands_full = true
	var seen: Dictionary[Crewmate, Array] = _watch([person])
	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)
	assert_array(seen[person]).is_not_empty()
	assert_bool(person.is_turned_away()).is_false()


func test_somebody_on_their_knees_at_a_job_only_looks_round() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(0, 0, -2))
	var animator: CrewAnimator = person.get_node(^"Animator") as CrewAnimator
	# The greybox has no clips to get down with.
	animator.set(&"_down_at", &"Tend_Bed")
	var facing: float = person.facing
	var seen: Dictionary[Crewmate, Array] = _watch([person])

	assert_bool(duellist_of(_player).strike()).is_true()
	await physics_ticks(_runner, START_TICKS)

	assert_array(seen[person]).contains_exactly([Commotion.Kind.KNIFE])
	assert_float(person.facing).is_equal(facing)
	assert_bool(animator.is_down()).is_true()


func test_afterwards_they_face_the_way_they_did_and_stand_as_they_were() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(2, 0, 0))
	var animator: CrewAnimator = person.get_node("Animator") as CrewAnimator

	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)
	assert_bool(person.is_turned_away()).is_true()

	await physics_ticks(_runner, 4 * 60)
	assert_bool(person.is_turned_away()).is_false()
	assert_bool(animator.is_directed()).is_false()
	assert_bool(Onlooker.of(person).is_reacting()).is_false()


func test_a_second_fright_as_they_settle_still_lets_go_of_their_head() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(0, 0, -2))
	var onlooker: Onlooker = Onlooker.of(person)
	var settings: ReactionSettings = onlooker.settings.duplicate() as ReactionSettings
	settings.body_wait = 0.2
	onlooker.settings = settings
	# Tests run without the art, so they're given a bare model for the head.
	var model: CharacterModel = CharacterModel.new()
	person.add_child(model)
	(person.get_node("Animator") as CrewAnimator).character = model

	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)
	while onlooker.is_reacting():
		await physics_ticks(_runner, 1)
	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)
	assert_object(model.watch).is_same(_player)

	await physics_ticks(_runner, 5 * 60)
	assert_object(model.watch).is_null()


func test_somebody_turned_since_keeps_their_new_facing_and_their_line() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(2, 0, 0))
	person.head.say("The story's own line.")

	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)
	assert_str(person.head.saying).is_equal("The story's own line.")

	person.face_towards(Vector3(2, 0, 5))
	var turned: float = person.facing
	await physics_ticks(_runner, 4 * 60)
	assert_float(person.facing).is_equal_approx(turned, 0.001)


func test_a_story_line_waiting_behind_theirs_survives_a_hit() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(0, 0, -2))
	Commotion.swing(_runner.scene().get_tree(), Vector3.ZERO)
	await physics_ticks(_runner, START_TICKS)
	assert_bool(Onlooker.of(person).is_speaking()).is_true()
	person.head.say("The story's own line.")

	var food: Node3D = Node3D.new()
	_world.add_child(food)
	Commotion.struck(person, food)
	await physics_ticks(_runner, 2)

	assert_str(person.head.saying).is_equal("The story's own line.")


func test_they_look_up_at_somebody_hanging_overhead_then_lose_interest() -> void:
	_start()
	var below: Crewmate = await _person(Vector3(0, 0, -5))
	var level: Crewmate = await _person(Vector3(4, 5, -5))
	var onlooker: Onlooker = Onlooker.of(below)
	var settings: ReactionSettings = onlooker.settings.duplicate() as ReactionSettings
	settings.aloft_seconds = 2.0
	onlooker.settings = settings
	var seen: Dictionary[Crewmate, Array] = _watch([below, level])
	var tree: SceneTree = _runner.scene().get_tree()

	for i: int in 10:
		Commotion.aloft(tree, Vector3(0, 5, -2))
		await physics_ticks(_runner, 10)
	assert_array(seen[below]).contains_exactly([Commotion.Kind.ALOFT])
	assert_bool(onlooker.is_reacting()).is_true()
	assert_float(onlooker.annoyance).is_equal(0.0)
	assert_array(seen[level]).is_empty()

	for i: int in 24:
		Commotion.aloft(tree, Vector3(0, 5, -2))
		await physics_ticks(_runner, 10)
	assert_bool(onlooker.is_reacting()).is_false()
	assert_array(seen[below]).has_size(1)


func test_a_hard_landing_startles_whoever_is_beside_it() -> void:
	_start()
	var near: Crewmate = await _person(Vector3(0, 0, -2))
	var far: Crewmate = await _person(Vector3(0, 0, -9))
	var seen: Dictionary[Crewmate, Array] = _watch([near, far])
	var tree: SceneTree = _runner.scene().get_tree()

	Commotion.landed(tree, Vector3.ZERO, Vector3(8, -2, 0))
	await physics_ticks(_runner, START_TICKS)
	assert_array(seen[near]).is_empty()

	Commotion.landed(tree, Vector3.ZERO, Vector3(4, -11, 0))
	await physics_ticks(_runner, START_TICKS)
	assert_array(seen[near]).contains_exactly([Commotion.Kind.LANDING])
	assert_array(seen[far]).is_empty()
	assert_bool(Onlooker.of(near).is_speaking()).is_true()


func test_a_noise_turns_heads_out_of_sight_but_not_every_time() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(0, 0, -5))
	_world.add_child(static_box(Vector3(6, 6, 0.2), Vector3(0, 3, 0)))
	var bell: Node3D = Node3D.new()
	bell.position = Vector3(0, 4, 8)
	_world.add_child(bell)
	await physics_ticks(_runner, 2)
	var seen: Dictionary[Crewmate, Array] = _watch([person])
	var tree: SceneTree = _runner.scene().get_tree()

	Commotion.heard(tree, bell, 5.0)
	await physics_ticks(_runner, 60)
	assert_array(seen[person]).is_empty()

	Commotion.heard(tree, bell, 30.0)
	await physics_ticks(_runner, 60)
	assert_array(seen[person]).contains_exactly([Commotion.Kind.HEARD])
	await physics_ticks(_runner, 150)
	Commotion.heard(tree, bell, 30.0)
	await physics_ticks(_runner, 60)
	assert_array(seen[person]).has_size(1)


func test_a_barrel_rolling_at_them_is_no_waste_of_food() -> void:
	_start()
	var person: Crewmate = await _person(Vector3(0, 0, -4))
	var barrel: Node3D = Node3D.new()
	barrel.add_to_group(Commotion.HEAVY)
	_world.add_child(barrel)
	var seen: Dictionary[Crewmate, Array] = _watch([person])
	var tree: SceneTree = _runner.scene().get_tree()

	# Going by to one side, then straight at them, along the ground.
	Commotion.thrown(tree, Vector3(4, 0.4, 0), Vector3(0, 0, -7), barrel)
	await physics_ticks(_runner, START_TICKS)
	assert_array(seen[person]).is_empty()
	for i: int in 3:
		Commotion.thrown(tree, Vector3(0, 0.4, 0), Vector3(0, 0, -7), barrel)
		await physics_ticks(_runner, 5)
		Commotion.struck(person, barrel)
	assert_bool(Onlooker.of(person).is_speaking()).is_true()
	assert_str(person.head.saying).not_contains("food")
	# One start and one bump, however long it leans on them.
	assert_array(seen[person]).contains_exactly(
			[Commotion.Kind.NEAR_MISS, Commotion.Kind.STRUCK])


func _start() -> void:
	_player = new_player_3d_on_floor()
	_world = _player.get_parent() as Node3D
	_runner = scene_runner(_world)


func _person(at: Vector3) -> Crewmate:
	var person: Crewmate = ISLANDER.instantiate() as Crewmate
	person.person = load("%s/ada.tres" % PEOPLE) as Person
	person.position = at
	_world.add_child(person)
	await physics_ticks(_runner, 3)
	return person


func _watch(people: Array[Crewmate]) -> Dictionary[Crewmate, Array]:
	var seen: Dictionary[Crewmate, Array] = {}
	for person: Crewmate in people:
		var kinds: Array[Commotion.Kind] = []
		seen[person] = kinds
		Onlooker.of(person).reacted.connect(
				func(kind: Commotion.Kind) -> void: kinds.append(kind))
	return seen


func _resources_in(folder: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".tres"):
			found.append(file)
	return found
