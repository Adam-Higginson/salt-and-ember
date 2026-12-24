extends GameTestSuite
## The story's "Check For Problems" (#324). The first test runs it on the real
## game, so a misspelt flag, mark, shot, clip or animation track fails here (and
## in CI). The rest feed it deliberately broken names, one for each kind of
## mistake, to prove it notices.

const REGISTRY_TEXT: String = """
prefix home Home island.
prefix ship The ship.
flag home_fish The fish is caught.
flag ship_met Met someone.
flag talked.* Talked to someone.
fact night It is night.
fact *_at_post Someone is at their post.
entry look.shell A section code starts.
"""

const SCENE_TEXT: String = """
[gd_scene format=3]

[sub_resource type="Animation" id="Animation_a"]
tracks/0/type = "value"
tracks/0/path = NodePath("Marks/Doorway:position")
tracks/1/type = "value"
tracks/1/path = NodePath("Marks/Doorwya:position")

[sub_resource type="AnimationLibrary" id="AnimationLibrary_a"]
_data = {
&"wakes": SubResource("Animation_a")
}

[node name="Root" type="Node3D"]

[node name="Marks" type="Node3D" parent="."]

[node name="Doorway" type="Marker3D" parent="Marks" groups=["marks"]]

[node name="StoveNook" type="Marker3D" parent="." groups=["shots"]]

[node name="Clips" type="AnimationPlayer" parent="." groups=["clips"]]
libraries/ = SubResource("AnimationLibrary_a")
"""

## A Timeline whose call keys go to a TimelineAudio: one right, three wrong.
const CALLS_SCENE: String = """
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/audio/timeline_audio.gd" id="1_audio"]

[sub_resource type="Animation" id="Animation_a"]
tracks/0/type = "method"
tracks/0/path = NodePath("TimelineAudio")
tracks/0/keys = {
"times": PackedFloat32Array(0, 0.5, 0.8, 1),
"transitions": PackedFloat32Array(1, 1, 1, 1),
"values": [{
"args": [&"sunset_sit", 2.0],
"method": &"play_music"
}, {
"args": [&"sunset_sot"],
"method": &"crossfade_music"
}, {
"args": [&"belle"],
"method": &"play_sound"
}, {
"args": [2.0],
"method": &"stop_music"
}]
}

[sub_resource type="AnimationLibrary" id="AnimationLibrary_a"]
_data = {
&"wakes": SubResource("Animation_a")
}

[node name="Root" type="Node3D"]

[node name="TimelineAudio" type="Node" parent="."]
script = ExtResource("1_audio")

[node name="Clips" type="AnimationPlayer" parent="." groups=["clips"]]
libraries/ = SubResource("AnimationLibrary_a")
"""


func test_the_game_as_it_is_has_no_problems() -> void:
	var check: StoryCheck = StoryCheck.new()
	check.check_everything()

	# Not an empty check: it found real things to match names against.
	assert_int(check.scenes_read).is_greater(100)
	assert_int(check.scripts_read).is_greater(200)
	assert_int(check.dialogues_read).is_greater_equal(20)
	assert_bool(check.has_clip("wakes")).is_true()
	assert_bool(check.has_shot("in_your_bunk")).is_true()
	assert_bool(check.has_mark("wheel")).is_true()
	assert_array(Array(check.lines(StoryCheck.Severity.ERROR))) \
			.override_failure_message(check.report()).is_empty()
	for warning: String in check.lines(StoryCheck.Severity.WARNING):
		print(warning)


func test_the_names_a_script_uses_match_the_cue_handlers() -> void:
	assert_str(StoryCheck.PLAYER).is_equal(ActorCues.PLAYER)
	assert_str(StoryCheck.LANTERN).is_equal(ActorCues.LANTERN)
	assert_array(Array(StoryCheck.FREE_SHOTS)).is_equal([ShotCues.FREE, ShotCues.BEHIND])


