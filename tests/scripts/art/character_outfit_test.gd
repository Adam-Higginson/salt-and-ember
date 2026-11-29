extends GameTestSuite
## Tests for CharacterOutfit: which of the body is hidden under what's worn,
## an outfit that is a whole model of its own, and the kids' two outfits
## (#278).


func test_a_top_alone_leaves_the_chest_showing() -> void:
	var outfit: CharacterOutfit = CharacterOutfit.new()
	outfit.top = "res://shirt.glb"

	assert_array(Array(outfit.hidden_bones())).is_empty()


func test_a_top_closed_to_the_neck_hides_the_body_under_it() -> void:
	var outfit: CharacterOutfit = CharacterOutfit.new()
	outfit.top = "res://shirt.glb"
	outfit.closed_top = true

	var hidden: PackedStringArray = outfit.hidden_bones()
	# By a Meshy rig's names and by the humanoid's.
	for bone: String in ["Spine02", "Spine01", "Chest", "UpperChest", "LeftShoulder"]:
		assert_bool(hidden.has(bone)).override_failure_message(bone).is_true()
	# The neck and head stay.
	assert_bool(hidden.has("Neck")).is_false()
	assert_bool(hidden.has("Head")).is_false()


func test_sleeves_hide_as_much_of_the_arms_as_they_cover() -> void:
	var outfit: CharacterOutfit = CharacterOutfit.new()
	outfit.top = "res://shirt.glb"
	outfit.elbow_sleeves = true

	var rolled: PackedStringArray = outfit.hidden_bones()
	assert_bool(rolled.has("LeftUpperArm")).is_true()
	assert_bool(rolled.has("RightArm")).is_true()
	assert_bool(rolled.has("LeftLowerArm")).override_failure_message(
			"the forearms show below rolled sleeves").is_false()

	outfit.long_sleeves = true
	var long: PackedStringArray = outfit.hidden_bones()
	assert_bool(long.has("LeftLowerArm")).is_true()
	assert_bool(long.has("RightForeArm")).is_true()
	assert_bool(long.has("LeftHand")).override_failure_message("the hands show").is_false()


func test_sleeves_hide_nothing_without_a_top() -> void:
	var outfit: CharacterOutfit = CharacterOutfit.new()
	outfit.long_sleeves = true
	outfit.closed_top = true

	assert_array(Array(outfit.hidden_bones())).is_empty()


func test_trousers_and_boots_together_hide_the_shins() -> void:
	var outfit: CharacterOutfit = CharacterOutfit.new()
	outfit.legs = "res://trousers.glb"
	assert_bool(outfit.hidden_bones().has("LeftLowerLeg")).is_false()

	outfit.feet = "res://boots.glb"
	var hidden: PackedStringArray = outfit.hidden_bones()
	for bone: String in ["Hips", "LeftUpperLeg", "LeftLowerLeg", "RightFoot", "RightToes"]:
		assert_bool(hidden.has(bone)).override_failure_message(bone).is_true()


func test_an_outfit_can_be_a_model_of_its_own_if_its_file_is_there() -> void:
	var outfit: CharacterOutfit = CharacterOutfit.new()
	assert_bool(outfit.is_model()).is_false()

	outfit.model = "res://assets/third_party/meshy/nobody/dressed.glb"
	assert_bool(outfit.is_model()).override_failure_message("missing file").is_false()

	outfit.model = "res://tests/fixtures/character/outfit.tscn"
	assert_bool(outfit.is_model()).is_true()


func test_the_kids_wear_the_linen_shirt_every_day() -> void:
	for kid: String in ["kid_boy", "kid_girl"]:
		var outfit: CharacterOutfit = load("res://data/art/outfits/%s_everyday.tres" % kid) \
				as CharacterOutfit
		assert_str(outfit.top).override_failure_message(kid).ends_with("/linen_shirt.glb")
		assert_bool(outfit.elbow_sleeves).is_true()
		assert_bool(outfit.closed_top).is_true()
		assert_bool(outfit.tucks_hair).is_false()
		_assert_kids_own(outfit, kid)


func test_at_sea_the_kids_wear_the_coat_and_sea_boots_with_their_hair_tucked_in() -> void:
	for kid: String in ["kid_boy", "kid_girl"]:
		var outfit: CharacterOutfit = load("res://data/art/outfits/%s_sea.tres" % kid) \
				as CharacterOutfit
		assert_str(outfit.top).override_failure_message(kid).ends_with("/sea_coat.glb")
		assert_str(outfit.feet).ends_with("/sea_feet.glb")
		assert_bool(outfit.long_sleeves).is_true()
		assert_bool(outfit.closed_top).is_true()
		assert_bool(outfit.tucks_hair).is_true()
		_assert_kids_own(outfit, kid)


# Every piece of [param outfit] is fitted to [param kid] (in its own folder).
func _assert_kids_own(outfit: CharacterOutfit, kid: String) -> void:
	var pieces: Dictionary[StringName, String] = outfit.pieces()
	assert_int(pieces.size()).is_equal(3)
	for slot: StringName in pieces:
		assert_str(pieces[slot]).override_failure_message("%s %s" % [kid, slot]) \
				.starts_with("res://assets/third_party/meshy/%s/layers/" % kid)
