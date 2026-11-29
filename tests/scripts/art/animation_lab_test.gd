extends GameTestSuite
## Tests for the Animation Lab (#286): both kids load, clips switch, the
## scrub sets the time, and the IK toggles. Runs without the art, where the
## kids are the greybox and have no animations of their own, so a stand-in
## animation player gives the lab two short clips.


func _lab() -> AnimationLab:
	var lab: AnimationLab = auto_free(AnimationLab.new())
	add_child(lab)
	return lab


# A player with a "moves" library of clips a (1 s) and b (2 s).
func _stand_in() -> AnimationPlayer:
	var library: AnimationLibrary = AnimationLibrary.new()
	var lengths: Dictionary[StringName, float] = {&"a": 1.0, &"b": 2.0}
	for clip_name: StringName in lengths:
		var clip: Animation = Animation.new()
		clip.length = lengths[clip_name]
		library.add_animation(clip_name, clip)
	var player: AnimationPlayer = auto_free(AnimationPlayer.new())
	player.add_animation_library(&"moves", library)
	return player


func test_the_lab_loads_with_either_kid() -> void:
	var lab: AnimationLab = _lab()
	assert_int(lab.kids().size()).is_equal(1)
	assert_str(lab.kids()[0].parts_override.whole).is_equal(AnimationLab.BOY.whole)

	lab.select_kid(1)
	assert_int(lab.kids().size()).is_equal(1)
	assert_str(lab.kids()[0].parts_override.whole).is_equal(AnimationLab.GIRL.whole)

	lab.select_kid(0)
	assert_str(lab.kids()[0].parts_override.whole).is_equal(AnimationLab.BOY.whole)


func test_the_boat_and_the_comparison_add_a_second_kid() -> void:
	var lab: AnimationLab = _lab()
	lab.select_prop(AnimationLab.Prop.ROWBOAT)
	assert_int(lab.kids().size()).is_equal(1)
	assert_bool(lab.clip_names().has(AnimationLab.CODE_ROWING)).is_true()

	lab.set_compare(true)
	assert_int(lab.kids().size()).is_equal(2)
	# The old code rowing on the left, at its old pace; the game's on the right.
	assert_bool(lab._subjects[0].rower.code_rowing).is_true()
	assert_object(lab._subjects[0].boat.stroke).is_same(AnimationLab.OLD_STROKE)
	assert_bool(lab._subjects[1].rower.code_rowing).is_false()
	assert_bool(lab._subjects[1].driven).is_true()

	lab.select_prop(AnimationLab.Prop.NONE)
	assert_int(lab.kids().size()).is_equal(1)
	assert_bool(lab.compare).is_false()


func test_switching_clips_loads_the_new_clip_s_length() -> void:
	var lab: AnimationLab = _lab()
	lab.attach_animator(_stand_in())
	assert_int(lab.clip_names().size()).is_equal(2)

	assert_bool(lab.select_clip(&"b")).is_true()
	assert_float(lab.playback.length).is_equal(2.0)
	assert_bool(lab.select_clip(&"a")).is_true()
	assert_float(lab.playback.length).is_equal(1.0)
	assert_bool(lab.select_clip(&"nope")).is_false()
	assert_str(String(lab.clip)).is_equal("a")


func test_the_scrub_sets_the_time_and_holds_it() -> void:
	var lab: AnimationLab = _lab()
	var player: AnimationPlayer = _stand_in()
	lab.attach_animator(player)
	lab.select_clip(&"b")

	lab.scrub(1.25)
	assert_float(lab.playback.time).is_equal(1.25)
	assert_float(player.current_animation_position).is_equal_approx(1.25, 0.001)
	assert_bool(lab.playback.playing).is_false()
	# Beyond the clip is kept inside it.
	lab.scrub(9.0)
	assert_float(lab.playback.time).is_equal(2.0)


func test_the_ik_toggles_the_hands_on_the_props() -> void:
	var lab: AnimationLab = _lab()
	lab.select_prop(AnimationLab.Prop.BOARD)
	var kid: CharacterModel = lab.kids()[0]
	assert_object(kid.grip_right).is_not_null()
	assert_float(kid.grip).is_equal(1.0)

	lab.set_ik(false)
	assert_float(kid.grip).is_equal(0.0)
	lab.set_ik(true)
	assert_float(kid.grip).is_equal(1.0)
	# A rebuild keeps the choice.
	lab.set_ik(false)
	lab.select_kid(1)
	assert_float(lab.kids()[0].grip).is_equal(0.0)


