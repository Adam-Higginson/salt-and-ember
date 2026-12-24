extends GameTestSuite
## Tests for tying Jo's kite to a post (#908): it flies from one post at a time, comes back
## to hand, is remembered, and is in by bedtime.

const POST: PackedScene = preload("res://scenes/props/home/kite_post.tscn")

var _player: Player3D
var _first: KitePost
var _second: KitePost


func before_test() -> void:
	Game.dialogue.reset()
	_player = (load("res://scenes/prototype/player.tscn") as PackedScene).instantiate() as Player3D
	auto_free(_player)
	add_child(_player)
	_first = _post(1)
	_second = _post(2)
	_player.toolbar.add(ItemInstance.new(KitePost.KITE))
	await get_tree().process_frame


func after_test() -> void:
	# Models swapped out of the hand are freed at the end of the frame.
	await get_tree().process_frame
	Game.dialogue.reset()


func test_it_flies_from_one_post_and_comes_back_to_hand() -> void:
	assert_bool(_first.tie(_player)).is_true()
	assert_bool(_player.toolbar.has_item(&"kite")).is_false()
	assert_bool(_first.has_kite()).is_true()
	assert_bool(_second.has_kite()).is_false()
	assert_bool(_second.take_down(_player)).is_false()

	assert_bool(_first.take_down(_player)).is_true()
	assert_bool(_player.toolbar.has_item(&"kite")).is_true()
	assert_bool(_first.has_kite()).is_false()


func test_a_saved_voyage_remembers_which_post() -> void:
	_second.tie(_player)
	var saved: Dictionary = Game.dialogue.to_dict()
	Game.dialogue.reset()
	Game.dialogue.restore(saved)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_bool(_second.has_kite()).is_true()
	assert_int(_kites(_second)).is_equal(1)
	assert_int(_kites(_first)).is_equal(0)


func test_its_down_once_the_twins_are_asleep() -> void:
	_first.tie(_player)
	Game.dialogue.set_flag(KitePost.ASLEEP)
	await get_tree().process_frame
	assert_bool(_first.has_kite()).is_false()
	assert_int(_kites(_first)).is_equal(0)


func _post(number: int) -> KitePost:
	var post: KitePost = POST.instantiate() as KitePost
	post.number = number
	auto_free(post)
	add_child(post)
	return post


func _kites(post: KitePost) -> int:
	return post.get_children().filter(func(node: Node) -> bool: return node is Kite).size()
