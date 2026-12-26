extends GameTestSuite
## Tests for the knife changing hands (#989): your hand closes on its handle, the
## knife goes with it, and your wrist isn't bent back to do it. The hands are only
## there with the real art; without it (CI) there's nothing to hand over.

const PACKS: Array[String] = [
	"res://assets/third_party/quaternius_ual1/Universal Animation Library[Standard]/"
			+ "Unreal-Godot/UAL1_Standard.glb",
	"res://assets/third_party/quaternius_ual2/Universal Animation Library 2[Standard]/"
			+ "Unreal-Godot/UAL2_Standard.glb",
]


func after_test() -> void:
	CharacterModel.packs_enabled = false


func test_the_boy_takes_the_knife_by_its_handle() -> void:
	await _check_the_handover("boy")


func test_the_girl_takes_the_knife_by_its_handle() -> void:
	await _check_the_handover("girl")


## It is put away at its cue and again when any talk ends (#1063): the second time
## there must be nothing left of the first, or a release build crashes.
func test_putting_it_away_leaves_nothing_behind() -> void:
	var gift: KnifeGift = KnifeGift.new()
	auto_free(gift)
	add_child(gift)
	var made: Array[StringName] = [&"_knife", &"_rest_mark", &"_grip_mark"]
	for part: StringName in made:
		var mark: Marker3D = Marker3D.new()
		gift.add_child(mark)
		gift.set(part, mark)
	gift.handle(&"knife", PackedStringArray(["away"]))
	await get_tree().process_frame
	for part: StringName in made:
		# Something freed counts as null when compared, but not when written out.
		assert_str(str(gift.get(part))).override_failure_message(
				"%s is still held after it was freed" % part).not_contains("Freed")
	assert_int(gift.get_child_count()).is_equal(0)


func _check_the_handover(twin: String) -> void:
	CharacterModel.packs_enabled = true
	var room: Node3D = Node3D.new()
	auto_free(room)
	add_child(room)
	var nell: CharacterModel = _person(room, "nell", Vector3(0.0, 0.0, 0.0), PI)
	var you: CharacterModel = _person(room, "twin_%s" % twin, Vector3(0.0, 0.0, 0.7), 0.0)
	if nell.skeleton == null or you.skeleton == null:
		return
	var gift: KnifeGift = KnifeGift.new()
	room.add_child(gift)
	var knife: Node3D = Node3D.new()
	auto_free(knife)
	await get_tree().physics_frame
	nell.direct(&"Knife_Offer", &"hold")
	you.direct(&"Knife_Reach", &"hold")

	gift.offer_between(nell, you, knife)
	await get_tree().create_timer(1.8).timeout
	assert_bool(gift.is_taken()).is_false()
	# Your open hand has reached the handle: no bent-back wrist on the way in.
	var reaching: Array[float] = await _as_drawn(gift, you)
	assert_float(reaching[1]).override_failure_message(
			"reaching, your wrist is bent %.0f degrees" % reaching[1]).is_less(45.0)
	nell.direct(&"Knife_Let_Go", &"hold")
	you.direct(&"Knife_Grasp", &"hold")
	gift.handle(&"knife", PackedStringArray(["pass"]))
	await get_tree().create_timer(2.0).timeout

	assert_bool(gift.is_taken()).is_true()
	var seen: Array[float] = await _as_drawn(gift, you)
	assert_float(seen[0]).override_failure_message("the handle is %.3f m out of the fist" % seen[0]) \
			.is_less(0.005)
	assert_float(seen[1]).override_failure_message("your wrist is bent %.0f degrees" % seen[1]) \
			.is_less(45.0)

	gift.handle(&"knife", PackedStringArray(["away"]))
	assert_object(gift.knife()).is_null()


# How far the handle is from the middle of your fist, in metres, and how far your
# wrist is bent, in degrees: read as it's drawn, with the arm where it reached to.
func _as_drawn(gift: KnifeGift, you: CharacterModel) -> Array[float]:
	var skeleton: Skeleton3D = you.skeleton
	var seen: Array[float] = []
	var measure: Callable = func() -> void:
		var hand: Transform3D = skeleton.get_bone_global_pose(
				skeleton.find_bone(you.bone_name("hand_r")))
		var elbow: Vector3 = skeleton.get_bone_global_pose(
				skeleton.find_bone(you.bone_name("lowerarm_r"))).origin
		var held: Vector3 = gift.your_hand().handle_in_hand().origin
		seen.assign([held.distance_to(gift.knife().global_transform * KnifeGift.GRIP),
				rad_to_deg((hand.origin - elbow).angle_to(hand.basis.y))])
	skeleton.skeleton_updated.connect(measure)
	await get_tree().create_timer(0.2).timeout
	skeleton.skeleton_updated.disconnect(measure)
	return seen


func _person(room: Node3D, who: String, at: Vector3, facing: float) -> CharacterModel:
	var holder: Node3D = Node3D.new()
	holder.position = at
	holder.rotation.y = facing
	room.add_child(holder)
	var model: CharacterModel = CharacterModel.new()
	model.parts_override = load("res://data/characters/cast/%s.tres" % who) as CharacterParts
	model.animation_files = PackedStringArray(PACKS)
	holder.add_child(model)
	return model
