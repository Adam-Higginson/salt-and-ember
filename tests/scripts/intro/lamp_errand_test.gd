extends GameTestSuite
## The lamp is bought at Jo's counter (#1063), and nobody can be stuck without it.

const LampErrand = preload("res://scripts/intro/lamp_errand.gd")


func test_a_voyage_on_the_lamp_errand_can_buy_one_with_an_empty_purse() -> void:
	_buys_one([&"home_family_supper", &"home_supper_spice",
			&"home_supper_cut", &"home_supper_served", &"home_lamp_errand", &"home_wood_trip"])
	# From when the sails came before supper.
	_buys_one([&"home_lamp_errand", &"home_wood_trip"])


func _buys_one(flags: Array[StringName]) -> void:
	var state: DialogueState = DialogueState.new()
	for flag: StringName in flags:
		state.set_flag(flag)
	var store: Shop = Shop.load_shop(&"general_store")
	assert_bool(LampErrand.has_lamp(state)).is_false()
	assert_bool(store.has_errand(state)).is_true()
	var visit: ShopSession = ShopSession.new(store, state, Pockets.new())
	assert_int(visit.buy(&"lamp")).is_equal(ShopSession.Result.BOUGHT)
	visit.close()
	assert_bool(LampErrand.has_lamp(state)).is_true()
	assert_bool(store.has_errand(state)).is_false()


## You get the lamp once, from Jo. Clem lighting it at the gate hands you nothing (#995).
func test_the_gate_lights_your_lamp_without_handing_it_to_you_again() -> void:
	var state: DialogueState = DialogueState.new()
	state.set_flag(&"home_lamp")
	var given: Array[StringName] = []
	var talk: DialogueRunner = DialogueRunner.new()
	talk.cue.connect(func(cue: StringName, _args: PackedStringArray) -> void: given.append(cue))
	assert_bool(talk.start(DialogueLibrary.find(&"wood_gate"), state)).is_true()
	for step: int in 20:
		if talk.is_active():
			talk.advance()
	assert_bool(state.is_set(LampErrand.LIT)).is_true()
	assert_array(given).not_contains([&"hold_up"])