func test_the_registry_reads_each_kind_of_line() -> void:
	var registry: StoryRegistry = StoryRegistry.parse(REGISTRY_TEXT)

	assert_array(registry.errors).is_empty()
	assert_bool(registry.knows_flag(&"home_fish")).is_true()
	assert_bool(registry.knows_flag(&"talked.heron")).is_true()
	assert_bool(registry.knows_flag(&"home_fsh")).is_false()
	assert_bool(registry.is_fact(&"night")).is_true()
	assert_bool(registry.is_fact(&"heron_at_post")).is_true()
	assert_bool(registry.knows_flag(&"night")).is_false()
	assert_bool(registry.has_entry(&"look", &"shell")).is_true()
	assert_bool(registry.has_prefix(&"ship_anything")).is_true()
	assert_bool(registry.has_prefix(&"met")).is_false()


func test_a_badly_written_registry_is_reported_with_its_line() -> void:
	var registry: StoryRegistry = StoryRegistry.parse(
			"flag\nflag home_fish\nflag a note\nflag a again\nbanana x y\n")

	assert_int(registry.errors.size()).is_equal(4)
	assert_str(registry.errors[0]).starts_with("line 1:")


func test_the_registry_asks_for_a_prefix_on_every_flag() -> void:
	var check: StoryCheck = _check("prefix home Home.\nflag tide The tide is in.\n")
	check.check_registry()

	_assert_one_error(check, &"registry", "'tide' doesn't start with a prefix")


# ---- flags -----------------------------------------------------------------

func test_a_misspelt_flag_in_a_dialogue_condition_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start\n? home_fsh\nheron: Hm.\n")

	_assert_one_error(check, &"flag", "'home_fsh' isn't in the registry")
	# ...and it says which one was meant.
	assert_str(check.report()).contains("Did you mean 'home_fish'?")


func test_a_misspelt_name_token_is_an_error_and_the_right_one_is_fine() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start\nheron: Well, {name}?\n- {nmae}. -> END\n")

	_assert_one_error(check, &"syntax", "{nmae}")


func test_the_name_is_checked_in_what_a_cue_says_too() -> void:
	var fine: StoryCheck = _check()
	fine.check_dialogue_text(&"talk", "~ start\n@say heron 2.0 Hello, {name}!\n")
	assert_bool(fine.has_errors()).is_false()

	var misspelt: StoryCheck = _check()
	misspelt.check_dialogue_text(&"talk", "~ start\n@say heron 2.0 Hello, {nmae}!\n")
	_assert_one_error(misspelt, &"syntax", "{nmae}")

	var title: StoryCheck = _check()
	title.check_dialogue_text(&"talk", "~ start\n@title The voyage of {name}\n")
	_assert_one_error(title, &"syntax", "@title doesn't fill in {name}")


func test_a_misspelt_flag_in_a_set_or_clear_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start\nset ship_mett\nclear home_fsh\nheron: Hm.\n")

	assert_int(check.lines(StoryCheck.Severity.ERROR).size()).is_equal(2)


func test_a_registered_flag_and_a_family_and_a_fact_are_fine() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk",
			"~ start\n? night and talked.heron >= 2 and not home_fish\nset ship_met\nheron: Hm.\n")

	assert_array(Array(check.lines(StoryCheck.Severity.ERROR))).is_empty()


func test_setting_a_fact_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start\nset night\nheron: Hm.\n")

	_assert_one_error(check, &"flag", "is a fact")


func test_a_misspelt_flag_in_a_script_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_script_text("res://scripts/x.gd", """
	Game.dialogue.set_flag(&"home_fsh")
	if state.is_set(&"ship_mett"):
		pass
	const BELLS_FLAG: StringName = &"home_bels"
	# Game.dialogue.set_flag(&"only_in_a_comment")
	""")

	assert_int(check.lines(StoryCheck.Severity.ERROR).size()).is_equal(3)


func test_a_flag_set_but_never_read_is_only_a_warning() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start\nset home_fish\nheron: Hm.\n")
	check.check_usage()

	assert_array(Array(check.lines(StoryCheck.Severity.ERROR))).is_empty()
	assert_str(check.lines(StoryCheck.Severity.WARNING)[0]).contains("set but nothing reads it")


# ---- cues ------------------------------------------------------------------

