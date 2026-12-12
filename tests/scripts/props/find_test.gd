extends GameTestSuite
## Tests for Find, the home island's optional finds (#301): the shell in the
## rock pool (taken, into your pockets) and the carving (looked at).

var _player: Player3D
var _conversation: Conversation


func before_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()


func after_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()


func test_taking_the_shell_puts_it_in_your_pockets() -> void:
	var pool: Find = await _build("res://scenes/props/home/rock_pool.tscn") as Find

	assert_str(pool.prompt()).is_equal("Take the shell")
	pool.use(_player)

	assert_bool(Game.pockets.has(&"shell")).is_true()
	assert_bool(Game.dialogue.is_set(&"find_shell")).is_true()
	assert_bool(pool.taken_node.visible).is_false()
	assert_str(pool.prompt()).is_equal("")


func test_the_shell_is_taken_only_once() -> void:
	var pool: Find = await _build("res://scenes/props/home/rock_pool.tscn") as Find
	var count: Array[int] = [0]
	pool.found.connect(func(_who: Player3D) -> void: count[0] += 1)

	pool.use(_player)
	pool.use(_player)

	assert_int(count[0]).is_equal(1)
	assert_int(Game.pockets.keepsakes().size()).is_equal(1)


func test_a_shell_already_taken_is_gone_when_you_come_back() -> void:
	Game.dialogue.set_flag(&"find_shell")

	var pool: Find = await _build("res://scenes/props/home/rock_pool.tscn") as Find

	assert_bool(pool.taken_node.visible).is_false()
	assert_str(pool.prompt()).is_equal("")


func test_the_carving_can_be_looked_at_again_and_again() -> void:
	var tower: BellTower = await _build("res://scenes/props/home/bell_tower.tscn") as BellTower
	var carving: Find = tower.get_node("CarvingFind") as Find
	var count: Array[int] = [0]
	carving.found.connect(func(_who: Player3D) -> void: count[0] += 1)

	assert_str(carving.prompt()).is_equal("Look at the carving")
	carving.use(_player)
	carving.use(_player)

	assert_int(count[0]).is_equal(1)
	assert_bool(Game.dialogue.is_set(&"find_carving")).is_true()
	assert_str(carving.prompt()).is_equal("Look at the carving")
	assert_bool(Game.pockets.has(&"carving")).is_false()


func test_looking_plays_the_narrators_lines() -> void:
	var tower: BellTower = await _build("res://scenes/props/home/bell_tower.tscn") as BellTower
	var carving: Find = tower.get_node("CarvingFind") as Find

	carving.use(_player)

	assert_bool(_conversation.is_active()).is_true()
	assert_str(String(_conversation.section())).is_equal("bell_tower_carving")


func test_every_find_has_lines_and_the_bell_ringer_knows_the_carving() -> void:
	var look: DialogueTree = DialogueLibrary.reread(Find.CUTSCENE)
	assert_bool(look.has_section(&"rock_pool_shell")).is_true()
	assert_bool(look.has_section(&"bell_tower_carving")).is_true()
	var bell_ringer: DialogueTree = DialogueLibrary.reread(&"bell_ringer")
	assert_array(bell_ringer.errors).is_empty()
	assert_bool(bell_ringer.has_section(&"carving")).is_true()


func test_the_bell_ringer_only_talks_of_the_carving_once_youve_seen_it() -> void:
	var tree: DialogueTree = DialogueLibrary.reread(&"bell_ringer")
	var state: DialogueState = DialogueState.new()
	var runner: DialogueRunner = DialogueRunner.new()
	runner.start(tree, state, &"ask")
	assert_int(_replies(runner).size()).is_equal(3)
	assert_array(_replies(runner)).contains(["(Why the felt on your shutters?)"])
	assert_array(_replies(runner)).not_contains(["(Ask about the carving)"])

	state.set_flag(&"find_carving")
	runner.start(tree, state, &"ask")

	assert_int(_replies(runner).size()).is_equal(4)
	assert_array(_replies(runner)).contains(["(Ask about the carving)"])


# What a runner is offering, as the texts of the replies.
func _replies(runner: DialogueRunner) -> Array[String]:
	var texts: Array[String] = []
	for choice: DialogueStep in runner.choices:
		texts.append(choice.text)
	return texts


# A running world: a player and a conversation, and the scene at [param path].
func _build(path: String) -> Node3D:
	_player = new_player_3d_on_floor()
	_conversation = new_conversation(_player)
	var scene: PackedScene = load(path) as PackedScene
	var node: Node3D = scene.instantiate() as Node3D
	_player.get_parent().add_child(node)
	# Running the world is what readies the nodes in it.
	var runner: GdUnitSceneRunner = scene_runner(_player.get_parent())
	await physics_ticks(runner, 2)
	return node
