extends GameTestSuite
## Tests for SideJob: the state of one paid job, kept in a flag (#300).

var _dialogue: DialogueState
var _pockets: Pockets
var _job: SideJob


func before_test() -> void:
	_dialogue = DialogueState.new()
	_pockets = Pockets.new()
	_job = SideJob.new()
	_job.id = &"crabs"
	_job.pays = 3
	_job.dialogue = _dialogue
	_job.pockets = _pockets
	auto_free(_job)


func test_a_job_starts_new_and_keeps_its_state_in_a_flag() -> void:
	assert_int(_job.state()).is_equal(SideJob.State.NEW)
	assert_str(String(_job.flag())).is_equal("job_crabs")

	_job.take()

	assert_int(_dialogue.value(&"job_crabs")).is_equal(SideJob.State.TAKEN)


func test_the_order_is_new_taken_done_paid() -> void:
	_job.take()
	assert_int(_job.state()).is_equal(SideJob.State.TAKEN)

	_job.finish()
	assert_int(_job.state()).is_equal(SideJob.State.DONE)
	assert_bool(_job.is_owed()).is_true()

	assert_int(_job.pay()).is_equal(3)
	assert_int(_job.state()).is_equal(SideJob.State.PAID)


func test_a_job_can_be_done_before_it_is_taken() -> void:
	_job.finish()

	assert_int(_job.state()).is_equal(SideJob.State.DONE)
	assert_int(_job.pay()).is_equal(3)


func test_it_pays_nothing_until_it_is_done() -> void:
	assert_int(_job.pay()).is_equal(0)
	_job.take()
	assert_int(_job.pay()).is_equal(0)
	assert_int(_pockets.coins).is_equal(0)


func test_it_pays_once() -> void:
	_job.finish()
	_job.pay()

	assert_int(_job.pay()).is_equal(0)
	assert_int(_pockets.coins).is_equal(3)


func test_a_paid_job_cannot_be_taken_or_finished_again() -> void:
	_job.finish()
	_job.pay()

	_job.take()
	_job.finish()

	assert_int(_job.state()).is_equal(SideJob.State.PAID)
	assert_int(_job.pay()).is_equal(0)


func test_it_says_when_it_pays_and_when_its_state_changes() -> void:
	var paid: Array[int] = []
	var states: Array[int] = []
	_job.paid.connect(func(coins: int) -> void: paid.append(coins))
	_job.state_changed.connect(func(state: SideJob.State) -> void: states.append(state))

	_job.take()
	_job.finish()
	_job.pay()

	assert_array(states).is_equal([1, 2, 3])
	assert_array(paid).is_equal([3])


func test_jobs_are_found_by_their_id() -> void:
	var holder: Node = Node.new()
	auto_free(holder)
	holder.add_child(_job)
	var other: SideJob = SideJob.new()
	other.id = &"boat"
	other.dialogue = _dialogue
	other.pockets = _pockets
	holder.add_child(other)
	var runner: GdUnitSceneRunner = scene_runner(holder)
	var tree: SceneTree = runner.scene().get_tree()

	assert_object(SideJob.find(tree, &"boat")).is_same(other)
	assert_object(SideJob.find(tree, &"crabs")).is_same(_job)
	assert_object(SideJob.find(tree, &"nothing")).is_null()