func test_a_clip_no_scene_has_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", _good_scene())
	check.check_dialogue_text(&"talk", "~ start\n@play wakes\n@play wakez\nheron: Hm.\n")

	_assert_one_error(check, &"clip", "no AnimationPlayer in the group 'clips' has a clip "
			+ "called 'wakez'. Did you mean 'wakes'?")


func test_a_shot_no_scene_has_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", _good_scene())
	check.check_dialogue_text(&"talk",
			"~ start\n@shot stove_nook\n@shot free\n@shot stove_nok cut\nheron: Hm.\n")

	_assert_one_error(check, &"shot", "stove_nok")


func test_a_camera_in_the_group_shots_is_a_shot() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", """
[gd_scene format=3]

[node name="Root" type="Node3D"]

[node name="Reverse" type="Camera3D" parent="." groups=["shots"]]

[node name="Spare" type="Camera3D" parent="."]
""")
	check.check_dialogue_text(&"talk", "~ start\n@shot reverse\n@shot spare\nheron: Hm.\n")

	_assert_one_error(check, &"shot",
			"@shot spare: no Marker3D or Camera3D in the group 'shots' is called that")


func test_a_mark_no_scene_has_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", _good_scene())
	check.check_dialogue_text(&"talk", "~ start\n@place heron doorway\n@place heron dorway\n"
			+ "@walk heron home\n@send heron doorway\n@go lantern doorwy\n@face heron player\n"
			+ "@face heron doorwya\nheron: Hm.\n")

	assert_int(check.lines(StoryCheck.Severity.ERROR).size()).is_equal(3)
	assert_str(check.report()).contains("@place heron dorway")
	assert_str(check.report()).contains("@go lantern doorwy")
	assert_str(check.report()).contains("@face heron doorwya")


func test_a_route_no_scene_has_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", _good_scene()
			+ "\n[node name=\"TheWay\" type=\"Path3D\" parent=\".\" groups=[\"routes\"]]\n")
	check.check_dialogue_text(&"talk", "~ start\n@lead heron the_way\n@lead heron the_wya\n"
			+ "heron: Hm.\n")

	_assert_one_error(check, &"route",
			"@lead heron the_wya: no Path3D in the group 'routes' is called 'the_wya'")


func test_a_music_track_there_isnt_one_of_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start
@music sunset_sit 2
@music stop 1
"
			+ "@music crossfade sunset_sit
@music sunset_sot
heron: Hm.
")

	_assert_one_error(check, &"music", "there's no track res://data/audio/music/sunset_sot.tres. "
			+ "Did you mean 'sunset_sit'?")


func test_a_track_there_isnt_is_caught_in_a_crossfade_too() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start
@music crossfade storm 3
heron: Hm.
")

	_assert_one_error(check, &"music", "storm")


func test_a_sound_neither_a_scene_nor_the_library_has_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", "
".join([
		"[gd_scene format=3]",
		"[ext_resource type=\"Script\" path=\"res://scripts/cutscene/sound_cues.gd\" id=\"1\"]",
		"[node name=\"Root\" type=\"Node3D\"]",
		"[node name=\"SoundCues\" type=\"Node\" parent=\".\"]",
		"script = ExtResource(\"1\")",
		"[node name=\"DoorSlam\" type=\"AudioStreamPlayer\" parent=\"SoundCues\"]",
		"[node name=\"Elsewhere\" type=\"AudioStreamPlayer\" parent=\".\"]",
		"",
	]))

	check.check_dialogue_text(&"talk",
			"~ start
@sound door_slam
@sound confirm
@sound elsewhere
heron: Hm.
")

	assert_bool(check.has_scene_sound("door_slam")).is_true()
	_assert_one_error(check, &"sound", "@sound elsewhere")


func test_a_recording_must_be_there_and_written_as_a_path() -> void:
	var check: StoryCheck = _check()
	check.check_recording(&"music", "a.tres", "res://assets/third_party/audio/not_here.ogg")
	check.check_recording(&"music", "b.tres", "res://assets/audio/ui/confirmation_001.wav")
	assert_array(Array(check.lines(StoryCheck.Severity.ERROR))).is_empty()

	check.check_recording(&"music", "c.tres", "")
	check.check_recording(&"music", "d.tres", "uid://abc123")
	check.check_recording(&"music", "e.tres", "res://assets/audio/nothing.ogg")

	assert_int(check.lines(StoryCheck.Severity.ERROR).size()).is_equal(3)
	assert_str(check.report()).contains("c.tres: has no recording")
	assert_str(check.report()).contains("d.tres: its recording must be a res:// path")
	assert_str(check.report()).contains("e.tres: there's no file res://assets/audio/nothing.ogg")


func test_an_anim_clip_the_kids_havent_got_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start
@anim player Sitting_Idle loop
"
			+ "@anim twin Sitting_Enter hold
@anim twin Siting_Idle loop
heron: Hm.
")

	_assert_one_error(check, &"anim", "no clip called 'Siting_Idle'. Did you mean 'Sitting_Idle'?")


func test_face_cues_for_nobody_or_looking_at_nothing_are_errors() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start
@mood twim smile
heron: Hm.
")

	_assert_one_error(check, &"actor", "nobody is called 'twim'. Did you mean 'twin'?")

	var gaze: StoryCheck = _check()
	gaze.check_dialogue_text(&"talk", "~ start
@gaze twin ahead
@gaze twin heron
@gaze twin the_moon
heron: Hm.
")

	_assert_one_error(gaze, &"mark", "no mark or person is called 'the_moon'")


func test_watch_needs_a_performer_and_a_real_head_target() -> void:
	var actor: StoryCheck = _check()
	actor.check_dialogue_text(&"talk", "~ start\n@watch twim player\nheron: Hm.\n")
	_assert_one_error(actor, &"actor", "nobody is called 'twim'")
	var target: StoryCheck = _check()
	target.check_scene_text("res://scenes/room.tscn", _good_scene())
	target.check_dialogue_text(&"talk", "~ start\n@watch twin player 0.8 0.5\n"
			+ "@watch twin doorway\n@watch twin heron\n@watch twin doorwya\nheron: Hm.\n")
	_assert_one_error(target, &"mark", "@watch twin doorwya")
	var ahead: StoryCheck = _check()
	ahead.check_dialogue_text(&"talk", "~ start\n@watch twin ahead\nheron: Hm.\n")
	_assert_one_error(ahead, &"mark", "@watch twin ahead")


func test_a_mood_for_the_lantern_is_a_warning_not_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start
@blink lantern
heron: Hm.
")

	var warnings: int = 0
	for problem: StoryCheck.Problem in check.problems:
		assert_int(problem.severity).is_equal(StoryCheck.Severity.WARNING)
		warnings += 1
	assert_int(warnings).is_equal(1)


func test_an_anim_for_nobody_is_an_error_and_other_islanders_clips_are_not_checked() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start
@anim fisherman Anything_At_All
"
			+ "@anim twim Sitting_Idle
heron: Hm.
")

	_assert_one_error(check, &"actor", "nobody is called 'twim'. Did you mean 'twin'?")


# ---- scenes ----------------------------------------------------------------

func test_an_animation_track_pointing_at_no_node_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", SCENE_TEXT)

	_assert_one_error(check, &"track", "Marks/Doorwya")


func test_a_track_into_another_scene_put_in_here_is_not_checked() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", SCENE_TEXT.replace(
			"Marks/Doorwya", "Kid/Skeleton3D").replace("[node name=\"Marks\"",
			"[node name=\"Kid\" parent=\".\" instance=ExtResource(\"9_kid\")]\n\n"
			+ "[node name=\"Marks\""))

	assert_array(Array(check.lines(StoryCheck.Severity.ERROR))).is_empty()


func test_a_timeline_key_naming_no_track_or_sound_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", CALLS_SCENE)

	assert_int(check.lines(StoryCheck.Severity.ERROR).size()) \
			.override_failure_message(check.report()).is_equal(2)
	assert_str(check.report()).contains("sunset_sot").contains("belle")


func test_a_timeline_calling_what_the_node_has_not_got_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", CALLS_SCENE.replace("sunset_sot", "sunset_sit")
			.replace("belle", "bell").replace("stop_music", "stop_musik"))

	_assert_one_error(check, &"music", "stop_musik")


func test_a_timeline_key_with_its_name_left_empty_says_so() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/x.tscn", CALLS_SCENE.replace("sunset_sot", "")
			.replace("belle", "bell"))

	_assert_one_error(check, &"music", "first Arg")


func test_a_mesh_saved_into_a_scene_is_an_error() -> void:
	var check: StoryCheck = _check()
	var scene: String = "[gd_scene format=3]\n\n[sub_resource type=\"ArrayMesh\" id=\"A_1\"]\n"
	check.check_meshes("res://scenes/x.tscn", scene)
	check.check_meshes("res://scenes/ok.tscn", "[gd_scene format=3]\n[node name=\"R\"]\n")

	_assert_one_error(check, &"mesh", "must never be saved into a scene")


func test_pointing_at_a_model_file_is_not_saving_a_mesh() -> void:
	var check: StoryCheck = _check()
	var points: String = "[ext_resource type=\"ArrayMesh\" path=\"res://a/hood.obj\" id=\"1\"]\n"
	check.check_meshes("res://scenes/ok.tscn", points)
	assert_array(Array(check.lines(StoryCheck.Severity.ERROR))).is_empty()

	check.check_meshes("res://scenes/x.tscn",
			points + "[sub_resource type=\"ArrayMesh\" id=\"A_1\"]\n")
	_assert_one_error(check, &"mesh", "must never be saved into a scene")


func test_pointing_at_a_baked_mesh_is_still_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_meshes("res://scenes/x.tscn",
			"[ext_resource type=\"ArrayMesh\" path=\"res://a/hood.res\" id=\"1\"]\n")
	_assert_one_error(check, &"mesh", "must never be saved into a scene")


func test_a_mesh_we_made_ourselves_can_be_listed_as_such() -> void:
	var check: StoryCheck = _check(REGISTRY_TEXT
			+ "own_mesh res://scenes/x.tscn Made in code.\n")
	check.check_meshes("res://scenes/x.tscn",
			"[sub_resource type=\"ArrayMesh\" id=\"A_1\"]\n")

	assert_array(Array(check.lines(StoryCheck.Severity.ERROR))).is_empty()


func test_a_cutscene_flag_or_section_a_scene_field_names_must_exist() -> void:
	var check: StoryCheck = _check()
	check.check_script_text("res://scripts/trigger.gd", """
	@export_custom(PROPERTY_HINT_NONE, "story:cutscene")
	var cutscene: StringName = &""
	@export_custom(PROPERTY_HINT_NONE, "story:flag")
	var requires: StringName = &""
	@export_custom(PROPERTY_HINT_NONE, "story:section:look")
	var lines: StringName = &""
	""")
	check.check_scene_text("res://scenes/trigger.tscn", """
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/trigger.gd" id="1_t"]

