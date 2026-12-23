extends GameTestSuite
## The three pictures of what supper needs (#862): up from Nell's ask until you
## have all three, whatever order they come in.

const Shopping = preload("res://scripts/intro/shopping.gd")
const THINGS: Array[StringName] = [Shopping.HERRING, Shopping.SPICE, Shopping.THYME]

var _list: SupperList
var _state: DialogueState


func before_test() -> void:
	_state = DialogueState.new()
	_list = SupperList.new()
	auto_free(_list)
	add_child(_list)


func test_it_stays_up_until_the_last_thing_whatever_the_order() -> void:
	for first: int in THINGS.size():
		_state.reset()
		_list.refresh(_state, true)
		assert_bool(_shown()).is_false()
		_state.set_flag(&"home_family_supper")
		_list.refresh(_state)
		for i: int in THINGS.size():
			_list.step(_state, true, 600.0)
			assert_bool(_shown()).is_true()
			var next: int = (first + i) % THINGS.size()
			assert_bool(_list.got[next]).is_false()
			_state.set_flag(THINGS[next])
			_list.refresh(_state)
			assert_bool(_list.got[next]).is_true()
		# The last tick can be seen before they go, but not behind a conversation.
		_list.step(_state, false, 600.0)
		assert_bool(_list.visible).is_false()
		assert_bool(_shown()).is_true()
		_list.step(_state, true, 600.0)
		assert_bool(_shown()).is_false()


func test_a_voyage_loaded_later_on_shows_nothing() -> void:
	_state.set_flag(&"home_family_supper")
	_list.refresh(_state)
	assert_bool(_shown()).is_true()
	_state.set_flag(&"home_supper_cut")
	_list.refresh(_state, true)
	assert_bool(_shown()).is_false()


func _shown() -> bool:
	_list.step(_state, true, 0.0)
	return _list.visible
