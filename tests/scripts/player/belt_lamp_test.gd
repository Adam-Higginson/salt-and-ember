extends GameTestSuite
## The lamp on the belt (#849): there once it's yours, lit once Clem lights it,
## kept in the save, and left at home when the twins go to bed.

var _lamp: BeltLamp
var _player: Player3D


func before_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()
	_player = (load("res://scenes/prototype/player.tscn") as PackedScene).instantiate() as Player3D
	auto_free(_player)
	add_child(_player)
	_lamp = _player.find_child("BeltLamp", true, false) as BeltLamp


func after_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()


func test_it_hangs_there_from_buying_it_until_bed() -> void:
	assert_bool(_lamp.visible).is_false()
	Game.dialogue.set_flag(&"home_lamp")
	assert_bool(_lamp.visible).is_true()
	assert_bool(_lantern().lit).is_false()
	Game.dialogue.set_flag(&"home_lamp_lit")
	assert_bool(_lantern().lit).is_true()
	Game.dialogue.restore(Game.dialogue.to_dict())
	assert_bool(_lamp.visible and _lantern().lit).is_true()
	Game.dialogue.set_flag(&"home_twins_asleep")
	assert_bool(_lamp.visible).is_false()


func test_a_place_putting_out_its_lanterns_leaves_yours_alone() -> void:
	Game.dialogue.set_flag(&"home_lamp")
	Game.dialogue.set_flag(&"home_lamp_lit")
	get_tree().call_group(Lantern.GROUP, &"set_lit", false)
	assert_bool(_lantern().lit).is_true()


# Voyages from when Clem lent the key (#849).
func test_an_older_voyage_already_sent_to_the_wood_has_its_lamp() -> void:
	for opened: bool in [false, true]:
		var old: Dictionary = {"flags": {"home_wood_trip": 1},
				"pockets": {"coins": 3, "keepsakes": [], "wood_unlocked": opened}}
		SaveGame.restore(old, null, null, Game.dialogue, Game.pockets)
		assert_bool(_lamp.visible).is_true()
		assert_bool(_lantern().lit).is_equal(opened)


func test_a_voyage_still_buying_one_is_not_given_it() -> void:
	var fresh: Dictionary = {"flags": {"home_wood_trip": 1, "home_lamp_errand": 1}}
	SaveGame.restore(fresh, null, null, Game.dialogue, Game.pockets)
	assert_bool(_lamp.visible).is_false()


func _lantern() -> Lantern:
	return _lamp.get_node(^"Lantern") as Lantern