[node name="Good" type="Area3D"]
script = ExtResource("1_t")
cutscene = &"heron"
requires = &"home_fish"

[node name="Bad" type="Area3D" parent="."]
script = ExtResource("1_t")
cutscene = &"no_such_file"
requires = &"home_fsh"
lines = &"no_such_section"
""")

	assert_int(check.lines(StoryCheck.Severity.ERROR).size()).is_equal(3)
	assert_str(check.report()).contains("no_such_file")
	assert_str(check.report()).contains("'home_fsh' isn't in the registry")
	assert_str(check.report()).contains("look.dlg has no section '~ no_such_section'")


func test_a_scene_field_on_a_scene_put_in_another_is_checked_with_its_scripts_tag() -> void:
	var check: StoryCheck = _check()
	check.check_script_text("res://scripts/chest.gd", """
	@export_custom(PROPERTY_HINT_NONE, "story:flag")
	var flag: StringName = &""
	""")
	# The chest scene's root has the script; the room puts it in, with a flag.
	var chest_path: String = "user://story_check_chest_%d.tscn" % OS.get_process_id()
	var file: FileAccess = FileAccess.open(chest_path, FileAccess.WRITE)
	file.store_string("[gd_scene format=3]\n[ext_resource type=\"Script\" "
			+ "path=\"res://scripts/chest.gd\" id=\"1_c\"]\n[node name=\"Chest\" "
			+ "type=\"Node3D\"]\nscript = ExtResource(\"1_c\")\n")
	file.close()
	check.check_scene_text("res://scenes/room.tscn", "[gd_scene format=3]\n"
			+ "[ext_resource type=\"PackedScene\" path=\"%s\" id=\"2_chest\"]\n" % chest_path
			+ "[node name=\"Room\" type=\"Node3D\"]\n"
			+ "[node name=\"Chest\" parent=\".\" instance=ExtResource(\"2_chest\")]\n"
			+ "flag = &\"home_fsh\"\n")
	DirAccess.remove_absolute(chest_path)

	_assert_one_error(check, &"flag", "'home_fsh'")


func test_a_registry_entry_for_a_section_that_is_gone_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"look", "~ start\nlantern: Hm.\n~ shell\nlantern: A shell.\n")
	check.check_entries()
	assert_array(Array(check.lines(StoryCheck.Severity.ERROR))).is_empty()

	var gone: StoryCheck = _check()
	gone.check_dialogue_text(&"look", "~ start\nlantern: Hm.\n")
	gone.check_entries()
	_assert_one_error(gone, &"section", "has no section '~ shell'")


func test_a_mistake_in_a_dialogue_file_is_reported_as_syntax() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk", "~ start\n@banana split\nheron: Hm.\n")

	_assert_one_error(check, &"syntax", "no cue called '@banana'")


# ---- saves and the editor --------------------------------------------------

func test_a_voyage_saved_before_a_rename_keeps_its_flags() -> void:
	var state: DialogueState = DialogueState.new()
	state.restore({"met_heron": 1, "stove_lit": 1, "home_fish": 1, "visits": 3})

	assert_bool(state.is_set(&"ship_met_heron")).is_true()
	assert_bool(state.is_set(&"ship_stove_lit")).is_true()
	assert_bool(state.is_set(&"met_heron")).is_false()
	assert_bool(state.is_set(&"home_fish")).is_true()
	assert_int(state.value(&"visits")).is_equal(3)


func test_every_renamed_flag_goes_to_a_registered_name() -> void:
	var registry: StoryRegistry = StoryRegistry.load_default()
	for old: StringName in DialogueState.RENAMED:
		var renamed: StringName = DialogueState.RENAMED[old]
		assert_bool(registry.knows_flag(renamed)) \
				.override_failure_message("%s was renamed to %s, which isn't registered"
				% [old, renamed]).is_true()
		assert_bool(registry.knows_flag(old)) \
				.override_failure_message("the old name %s is still registered" % old).is_false()


func test_the_story_trigger_warns_in_the_editor_about_names_that_lead_nowhere() -> void:
	var trigger: StoryTrigger = auto_free(StoryTrigger.new())
	assert_array(Array(trigger._get_configuration_warnings())).is_not_empty()

	trigger.cutscene = &"deck_talk"
	trigger.requires = &"ship_warmed_lantern"
	trigger.done = &"ship_deck_talk"
	assert_array(Array(trigger._get_configuration_warnings())).is_empty()

	trigger.cutscene = &"no_such_cutscene"
	trigger.requires = &"warmed_lantren"
	trigger.done = &"night"
	var warnings: PackedStringArray = trigger._get_configuration_warnings()
	assert_int(warnings.size()).is_equal(3)
	assert_str(warnings[0]).contains("no_such_cutscene.dlg")
	assert_str(warnings[1]).contains("'warmed_lantren' isn't in the registry")
	assert_str(warnings[1]).contains("Did you mean 'ship_warmed_lantern'?")
	assert_str(warnings[2]).contains("a fact")


# ---- what an interaction point does (#356) ---------------------------------

func test_what_a_point_does_is_checked_as_a_quests_actions_are() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/room.tscn", _point_scene(
			"flag = &\"home_fsh\"", "SubResource(\"Resource_a\"), null"))

	var errors: Array[String] = []
	errors.assign(check.lines(StoryCheck.Severity.ERROR))
	assert_int(errors.size()).override_failure_message(check.report()).is_equal(2)
	assert_str(check.report()).contains("res://scenes/room.tscn, node Marks/Point (actions)")
	assert_str(check.report()).contains("'home_fsh' isn't in the registry")
	assert_str(check.report()).contains("an action slot is empty")


func test_a_point_that_does_something_there_is_is_fine() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/room.tscn", _point_scene(
			"flag = &\"home_fish\"\nvalue = 1", "SubResource(\"Resource_a\")"))

	assert_array(Array(check.lines(StoryCheck.Severity.ERROR))) \
			.override_failure_message(check.report()).is_empty()


func test_a_flag_only_a_point_sets_counts_as_set() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/room.tscn", _point_scene(
			"flag = &\"home_fish\"", "SubResource(\"Resource_a\")"))
	check.check_usage()

	assert_str(check.report()).contains("'home_fish' is set but nothing reads it")


# A room with a point that does [param slots]: Resource_a sets a flag.
func _point_scene(fields: String, slots: String) -> String:
	return """
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/story/quest/quest_action.gd" id="2_a"]
[ext_resource type="Script" path="res://scripts/story/quest/set_flag_action.gd" id="3_s"]