func test_in_the_boat_the_ik_toggles_the_rowing_rig() -> void:
	var lab: AnimationLab = _lab()
	lab.select_prop(AnimationLab.Prop.ROWBOAT)
	var rig: RowingRig = lab._subjects[0].rower.rig()
	assert_bool(rig.active).is_true()

	lab.set_ik(false)
	assert_bool(rig.active).is_false()
	lab.set_ik(true)
	assert_bool(rig.active).is_true()


func test_the_speed_stays_between_a_tenth_and_double() -> void:
	var playback: LabPlayback = LabPlayback.new()
	playback.speed = 0.01
	assert_float(playback.speed).is_equal(0.1)
	playback.speed = 5.0
	assert_float(playback.speed).is_equal(2.0)


func test_playback_runs_at_its_speed_loops_and_pauses() -> void:
	var playback: LabPlayback = LabPlayback.new()
	playback.load_clip(2.0)
	playback.speed = 0.5
	playback.advance(1.0)
	assert_float(playback.time).is_equal_approx(0.5, 0.0001)

	# Four more seconds at half speed is a whole loop.
	playback.advance(4.0)
	assert_float(playback.time).is_equal_approx(0.5, 0.0001)
	playback.playing = false
	playback.advance(1.0)
	assert_float(playback.time).is_equal_approx(0.5, 0.0001)
	playback.looping = false
	playback.playing = true
	playback.advance(10.0)
	assert_float(playback.time).is_equal(2.0)


func test_imported_clips_are_found_by_file_name() -> void:
	var folder: String = "res://tests/fixtures/lab_clips/"
	var found: Dictionary[StringName, String] = LabClips.imported(folder, ".txt")
	assert_int(found.size()).is_equal(2)
	assert_str(found[&"one"]).is_equal(folder + "one.txt")
	assert_str(LabClips.label(&"one", true)).is_equal("+ one")
	assert_str(LabClips.label(&"one", false)).is_equal("one")


func test_a_contact_sheet_lays_its_frames_out_in_a_grid() -> void:
	var pictures: Array[Image] = []
	for index: int in 5:
		pictures.append(Image.create(160, 90, false, Image.FORMAT_RGBA8))
	var times: PackedFloat32Array = [0.0, 1.0, 2.0, 3.0, 4.0]
	var sheet: Image = AnimationLab.build_sheet(pictures, times, 3, "x")
	# Three columns, two rows of 480 x 270 cells.
	assert_int(sheet.get_width()).is_equal(8 + 3 * (480 + 8))
	assert_int(sheet.get_height()).is_equal(36 + 2 * (270 + 8))


func test_the_boat_with_no_clip_chosen_is_driven_by_the_code_rowing() -> void:
	var lab: AnimationLab = auto_free(AnimationLab.new())
	lab.prop = AnimationLab.Prop.ROWBOAT
	add_child(lab)
	lab._rebuild()
	assert_str(String(lab.clip)).is_equal(String(AnimationLab.CODE_ROWING))
	assert_bool(lab._subjects[0].driven).is_true()
	assert_bool(lab._subjects[0].boat.controls_enabled).is_true()


func test_waking_the_boats_for_sampling_undoes_a_pause_and_restores_it() -> void:
	var lab: AnimationLab = _lab()
	lab.select_prop(AnimationLab.Prop.ROWBOAT)
	lab.select_clip(AnimationLab.CODE_ROWING)
	lab.set_playing(false)
	var boat: Rowboat = lab._subjects[0].boat
	assert_int(boat.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)

	# What save_sheet does around its sampling loop (a headless run can't draw).
	var modes: Dictionary[Rowboat, Node.ProcessMode] = lab._wake_driven_boats()
	assert_int(boat.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	lab.scrub(0.5)
	assert_int(boat.process_mode).is_equal(Node.PROCESS_MODE_INHERIT)
	lab._restore_boats(modes)
	assert_int(boat.process_mode).is_equal(Node.PROCESS_MODE_DISABLED)
	assert_bool(lab.playback.playing).is_false()
