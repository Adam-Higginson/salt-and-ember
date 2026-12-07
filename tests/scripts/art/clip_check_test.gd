extends GameTestSuite
## Tests for what a body clip does on a skeleton ([ClipCheck], the animation artist, #426) and for
## the clips the Cast inspector offers ([method CastInspector.moves_of]).
##
## The rig is a small made-up one: hips, a head, two feet and two hands; the clips move one bone.


class Rig:
	var skeleton: Skeleton3D
	var player: AnimationPlayer


func test_a_hand_that_moves_is_measured() -> void:
	var rig: Rig = _rig(_clip("LeftHand", Vector3(0.0, 0.0, 0.0), Vector3(0.3, 0.0, 0.0)))

	var found: Dictionary = ClipCheck.measure(rig.skeleton, rig.player, &"moves/Test", 8)

	assert_bool(found["found"]).is_true()
	assert_float(found["length"]).is_equal_approx(1.0, 0.001)
	assert_int(found["bone_tracks"]).is_equal(1)
	assert_float(found["travel"]).is_equal_approx(0.3, 0.01)
	# The last pose is the clip's end, not the start of its next round.
	assert_float(found["loop_gap"]).is_equal_approx(0.3, 0.01)


func test_a_clip_that_returns_to_its_first_pose_has_no_loop_gap() -> void:
	var clip: Animation = _clip("LeftHand", Vector3.ZERO, Vector3(0.3, 0.0, 0.0))
	clip.track_insert_key(0, 2.0, Vector3.ZERO)
	clip.length = 2.0
	var rig: Rig = _rig(clip)

	var found: Dictionary = ClipCheck.measure(rig.skeleton, rig.player, &"moves/Test", 8)

	assert_float(found["loop_gap"]).is_less(0.01)
	assert_float(found["travel"]).is_equal_approx(0.3, 0.01)


func test_a_planted_foot_that_travels_is_a_slide() -> void:
	var rig: Rig = _rig(_clip("LeftFoot", Vector3.ZERO, Vector3(0.4, 0.0, 0.0)))

	var found: Dictionary = ClipCheck.measure(rig.skeleton, rig.player, &"moves/Test", 8)

	assert_float(found["slide"]).is_equal_approx(0.4, 0.02)


func test_a_foot_that_lifts_is_not_sliding() -> void:
	var rig: Rig = _rig(_clip("LeftFoot", Vector3.ZERO, Vector3(0.0, 0.5, 0.0)))

	var found: Dictionary = ClipCheck.measure(rig.skeleton, rig.player, &"moves/Test", 8)

	assert_float(found["slide"]).is_less(0.01)


func test_a_missing_clip_is_not_found() -> void:
	var rig: Rig = _rig(_clip("LeftHand", Vector3.ZERO, Vector3.ONE))

	assert_bool(ClipCheck.measure(rig.skeleton, rig.player, &"moves/Nope")["found"]).is_false()
	assert_bool(ClipCheck.measure(null, null, &"moves/Test")["found"]).is_false()


func test_a_clip_that_is_not_on_the_skeleton_fails() -> void:
	var checks: Array[Dictionary] = ClipCheck.judge({"found": false}, true)

	assert_str(checks[0]["level"]).is_equal("fail")


func test_a_clip_that_moves_nothing_fails() -> void:
	var found: Dictionary = {"found": true, "bone_tracks": 22, "travel": 0.0, "length": 2.0,
			"loop_gap": 0.0, "slide": 0.0}

	assert_array(_levels(ClipCheck.judge(found, true))).contains(["fail"])


func test_a_good_looping_clip_passes_every_check() -> void:
	var found: Dictionary = {"found": true, "bone_tracks": 22, "travel": 0.5, "length": 2.0,
			"loop_gap": 0.01, "slide": 0.01}

	assert_array(_levels(ClipCheck.judge(found, true))).contains_exactly(
			["ok", "ok", "ok", "ok", "ok"])


func test_a_loop_that_jumps_warns_but_a_once_clip_does_not() -> void:
	var found: Dictionary = {"found": true, "bone_tracks": 22, "travel": 0.5, "length": 2.0,
			"loop_gap": 0.4, "slide": 0.0}

	assert_array(_levels(ClipCheck.judge(found, true))).contains(["warn"])
	assert_array(_levels(ClipCheck.judge(found, false))).not_contains(["warn"])


func test_sliding_feet_warn_unless_the_clip_travels() -> void:
	var found: Dictionary = {"found": true, "bone_tracks": 22, "travel": 0.5, "length": 2.0,
			"loop_gap": 0.0, "slide": 0.3}

	assert_array(_levels(ClipCheck.judge(found, true))).contains(["warn"])
	assert_array(_levels(ClipCheck.judge(found, true, true))).not_contains(["warn"])


func test_the_inspector_offers_clips_made_for_a_character() -> void:
	var parts: CharacterParts = CharacterParts.new()
	parts.whole_clips = {
		&"Chop": "res://assets/third_party/meshy/kid_anims/meshy_chop.glb",
		&"Pull_Rope": "res://assets/third_party/characters/x/clips/candidates/001/clip.glb",
		&"Idle": "res://assets/third_party/characters/x/clips/approved/Idle.glb",
	}
	var person: CharacterModel = auto_free(CharacterModel.new())
	person.parts_override = parts

	var moves: PackedStringArray = CastInspector.moves_of([person])

	assert_array(Array(moves)).is_equal(["Idle", "Walk", "Pull_Rope"])


func _levels(checks: Array[Dictionary]) -> Array:
	var levels: Array = []
	for check: Dictionary in checks:
		levels.append(check["level"])
	return levels


# A one second clip: [param bone] goes from [param from] to [param to] (in its own space).
func _clip(bone: String, from: Vector3, to: Vector3) -> Animation:
	var clip: Animation = Animation.new()
	clip.length = 1.0
	var track: int = clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(track, NodePath("Skel:" + bone))
	clip.position_track_insert_key(track, 0.0, from)
	clip.position_track_insert_key(track, 1.0, to)
	return clip


# The skeleton and a player that plays [param clip] as "moves/Test", in the tree.
func _rig(clip: Animation) -> Rig:
	var skeleton: Skeleton3D = Skeleton3D.new()
	skeleton.name = "Skel"
	auto_free(skeleton)
	add_child(skeleton)
	var chain: Dictionary[String, Vector3] = {
		"Hips": Vector3(0, 0.9, 0), "Head": Vector3(0, 0.7, 0),
		"LeftFoot": Vector3(-0.1, -0.9, 0), "RightFoot": Vector3(0.1, -0.9, 0),
		"LeftHand": Vector3(-0.5, 0.3, 0), "RightHand": Vector3(0.5, 0.3, 0),
	}
	for bone_name: String in chain:
		var at: int = skeleton.add_bone(bone_name)
		if bone_name != "Hips":
			skeleton.set_bone_parent(at, skeleton.find_bone("Hips"))
		skeleton.set_bone_rest(at, Transform3D(Basis.IDENTITY, chain[bone_name]))
	skeleton.reset_bone_poses()
	var player: AnimationPlayer = AnimationPlayer.new()
	auto_free(player)
	add_child(player)
	player.root_node = NodePath("..")
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"Test", clip)
	player.add_animation_library(&"moves", library)
	var rig: Rig = Rig.new()
	rig.skeleton = skeleton
	rig.player = player
	return rig