[sub_resource type="Resource" id="Resource_a"]
script = ExtResource("3_s")
%s
metadata/_custom_type_script = "uid://abc"

[node name="Root" type="Node3D"]

[node name="Marks" type="Node3D" parent="."]

[node name="Point" type="Area3D" parent="Marks"]
actions = Array[ExtResource("2_a")]([%s])
""" % [fields, slots]


# The made-up scene with its track mended.
func _good_scene() -> String:
	return SCENE_TEXT.replace("Marks/Doorwya", "Marks/Doorway")


# A checker with a small registry, for the made-up names above.
func _check(registry_text: String = REGISTRY_TEXT) -> StoryCheck:
	return StoryCheck.new(StoryRegistry.parse(registry_text))


# ---- quests (#327) -----------------------------------------------------------

func test_a_quest_with_a_misspelt_flag_is_an_error() -> void:
	var check: StoryCheck = _check()
	var stage: QuestStage = QuestStage.new()
	stage.id = &"fish"
	stage.done_when = "home_fsh"
	var quest: Quest = Quest.new()
	quest.id = &"errand"
	quest.stages = [stage]
	check.check_quest(quest, "res://data/quests/errand.tres")

	_assert_one_error(check, &"quest", "'home_fsh' isn't in the registry")


func test_an_unknown_hint_target_is_an_error_from_the_scenes_marks() -> void:
	var check: StoryCheck = _check()
	check.check_scene_text("res://scenes/a.tscn", """
