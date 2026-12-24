extends GameTestSuite
## The great chain by day: it pulls taut once on the way up to Nell's, you keep
## your feet, and the journal remembers it.

const Notes = preload("res://scripts/reading/voyage_notes.gd")
const SCENE: String = "res://scenes/prototype/intro/chain_tug.tscn"

var _tug: ChainTug
var _trigger: StoryTrigger
var _chain: HangingChain
var _player: Player3D
var _runner: GdUnitSceneRunner


func before_test() -> void:
	Game.dialogue.reset()
	_player = new_player_3d_on_floor()
	var world: Node = _player.get_parent()
	_chain = HangingChain.new()
	_chain.top = Vector3(20.0, 30.0, 20.0)
	_chain.bottom = Vector3(-20.0, 0.0, -60.0)
	_chain.sag = 4.0
	world.add_child(_chain)
	_tug = (load(SCENE) as PackedScene).instantiate() as ChainTug
	_tug.chain = _chain
	# Out of the player's way until a test asks for it.
	_tug.position = Vector3(15.0, 0.0, 15.0)
	_tug.swell_seconds = 0.05
	_tug.answer_seconds = 0.05
	world.add_child(_tug)
	_trigger = _tug.get_node(^"Trigger") as StoryTrigger
	_runner = scene_runner(world)
	await physics_ticks(_runner, 3)


func after_test() -> void:
	Game.dialogue.reset()


func test_it_happens_once_on_the_way_to_nells_and_leaves_you_walking() -> void:
	assert_bool(_trigger.play_for(_player)).is_false()
	Game.dialogue.set_flag(&"home_first_watch")
	assert_bool(_trigger.play_for(_player)).is_true()
	assert_bool(_player.controls_enabled).is_true()
	assert_bool(Game.dialogue.is_set(&"home_chain_felt")).is_true()
	assert_bool(_trigger.play_for(_player)).is_false()


func test_it_is_over_once_you_have_reached_nells() -> void:
	Game.dialogue.set_flag(&"home_first_watch")
	Game.dialogue.set_flag(&"home_at_nells")
	assert_bool(_trigger.play_for(_player)).is_false()


func test_the_chain_pulls_tight_and_settles_back() -> void:
	var slack: Vector3 = _chain.point_at(0.5)
	_chain.strain(0.5)
	assert_float(_chain.point_at(0.5).y).is_greater(slack.y)
	assert_vector(_chain.point_at(0.0)).is_equal_approx(_chain.top, Vector3.ONE * 0.01)
	_chain.strain(HangingChain.TUG_SECONDS)
	assert_vector(_chain.point_at(0.5)).is_equal_approx(slack, Vector3.ONE * 0.01)


func test_your_twin_has_something_to_say_about_it() -> void:
	assert_str(_tug.line()).is_not_empty()


func test_the_journal_remembers_it_as_news() -> void:
	Notes.changed(Game.dialogue, &"home_chain_felt")
	assert_bool(Game.dialogue.is_set(Notes.UNREAD[Notes.CHAIN])).is_true()
	var pages: Book = Book.new()
	Notes.append_to(pages, Game.dialogue, Game.quests)
	assert_bool(pages.pages.any(func(page: BookPage) -> bool:
		return page.unread_flag == Notes.UNREAD[Notes.CHAIN])).is_true()
	for leaf: BookPage in pages.pages:
		assert_bool(BookView.fits(leaf)).override_failure_message("a page is too full").is_true()
