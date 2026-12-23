extends GameTestSuite
## A voyage from before Jo handed the lamp over with the spice (#862) can still
## be on the errand for one, with or without the coins it used to cost.

const LampErrand = preload("res://scripts/intro/lamp_errand.gd")


func test_a_voyage_on_the_lamp_errand_is_handed_one_for_nothing() -> void:
	var state: DialogueState = DialogueState.new()
	for flag: StringName in [&"home_family_supper", &"shop.general_store.spice_packet",
			&"home_supper_cut", &"home_supper_served", &"home_lamp_errand", &"home_wood_trip"]:
		state.set_flag(flag)
	var store: Shop = Shop.load_shop(&"general_store")
	assert_bool(LampErrand.has_lamp(state)).is_false()
	assert_bool(store.has_errand(state)).is_true()
	var talk: DialogueRunner = DialogueRunner.new()
	assert_bool(talk.start(DialogueLibrary.find(store.errand), state)).is_true()
	for step: int in 20:
		if talk.is_active():
			talk.advance()
	assert_bool(LampErrand.has_lamp(state)).is_true()
	assert_bool(store.has_errand(state)).is_false()