[gd_scene format=3]

[node name="Root" type="Node3D"]

[node name="Doorway" type="Marker3D" parent="." groups=["marks"]]
""")
	var stage: QuestStage = QuestStage.new()
	stage.id = &"fish"
	stage.done_when = "home_fish"
	stage.hint_target = &"doorway"
	var quest: Quest = Quest.new()
	quest.id = &"errand"
	quest.stages = [stage]
	check.check_quest(quest, "res://data/quests/errand.tres")
	assert_bool(check.has_errors()).is_false()
	stage.hint_target = &"doorwya"
	check.check_quest(quest, "res://data/quests/errand.tres")
	_assert_one_error(check, &"quest", "hint_target 'doorwya'")


func test_a_misspelt_quest_flag_inside_a_quest_is_an_error() -> void:
	var check: StoryCheck = _check(REGISTRY_TEXT + "
flag quest.* A quest's progress.
")
	var set_it: SetFlagAction = SetFlagAction.new()
	set_it.flag = &"quest.home_errand.fsh"
	var stage: QuestStage = QuestStage.new()
	stage.id = &"fish"
	stage.done_when = "quest.home_errand.herbz"
	stage.on_done = [set_it]
	var quest: Quest = Quest.new()
	quest.id = &"errand"
	quest.stages = [stage]
	check.check_quest(quest, "res://data/quests/errand.tres")

	var text: String = check.report()
	assert_str(text).contains("quest home_errand has no stage 'fsh'")
	assert_str(text).contains("quest home_errand has no stage 'herbz'")


func test_a_quest_cue_for_a_quest_with_no_file_is_an_error() -> void:
	var check: StoryCheck = _check()
	check.check_dialogue_text(&"talk",
			"~ start
@quest start home_errand
@quest start home_eranda
heron: Hm.
")

	_assert_one_error(check, &"quest", "@quest start home_eranda")
	assert_str(check.report()).contains("Did you mean 'home_errand'?")


func test_a_flag_naming_a_stage_the_quest_does_not_have_is_an_error() -> void:
	var check: StoryCheck = _check(REGISTRY_TEXT + "
flag quest.* A quest's progress.
")
	check.check_dialogue_text(&"talk",
			"~ start
? quest.home_errand.fish
heron: Hm.
"
			+ "? quest.home_errand.started
heron: Hm.
"
			+ "? quest.home_errand.fsh
heron: Hm.
")

	_assert_one_error(check, &"quest", "quest home_errand has no stage 'fsh'")


func test_a_tagged_quest_field_must_be_a_quest_file() -> void:
	var check: StoryCheck = _check()
	check.check_script_text("res://scripts/light.gd", """
	@export_custom(PROPERTY_HINT_NONE, "story:quest")
	var quest: StringName = &"home_errand"
	""")
	check.check_scene_text("res://scenes/light.tscn", """
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/light.gd" id="1_l"]

