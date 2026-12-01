extends GameTestSuite
## Tests for the quest guide (#327): the lantern leans to the lead quest's
## target, the priority rule, and a nudge when you dawdle. (The home errand's
## own lean through the real island is in home_errand_test.gd.)

var _player: Player3D
var _runner: GdUnitSceneRunner
var _state: DialogueState
var _book: QuestBook
var _guide: QuestGuide
var _lead: Marker3D


func before_test() -> void:
	_player = new_player_3d_on_floor()
	_state = DialogueState.new()
	var near: Quest = _quest(&"near", 1, &"near_spot")
	var far: Quest = _quest(&"far", 5, &"far_spot")
	_book = QuestBook.new(_state, [near, far])
	var world: Node = _player.get_parent()
	new_marker(world, &"marks", "NearSpot", Transform3D(Basis.IDENTITY, Vector3(3, 0, 0)))
	new_marker(world, &"marks", "FarSpot", Transform3D(Basis.IDENTITY, Vector3(0, 0, 9)))
	_guide = QuestGuide.new()
	_guide.book = _book
	_lead = Marker3D.new()
	_guide.lead = _lead
	_guide.add_child(_lead)
	world.add_child(_guide)
	_runner = scene_runner(world)


func _quest(id: StringName, priority: int, target: StringName) -> Quest:
	var quest: Quest = Quest.new()
	quest.id = id
	quest.priority = priority
	quest.remarks = &"home_errand"
	var stage: QuestStage = QuestStage.new()
	stage.id = &"go"
	stage.done_when = "arrived_%s" % id
	stage.hint_target = target
	stage.nudge = &"nudge_asked"
	quest.stages = [stage]
	return quest


func test_it_leans_to_nothing_until_enabled_and_a_quest_is_going() -> void:
	_book.start(&"near")
	await physics_ticks(_runner, 2)
	assert_bool(_lead.is_in_group(LanternSpirit.LEADS_TO_GROUP)).is_false()
	_guide.enabled = true
	await physics_ticks(_runner, 2)
	assert_bool(_lead.is_in_group(LanternSpirit.LEADS_TO_GROUP)).is_true()
	assert_vector(_lead.global_position).is_equal_approx(Vector3(3, 0, 0), Vector3.ONE * 0.01)


func test_the_higher_priority_quest_wins_and_the_lean_moves_on_when_its_done() -> void:
	_guide.enabled = true
	var led: Array[String] = []
	_guide.led_to.connect(func(quest: Quest, target: StringName) -> void:
			led.append("%s>%s" % [quest.id if quest != null else "-", target]))
	_book.start(&"near")
	_book.start(&"far")
	await physics_ticks(_runner, 2)
	assert_vector(_lead.global_position).is_equal_approx(Vector3(0, 0, 9), Vector3.ONE * 0.01)
	_state.set_flag(&"arrived_far")
	await physics_ticks(_runner, 2)
	assert_vector(_lead.global_position).is_equal_approx(Vector3(3, 0, 0), Vector3.ONE * 0.01)
	_state.set_flag(&"arrived_near")
	await physics_ticks(_runner, 2)
	assert_bool(_lead.is_in_group(LanternSpirit.LEADS_TO_GROUP)).is_false()
	assert_array(led).is_equal(["far>far_spot", "near>near_spot", "->"])


func test_a_target_that_is_not_in_the_scene_is_skipped() -> void:
	_guide.enabled = true
	_book.start(&"near")
	_book.find(&"far").stages[0].hint_target = &"nowhere"
	_book.start(&"far")
	await physics_ticks(_runner, 2)
	assert_vector(_lead.global_position).is_equal_approx(Vector3(3, 0, 0), Vector3.ONE * 0.01)


func test_dawdling_gets_the_stages_nudge() -> void:
	var spirit: LanternSpirit = lantern_at_shoulder(_player)
	spirit.visible = true
	_guide.enabled = true
	_guide.nudge_seconds = 0.5
	var nudges: Array[StringName] = []
	_guide.nudged.connect(func(_quest: Quest, moment: StringName) -> void: nudges.append(moment))
	_book.start(&"near")
	await physics_ticks(_runner, 20)
	assert_array(nudges).is_empty()
	assert_float(_guide.idle_seconds()).is_greater(0.0)
	await physics_ticks(_runner, 30)
	assert_array(nudges).is_equal([&"nudge_asked"])
	assert_str(spirit.saying()).is_not_empty()
