extends GameTestSuite
## The twins' finds in the hideout and at the summit (#446): each sets its own
## flag once, and keeps it through a save.

var _player: Player3D


func before_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()


func after_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()


func test_the_twins_finds_set_their_flags_once_and_survive_a_save() -> void:
	var world: Node3D = await _world("res://scenes/props/home/siblings_hideout.tscn")
	var summit: PackedScene = load("res://scenes/props/home/summit_lookout.tscn") as PackedScene
	world.add_child(summit.instantiate())
	var finds: Array[Find] = []
	for node: Node in world.find_children("*", "Node3D", true, false):
		if node is Find:
			finds.append(node as Find)
	# The new flag must not replace or reuse a discovery from existing saves.
	var original: Array[Find] = finds.filter(func(item: Find) -> bool:
		return item.id.begins_with("hideout_"))
	assert_int(original.size()).is_equal(5)
	var ids: Array[StringName] = []
	for item: Find in finds:
		assert_bool(ids.has(item.id)).is_false()
		ids.append(item.id)
	assert_bool(ids.has(&"twins_flag")).is_true()
	var player: Player3D = _player
	var tin: Find = world.find_child("TreasureTin", true, false) as Find
	var count: Array[int] = [0]
	tin.found.connect(func(_who: Player3D) -> void: count[0] += 1)
	tin.use(player)
	tin.use(player)
	assert_int(count[0]).is_equal(1)
	assert_bool(Game.dialogue.is_set(&"find_hideout_tin")).is_true()
	# The summit telescope must still use the flag written by the old hideout.
	var glass: Find = world.find_child("Spyglass", true, false) as Find
	glass.found.connect(func(_who: Player3D) -> void: count[0] += 1)
	glass.use(player)
	glass.use(player)
	assert_int(count[0]).is_equal(2)
	var saved: Dictionary = Game.dialogue.to_dict()
	Game.dialogue.reset()
	assert_bool(Game.dialogue.is_set(&"find_hideout_tin")).is_false()
	assert_bool(Game.dialogue.is_set(&"find_hideout_spyglass")).is_false()
	Game.dialogue.restore(saved)
	assert_bool(Game.dialogue.is_set(&"find_hideout_tin")).is_true()
	assert_bool(Game.dialogue.is_set(&"find_hideout_spyglass")).is_true()
	assert_bool(glass.is_found()).is_true()


# A running world with a player and a conversation, and the scene at [param path].
func _world(path: String) -> Node3D:
	_player = new_player_3d_on_floor()
	new_conversation(_player)
	var node: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	_player.get_parent().add_child(node)
	await physics_ticks(scene_runner(_player.get_parent()), 2)
	return node