[node name="Light" type="Node"]
script = ExtResource("1_l")
quest = &"home_eranda"
""")

	_assert_one_error(check, &"quest", "there's no quest data/quests/home_eranda.tres")


# Asserts [param check] found exactly one error, of this kind, saying this.
func _assert_one_error(check: StoryCheck, category: StringName, says: String) -> void:
	var errors: Array[StoryCheck.Problem] = []
	for problem: StoryCheck.Problem in check.problems:
		if problem.severity == StoryCheck.Severity.ERROR:
			errors.append(problem)
	assert_int(errors.size()).override_failure_message(check.report()).is_equal(1)
	if errors.size() == 1:
		assert_str(String(errors[0].category)).is_equal(String(category))
		assert_str(errors[0].text()).contains(says)


func test_a_section_is_checked_against_the_cutscene_its_script_defaults_to() -> void:
	var check: StoryCheck = _check()
	check.check_script_text("res://scripts/opening.gd", """
	@export_custom(PROPERTY_HINT_NONE, "story:cutscene")
	var cutscene: StringName = &"look"
	@export_custom(PROPERTY_HINT_NONE, "story:section@cutscene")
	var start_section: StringName = &""
	""")
	# The scene changes only the section, so the cutscene is the script's: look.
	check.check_scene_text("res://scenes/opening.tscn", """
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/opening.gd" id="1_o"]

