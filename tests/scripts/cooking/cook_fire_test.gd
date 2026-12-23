extends GameTestSuite
## A campfire that cooks fish (#873), and what a save remembers of it (#905).

const HERRING: Item = preload("res://data/items/herring.tres")


func test_a_fish_over_the_flames_is_still_there_after_loading() -> void:
	var fire: CookFire = _fire()
	assert_dict(fire.to_dict()).is_empty()
	assert_bool(fire.lay(ItemInstance.new(HERRING))).is_true()
	fire._physics_process(fire.cook_seconds * 0.5)

	var loaded: CookFire = _fire()
	loaded.restore(fire.to_dict())
	assert_bool(loaded.is_cooked()).is_false()
	loaded._physics_process(fire.cook_seconds * 0.6)
	assert_bool(loaded.is_cooked()).is_true()

	var again: CookFire = _fire()
	again.restore(loaded.to_dict())
	assert_bool(again.is_cooked()).is_true()
	again.restore({})
	assert_object(again.item).is_null()


func _fire() -> CookFire:
	var fire: CookFire = CookFire.new()
	var reach: Interactable3D = Interactable3D.new()
	fire.reach = reach
	fire.add_child(reach)
	auto_free(fire)
	add_child(fire)
	return fire
