extends GameTestSuite
## Checks the fallback from a missing whole-character asset, and the two
## kids (#278): both load, wear two outfits, have a clip for every move the
## game asks for, and (where the art is there) carry the bones it asks for.

const KIDS: PackedStringArray = ["res://data/characters/kid_boy.tres",
		"res://data/characters/kid_girl.tres"]
## The twins as the game plays them.
const TWINS: PackedStringArray = ["res://data/characters/cast/twin_boy.tres",
		"res://data/characters/cast/twin_girl.tres"]
## The moves set out in data the player's character is asked to play.
const MOVE_FILES: PackedStringArray = ["res://data/combat/backflip.tres",
		"res://data/combat/roll.tres", "res://data/combat/sidehop.tres",
		"res://data/combat/chop.tres", "res://data/combat/slice.tres",
		"res://data/combat/cleave.tres", "res://data/combat/fillet.tres",
		"res://data/combat/weak_spin.tres"]
## Moves asked for by name elsewhere: the chest, the water butt, the
## bunk, the castaway in the water and the grave.
const NAMED_MOVES: PackedStringArray = ["Chest_Open", "Farm_Harvest", "Farm_Watering",
		"LayToIdle", "Sitting_Exit", "Sitting_Idle", "Swim_Idle", "Zombie_Idle"]


func test_a_whole_character_whose_file_is_missing_is_not_whole() -> void:
	var parts: CharacterParts = CharacterParts.new()
	parts.whole = "res://assets/third_party/no_such_pack/nobody.glb"
	assert_bool(parts.is_whole()).is_false()
	# So the look falls back to its pack parts, and is only complete if
	# those are there.
	assert_bool(parts.is_complete()).is_false()


func test_a_look_with_no_whole_character_is_not_whole() -> void:
	assert_bool(CharacterParts.new().is_whole()).is_false()


func test_both_kids_are_whole_meshy_characters_with_two_outfits() -> void:
	for path: String in KIDS:
		var kid: CharacterParts = load(path) as CharacterParts
		assert_str(kid.whole).override_failure_message(path) \
				.starts_with("res://assets/third_party/meshy/kid_")
		assert_str(kid.whole).ends_with("/rig/rigged_character_fingers.glb")
		assert_object(kid.whole_outfit).override_failure_message(path).is_not_null()
		assert_bool(kid.whole_wardrobe.has(&"sea")).override_failure_message(path).is_true()
		assert_object(kid.outfit_named(&"sea")).is_same(kid.whole_wardrobe[&"sea"])
		assert_object(kid.outfit_named(&"")).is_same(kid.whole_outfit)
		assert_object(kid.outfit_named(&"no_such_outfit")).is_same(kid.whole_outfit)
		# Without the Meshy art, the pack character stands in, then the greybox.
		for file: String in kid.files():
			assert_str(file).starts_with("res://assets/third_party/")


func test_the_kids_move_alike() -> void:
	var boy: CharacterParts = load(KIDS[0]) as CharacterParts
	var girl: CharacterParts = load(KIDS[1]) as CharacterParts

	assert_array(boy.whole_clips.keys()).contains_exactly_in_any_order(girl.whole_clips.keys())
	for move: StringName in boy.whole_clips:
		assert_str(girl.whole_clips[move]).is_equal(boy.whole_clips[move])
	assert_array(Array(boy.whole_from_packs)).is_equal(Array(girl.whole_from_packs))


func test_each_kid_has_a_clip_for_every_move_the_game_asks_for() -> void:
	# The packs the first two bodies move by have no way back from every cut. Without one the
	# model goes straight to standing, so only the twins are asked for those.
	var settles: Array[StringName] = _settles_asked_for()
	for path: String in KIDS + TWINS:
		var asked: Array[StringName] = _moves_asked_for()
		if path in TWINS:
			asked.append_array(settles)
		var kid: CharacterParts = load(path) as CharacterParts
		for move: StringName in asked:
			var made: bool = CharacterModel.LIMP_NAMES.has(String(move)) \
					or CharacterModel.LYING_NAMES.has(String(move))
			assert_bool(kid.whole_clips.has(move) or made) \
					.override_failure_message("%s has no %s" % [path, move]).is_true()
		# Each clip it plays in the packs' stretches is one it has.
		for move: String in kid.whole_from_packs:
			assert_bool(kid.whole_clips.has(StringName(move))) \
					.override_failure_message("%s: %s" % [path, move]).is_true()