[node name="Opening" type="Node"]
script = ExtResource("1_o")
start_section = &"no_such_section"
""")

	_assert_one_error(check, &"section", "look.dlg has no section '~ no_such_section'")


func test_changing_only_the_cutscene_rechecks_the_sections_start() -> void:
	var check: StoryCheck = _check()
	check.check_script_text("res://scripts/opening.gd", """
	@export_custom(PROPERTY_HINT_NONE, "story:cutscene")
	var cutscene: StringName = &"look"
	@export_custom(PROPERTY_HINT_NONE, "story:section@cutscene")
	var start_section: StringName = &"water_jug"
	""")
	check.check_scene_text("res://scenes/opening.tscn", """
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/opening.gd" id="1_o"]

[node name="Opening" type="Node"]
script = ExtResource("1_o")
cutscene = &"heron"
""")

	_assert_one_error(check, &"section", "heron.dlg has no section '~ water_jug'")


func test_a_fact_is_fine_to_ask_about_but_not_to_set_in_a_scene_field() -> void:
	var check: StoryCheck = _check()
	check.check_script_text("res://scripts/trigger.gd", """
	@export_custom(PROPERTY_HINT_NONE, "story:condition")
	var requires: StringName = &""
	@export_custom(PROPERTY_HINT_NONE, "story:flag")
	var done: StringName = &""
	""")
	check.check_scene_text("res://scenes/trigger.tscn", """
[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/trigger.gd" id="1_t"]

[node name="Trigger" type="Area3D"]
script = ExtResource("1_t")
requires = &"night"
done = &"night"
""")

	_assert_one_error(check, &"flag", "'night' is a fact")
