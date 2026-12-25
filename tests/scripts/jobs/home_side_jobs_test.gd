extends GameTestSuite
## Tests for the home island's two side jobs (#300): the scene's hauls,
## drop-offs and cues, played through with a real player's toolbar.

const SCENE: String = "res://scenes/prototype/jobs/home_side_jobs.tscn"

var _dialogue: DialogueState
var _pockets: Pockets
var _jobs: Node3D
var _player: Player3D
var _cues: JobCues


func before_test() -> void:
	_dialogue = DialogueState.new()
	_pockets = Pockets.new()
	_player = new_player_3d_on_floor()
	_jobs = (load(SCENE) as PackedScene).instantiate() as Node3D
	# The jobs keep to this test's own flags and purse, not the game's.
	for job: SideJob in _jobs.get_node("Jobs").get_children():
		job.dialogue = _dialogue
		job.pockets = _pockets
	(_jobs.get_node("PurseChip") as PurseChip).pockets = _pockets
	_player.get_parent().add_child(_jobs)
	_cues = _jobs.get_node("Cues") as JobCues
	_cues.player = _player
	# Starts the world, so the jobs are in the tree and can find each other.
	scene_runner(_player.get_parent())


func after_test() -> void:
	# Taking things off the toolbar frees the held model a frame later: let
	# that happen before the test ends, or it's counted as an orphan.
	await get_tree().process_frame
	await get_tree().process_frame


func _job(id: StringName) -> SideJob:
	return SideJob.find(_player.get_tree(), id)


# --- The crabs -------------------------------------------------------------------

func test_hauling_a_pot_gives_a_crab_to_hold() -> void:
	var pot: Haul = _jobs.get_node("CrabPots/Pot1") as Haul

	assert_bool(pot.pick_up(_player)).is_true()

	assert_bool(_player.toolbar.has_item(&"crab")).is_true()
	assert_bool(pot.taken).is_true()
	assert_bool(pot.pick_up(_player)).is_false()


func test_a_pot_stays_when_the_toolbar_is_full() -> void:
	var junk: Item = preload("res://data/items/tomato.tres")
	for i: int in Toolbar.SLOT_COUNT:
		_player.toolbar.add(ItemInstance.new(junk))
	var pot: Haul = _jobs.get_node("CrabPots/Pot1") as Haul

	assert_bool(pot.pick_up(_player)).is_false()
	assert_bool(pot.taken).is_false()


func test_both_crabs_in_the_barrel_finish_the_job_and_the_fisherman_pays() -> void:
	var barrel: Dropoff = _jobs.get_node("CrabBarrel") as Dropoff
	(_jobs.get_node("CrabPots/Pot1") as Haul).pick_up(_player)
	(_jobs.get_node("CrabPots/Pot2") as Haul).pick_up(_player)

	assert_bool(barrel.put_in(_player)).is_true()
	assert_int(_job(&"crabs").state()).is_not_equal(SideJob.State.DONE)
	# The other crab is in hand now, so Use is offered again straight away.
	assert_object(_player.toolbar.top()).is_not_null()
	assert_bool(barrel.put_in(_player)).is_true()

	assert_bool(barrel.is_complete()).is_true()
	assert_int(_job(&"crabs").state()).is_equal(SideJob.State.DONE)
	assert_bool(_player.toolbar.has_item(&"crab")).is_false()
	assert_int(_cues.settle(_player, &"crabs")).is_equal(3)
	assert_int(_pockets.coins).is_equal(3)


func test_the_barrel_only_takes_crabs() -> void:
	var barrel: Dropoff = _jobs.get_node("CrabBarrel") as Dropoff
	_player.toolbar.add(ItemInstance.new(preload("res://data/items/toy_boat.tres")))

	assert_bool(barrel.put_in(_player)).is_false()
	assert_int(barrel.count).is_equal(0)


# --- The cues ---------------------------------------------------------------------

func test_giving_again_does_not_hand_over_a_second_one() -> void:
	assert_bool(_cues.give(_player, &"toy_boat")).is_true()
	_cues.give(_player, &"toy_boat")

	assert_int(_player.toolbar.size()).is_equal(1)


func test_an_unknown_item_is_not_given() -> void:
	assert_bool(_cues.give(_player, &"golden_goose")).is_false()


# --- The toy boat ---------------------------------------------------------------

func test_picking_up_the_boat_finishes_the_job_and_the_twin_takes_it_back() -> void:
	var boat: Haul = _jobs.get_node("ToyBoat") as Haul

	boat.pick_up(_player)

	assert_int(_job(&"boat").state()).is_equal(SideJob.State.DONE)
	assert_int(_cues.settle(_player, &"boat")).is_equal(2)
	assert_bool(_player.toolbar.has_item(&"toy_boat")).is_false()
	assert_int(_pockets.coins).is_equal(2)


func test_nothing_is_paid_twice() -> void:
	(_jobs.get_node("ToyBoat") as Haul).pick_up(_player)
	_cues.settle(_player, &"boat")

	assert_int(_cues.settle(_player, &"boat")).is_equal(0)
	assert_int(_pockets.coins).is_equal(2)


func test_the_jobs_pay_five_coins_in_all() -> void:
	var total: int = 0
	for job: SideJob in _jobs.get_node("Jobs").get_children():
		total += job.pays

	assert_int(total).is_equal(5)


# --- The purse chip ----------------------------------------------------------------

func test_the_purse_chip_shows_what_was_earned() -> void:
	var chip: PurseChip = _jobs.get_node("PurseChip") as PurseChip

	_pockets.earn(3)

	assert_str(chip.text).is_equal("+3")


func test_the_count_of_coins_stays_up_after_the_news_of_them_fades() -> void:
	var chip: PurseChip = _jobs.get_node("PurseChip") as PurseChip
	assert_str(chip.count_text).is_equal("0")

	_pockets.earn(1)

	assert_str(chip.count_text).is_equal("1")
	_pockets.earn(4)
	assert_str(chip.count_text).is_equal("5")


func test_the_chip_says_whether_coins_came_or_went() -> void:
	assert_str(PurseChip.describe(1)).is_equal("+1")
	assert_str(PurseChip.describe(-2)).is_equal("-2")


# --- The dialogue -----------------------------------------------------------------

func test_the_givers_scripts_have_their_job_sections() -> void:
	var wanted: Dictionary[StringName, Array] = {
		&"fisherman": [&"crabs", &"crabs_again", &"crabs_pay", &"crabs_paid"],
		&"twin": [&"boat", &"boat_again", &"boat_pay", &"boat_paid"],
	}
	for who: StringName in wanted:
		var tree: DialogueTree = DialogueLibrary.find(who)
		assert_array(tree.errors).is_empty()
		for section: StringName in wanted[who]:
			assert_bool(tree.has_section(section)) \
					.override_failure_message("%s.dlg has no ~ %s" % [who, section]).is_true()


func test_the_coin_count_steps_aside_while_the_game_is_paused() -> void:
	var chip: PurseChip = _jobs.get_node("PurseChip") as PurseChip
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(chip.is_counting()).is_true()
	get_tree().paused = true
	assert_bool(chip.is_counting()).is_false()
	get_tree().paused = false
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(chip.is_counting()).is_true()