func test_where_the_art_is_there_each_clip_is_in_its_file() -> void:
	for path: String in KIDS:
		var kid: CharacterParts = load(path) as CharacterParts
		if not kid.is_whole():
			continue
		var sources: Dictionary[String, Node] = {}
		for move: StringName in kid.whole_clips:
			var file: String = kid.whole_clips[move]
			if not sources.has(file):
				sources[file] = (load(file) as PackedScene).instantiate()
			var wanted: String = kid.whole_clip_names[move] \
					if kid.whole_clip_names.has(move) else ""
			assert_object(CharacterModel.whole_clip(sources[file], move, wanted)) \
					.override_failure_message("%s: no %s in %s" % [path, move, file]).is_not_null()
		for source: Node in sources.values():
			source.free()


func test_where_the_art_is_there_the_rig_has_the_bones_asked_for() -> void:
	for path: String in KIDS:
		var kid: CharacterParts = load(path) as CharacterParts
		if not kid.is_whole():
			continue
		var model: Node = (load(kid.whole) as PackedScene).instantiate()
		var skeletons: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
		assert_array(skeletons).override_failure_message(path).is_not_empty()
		var skeleton: Skeleton3D = skeletons[0] as Skeleton3D
		# Retargeted on import to Godot's humanoid names (#278).
		for bone: String in CharacterModel.PROFILE_BONES.values():
			assert_int(skeleton.find_bone(bone)) \
					.override_failure_message("%s has no %s" % [path, bone]).is_greater_equal(0)
		assert_int(skeleton.find_bone("Head")).is_greater_equal(0)
		model.free()


func test_each_kids_everyday_outfit_is_a_whole_model_and_the_sea_coat_is_layers() -> void:
	for path: String in KIDS:
		var kid: CharacterParts = load(path) as CharacterParts
		var kind: String = "kid_boy" if path.contains("boy") else "kid_girl"
		assert_str(kid.whole_outfit.model).override_failure_message(path) \
				.is_equal("res://assets/third_party/meshy/%s_everyday/rig/rigged_character_fingers.glb" % kind)
		# Layers stay as the fallback when its art isn't there.
		assert_str(kid.whole_outfit.top).is_not_empty()
		assert_str(kid.outfit_named(&"sea").model).is_empty()
		assert_bool(kid.outfit_named(&"sea").pieces().is_empty()).is_false()


func test_where_the_art_is_there_a_kids_everyday_model_has_the_same_bones_as_its_body() -> void:
	for path: String in KIDS:
		var kid: CharacterParts = load(path) as CharacterParts
		if not kid.whole_outfit.is_model():
			continue
		var body: Node = (load(kid.whole) as PackedScene).instantiate()
		var worn: Node = (load(kid.whole_outfit.model) as PackedScene).instantiate()
		var body_skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
		var worn_skeleton: Skeleton3D = worn.find_children("*", "Skeleton3D", true, false)[0]
		assert_int(worn_skeleton.get_bone_count()).override_failure_message(path) \
				.is_equal(body_skeleton.get_bone_count())
		for bone: String in CharacterModel.PROFILE_BONES.values():
			assert_int(worn_skeleton.find_bone(bone)).override_failure_message(path).is_greater_equal(0)
		body.free()
		worn.free()


# Every move the player's character is asked to play: its own defaults,
# each knife cut and dodge (and their recoveries), and those asked for by
# name elsewhere.
func _moves_asked_for() -> Array[StringName]:
	var model: CharacterModel = CharacterModel.new()
	var asked: Array[StringName] = [model.idle_animation, model.walk_animation,
			model.run_animation, model.strike_animation, model.parry_animation,
			model.charge_animation, model.hold_up_animation, model.chop_animation]
	model.free()
	for file: String in MOVE_FILES:
		var move: Resource = load(file)
		var cut: KnifeCut = move as KnifeCut
		var dodge: DodgeMove = move as DodgeMove
		if cut != null:
			asked.append(cut.animation)
		elif dodge != null:
			asked.append(dodge.animation)
	for move: String in NAMED_MOVES:
		asked.append(StringName(move))
	return asked


# How each cut comes back to rest, where it has a clip for it.
func _settles_asked_for() -> Array[StringName]:
	var asked: Array[StringName] = []
	for file: String in MOVE_FILES:
		var cut: KnifeCut = load(file) as KnifeCut
		if cut != null and not cut.recovery_animation.is_empty():
			asked.append(cut.recovery_animation)
	return asked
