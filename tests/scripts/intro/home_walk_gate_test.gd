extends HomeWalkSuite
## Tests for what holds the boat at the jetty, which is the quest's own stages
## (#460), and for the starback passing while you walk.


func test_the_gate_as_shipped_has_nothing_wrong_with_it() -> void:
	assert_array(_walk.gate_problems()).is_empty()


func test_the_boat_waits_for_supper_the_chain_and_the_bells_only() -> void:
	var holding: Array[StringName] = []
	for quest: Quest in Game.quests.all():
		if quest.holds_the_boat:
			holding.append(quest.id)
	assert_array(holding).contains_exactly_in_any_order(
			[&"home_errand", &"home_chain_round", &"home_before_bells"])


func test_a_gate_naming_no_quest_is_reported_and_opens_the_boat() -> void:
	for quest: Quest in Game.quests.all():
		if quest.holds_the_boat:
			_unticked_in_test.append(quest)
			quest.holds_the_boat = false
	assert_int(_walk.gate_problems().size()).is_equal(1)
	assert_bool(_walk.is_ready()).is_true()


func test_a_stage_only_boarding_can_do_is_reported_and_does_not_block() -> void:
	var late: QuestStage = QuestStage.new()
	late.id = &"late"
	late.done_when = "home_at_buoy"
	var stages: Array[QuestStage] = (Game.quests.find(&"home_errand") as Quest).stages.duplicate()
	stages.append(late)
	_restage(stages)
	assert_int(_walk.gate_problems().size()).is_equal(1)
	assert_str(_walk.gate_problems()[0]).contains("board first")
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
	assert_bool(_walk.is_ready()).is_true()


func test_a_stage_that_only_mentions_a_boarding_flag_still_holds_the_boat() -> void:
	var early: QuestStage = QuestStage.new()
	early.id = &"early"
	early.done_when = "home_lamp_lit and not home_rowed_out"
	var stages: Array[QuestStage] = (Game.quests.find(&"home_errand") as Quest).stages.duplicate()
	stages.append(early)
	_restage(stages)
	assert_array(_walk.gate_problems()).is_empty()
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
	assert_array(_walk.missing()).is_equal([&"early"])


func test_a_half_made_stage_is_reported_and_does_not_block_the_boat() -> void:
	var half: QuestStage = QuestStage.new()
	half.id = &"half"
	var stages: Array[QuestStage] = (Game.quests.find(&"home_errand") as Quest).stages.duplicate()
	stages.insert(stages.size() - 1, half)
	_restage(stages)
	assert_int(_walk.gate_problems().size()).is_equal(1)
	assert_str(_walk.gate_problems()[0]).contains("half")
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
	assert_bool(_walk.is_ready()).is_true()


# Edits the shared quest's stages for a test and puts them back after.
func _restage(stages: Array[QuestStage]) -> void:
	var quest: Quest = Game.quests.find(&"home_errand")
	if _stages_before_test.is_empty():
		_stages_before_test = quest.stages.duplicate()
	quest.stages = stages


func test_the_boat_follows_the_quest_when_a_stage_is_removed() -> void:
	# What deleting the herbs stage in the Quest panel does.
	var kept: Array[QuestStage] = []
	for stage: QuestStage in (Game.quests.find(&"home_errand") as Quest).stages:
		if stage.id != &"herbs":
			kept.append(stage)
	_restage(kept)
	for flag: StringName in [&"home_at_nells", &"home_asked", &"home_fish", &"home_chain", &"home_bells",
			&"home_stew"]:
		Game.dialogue.set_flag(flag)
	assert_bool(_walk.is_ready()).is_true()


func test_the_boat_waits_when_a_stage_is_added_ahead_of_it() -> void:
	var extra: QuestStage = QuestStage.new()
	extra.id = &"lamp"
	extra.done_when = "home_lamp_lit"
	var stages: Array[QuestStage] = (Game.quests.find(&"home_errand") as Quest).stages.duplicate()
	stages.insert(stages.size() - 1, extra)
	_restage(stages)
	for flag: StringName in ROUND:
		Game.dialogue.set_flag(flag)
	assert_array(_walk.missing()).is_equal([&"lamp"])


# A stand-in clip lets the public checkout exercise the schedule without private art.
func _starback_with_clip() -> Starback:
	var body: Node3D = Node3D.new()
	var animator: AnimationPlayer = AnimationPlayer.new()
	animator.name = "AnimationPlayer"
	body.add_child(animator)
	animator.owner = body
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"pass", Animation.new())
	animator.add_animation_library(&"", library)
	var whale: Starback = _world.get_node(^"Starback") as Starback
	whale._model = PackedScene.new()
	assert_int(whale._model.pack(body)).is_equal(OK)
	body.free()
	whale.set_physics_process(true)
	return whale


func test_starback_respects_story_control_and_rests_after_an_interruption() -> void:
	var whale: Starback = _starback_with_clip()
	whale.preview_now = true
	await physics_ticks(_runner, 2)
	assert_object(whale._passage).is_null()
	await _walk_ashore()
	whale.preview_now = true
	await physics_ticks(_runner, 2)
	assert_object(whale._passage).is_not_null()
	_walk.player.controls_enabled = false
	await physics_ticks(_runner, 2)
	assert_object(whale._passage).is_null()
	assert_float(whale._wait).is_greater(0.0)
	_walk.player.controls_enabled = true
	await physics_ticks(_runner, 3)
	assert_object(whale._passage).is_null()


func test_starback_waits_for_a_route_in_reach_and_finishes_without_taking_control() -> void:
	var whale: Starback = _starback_with_clip()
	await _walk_ashore()
	whale.distance = 1.0
	whale._wait = 0.0
	await physics_ticks(_runner, 3)
	assert_object(whale._passage).is_null()
	var route: Marker3D = Marker3D.new()
	whale.add_child(route)
	var camera: Camera3D = _world.get_viewport().get_camera_3d()
	route.global_position = camera.global_position - camera.global_basis.z * 2.0 - Vector3.UP
	whale.distance = 5.0
	whale._wait = 0.0
	await physics_ticks(_runner, 3)
	assert_object(whale._passage).is_not_null()
	await physics_ticks(_runner, 65)
	assert_object(whale._passage).is_null()
	assert_bool(_walk.player.controls_enabled).is_true()
	assert_object(_world.get_viewport().get_camera_3d()).is_same(camera)
