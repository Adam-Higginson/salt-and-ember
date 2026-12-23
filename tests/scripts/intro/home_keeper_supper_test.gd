extends HomeKeeperSuite
## Saving in Nell's kitchen with supper half made (#878): the pot and the board are
## as they were, and it can still be finished.

const FamilySupper = preload("res://scripts/intro/family_supper.gd")
const SUPPER: NodePath = ^"NellsCottage/FamilySupper"


func test_supper_half_cooked_is_still_half_cooked() -> void:
	var flags: Array[StringName] = SHOPPED.duplicate()
	flags.append_array([&"home_supper_cut", &"home_fillet_taken", &"home_supper_fish_in",
			&"home_supper_thyme_in"] as Array[StringName])
	await open_at(flags, ^"NellsCottage/Marks/kitchen_player", true)
	var pot: VesselContents = _pot()
	assert_int(pot.get_active_reactions().size()).is_equal(1)
	pot.tick(pot.get_active_reactions()[0].reaction.amount * 0.6)
	var cooked: float = pot.get_active_reactions()[0].get_fraction()
	await holds_together(1.0)
	assert_bool(keeper().is_indoors()).is_true()
	pot = _pot()
	assert_float(pot.get_active_reactions()[0].get_fraction()).is_between(cooked, cooked + 0.2)
	# And it finishes.
	pot.tick(pot.get_active_reactions()[0].reaction.amount)
	assert_bool(Game.dialogue.is_set(&"home_supper_ready")).is_true()


func test_the_fillet_in_your_hands_is_the_only_one() -> void:
	var flags: Array[StringName] = SHOPPED.duplicate()
	flags.append_array([&"home_supper_cut", &"home_fillet_taken"] as Array[StringName])
	await open_at(flags, ^"NellsCottage/Marks/kitchen_player", true)
	assert_int(_fillets()).is_equal(1)
	await holds_together(1.0)
	assert_int(_fillets()).is_equal(1)


func _pot() -> VesselContents:
	return (_world.get_node(SUPPER) as FamilySupper).pot


func _fillets() -> int:
	var count: int = 0
	for item: ItemInstance in player().toolbar.get_items():
		if item.item.id == &"herring_fillet":
			count += 1
	return count


func test_nell_can_be_asked_about_supper_after_loading_in_her_kitchen() -> void:
	await open_at([&"quest.home_errand.started", &"home_at_nells"] as Array[StringName],
			^"NellsCottage/Marks/kitchen_player", true)
	assert_str(String(nell().talk)).is_equal("nells_journal")
	await holds_together(3.0)
