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


func test_the_journal_has_it_waiting_until_you_are_given_the_journal() -> void:
	Notes.changed(Game.dialogue, &"home_chain_felt")
	assert_bool(Game.dialogue.is_set(Notes.CHAIN)).is_true()
	assert_bool(Game.dialogue.is_set(Notes.UNREAD[Notes.CHAIN])).is_false()


func test_the_journal_calls_it_news_once_you_carry_it() -> void:
	Game.dialogue.set_flag(&"home_journal")
	Notes.changed(Game.dialogue, &"home_chain_felt")
	var pages: Book = Book.new()
	Notes.append_to(pages, Game.dialogue, Game.quests)
	assert_bool(pages.pages.any(func(page: BookPage) -> bool:
		return page.unread_flag == Notes.UNREAD[Notes.CHAIN])).is_true()
	for leaf: BookPage in pages.pages:
		assert_bool(BookView.fits(leaf)).override_failure_message("a page is too full").is_true()


func test_the_way_to_nells_goes_through_the_spot() -> void:
	# Read from the island's file: building the whole island for this is slow.
	var island: SceneState = (load("res://scenes/prototype/intro/home_waters.tscn")
			as PackedScene).get_state()
	var shape: CollisionShape3D = _tug.get_node(^"Trigger/Shape") as CollisionShape3D
	var half: Vector3 = (shape.shape as BoxShape3D).size / 2.0
	var placed: Transform3D = _placed(island, &"ChainTug", "transform", Transform3D.IDENTITY)
	var box: Transform3D = placed * _trigger.transform * shape.transform
	var on_way: Transform3D = _placed(island, &"NellsWay", "transform", Transform3D.IDENTITY)
	var curve: Curve3D = _placed(island, &"NellsWay", "curve", null)
	var through: bool = false
	for point: Vector3 in curve.get_baked_points():
		var local: Vector3 = box.affine_inverse() * (on_way * point)
		through = through or (local.abs() - half).max(Vector3.ZERO) == Vector3.ZERO
	assert_bool(through).is_true()


# What the scene file sets [param property] to on its node [param named].
func _placed(scene: SceneState, named: StringName, property: String,
		otherwise: Variant) -> Variant:
	for node: int in scene.get_node_count():
		if scene.get_node_name(node) != named:
			continue
		for index: int in scene.get_node_property_count(node):
			if scene.get_node_property_name(node, index) == property:
				return scene.get_node_property_value(node, index)
	return otherwise
