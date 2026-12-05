extends GameTestSuite
## The audio catalog, and the tracks and sounds the workspace makes.

var _folder: String
var _catalog: SeCatalog
var _audio: SeCatalogAudio


func before_test() -> void:
	_folder = SeAudioTestFiles.fresh()
	_catalog = SeCatalog.new(SeFakeEditor.new())
	_audio = SeCatalogAudio.of(_catalog)
	_audio.music_folder = _folder.path_join("music")
	_audio.sound_folder = _folder.path_join("sounds")
	_audio.dialogue_folder = _folder.path_join("talk")
	_audio.script_folders = PackedStringArray([_folder.path_join("scripts")])
	_audio.mention_folders = PackedStringArray([_folder.path_join("mentions")])
	_audio.scene_folders = PackedStringArray([_folder.path_join("scenes")])


func after_test() -> void:
	SeAudioTestFiles.remove(_folder)


func test_there_is_nothing_where_there_are_no_folders() -> void:
	assert_array(_audio.tracks()).is_empty()
	assert_array(_audio.sounds()).is_empty()


func test_a_track_made_from_a_file_is_listed_with_how_it_plays() -> void:
	var made: SeAudioFiles.Made = SeAudioFiles.make_track(_audio.music_folder, "Low tide",
			SeAudioTestFiles.RECORDING, true, -6.0, true, [])
	_catalog.clear()

	var track: SeCatalogAudio.Entry = _audio.track(&"low_tide")

	assert_str(made.error).is_empty()
	assert_str(String(made.id)).is_equal("low_tide")
	assert_str(track.title).is_equal("Low tide")
	assert_str(track.recording).is_equal(SeAudioTestFiles.RECORDING)
	assert_bool(track.loop).is_true()
	assert_bool(track.duck).is_true()
	assert_float(track.volume_db).is_equal_approx(-6.0, 0.001)
	assert_bool(track.ready).is_true()
	# The game can read what was made.
	assert_object(load(made.path) as MusicTrack).is_not_null()


func test_a_sound_made_from_a_file_is_listed() -> void:
	SeAudioFiles.make_sound(_audio.sound_folder, "Bells", SeAudioTestFiles.RECORDING, 0.0,
			1.0, [])
	_catalog.clear()

	assert_str(_audio.sound(&"bells").title).is_equal("Bells")


func test_nothing_is_made_without_a_name_or_a_recording() -> void:
	var nameless: SeAudioFiles.Made = SeAudioFiles.make_track(_audio.music_folder, "  ",
			SeAudioTestFiles.RECORDING, true, 0.0, false, [])
	var silent: SeAudioFiles.Made = SeAudioFiles.make_track(_audio.music_folder, "Tide", "",
			true, 0.0, false, [])
	var gone: SeAudioFiles.Made = SeAudioFiles.make_sound(_audio.sound_folder, "Tide",
			"res://assets/audio/no_such_file.ogg", 0.0, 1.0, [])

	assert_str(nameless.error).is_equal("Give it a name.")
	assert_str(silent.error).is_equal("Choose a sound file.")
	assert_str(gone.error).is_equal("That sound file isn't here.")
	assert_bool(DirAccess.dir_exists_absolute(_audio.music_folder)).is_false()


func test_where_music_is_used_on_a_saved_scene_s_timeline() -> void:
	var scene: String = _audio.scene_folders[0].path_join("night_dock.tscn")
	SeAudioTestFiles.write(scene, '''[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/audio/timeline_audio.gd" id="1"]

[sub_resource type="Animation" id="a"]
tracks/0/type = "method"
tracks/0/path = NodePath("TimelineAudio")
tracks/0/keys = {
"times": PackedFloat32Array(0, 1),
"transitions": PackedFloat32Array(1, 1),
"values": [{
"args": [&"low_tide", 2.0],
"method": &"play_music"
}, {
"args": [&"low_tide", 1.0],
"method": &"crossfade_music"
}]
}

[sub_resource type="AnimationLibrary" id="b"]
_data = {
&"arrive": SubResource("a")
}

[node name="NightDock" type="Node3D"]

[node name="TimelineAudio" type="Node" parent="."]
script = ExtResource("1")

[node name="Clips" type="AnimationPlayer" parent="."]
libraries/ = SubResource("b")
''')

	var uses: Array[SeCatalogAudio.Use] = _audio.cue_uses(&"music", &"low_tide")

	var said: Array[String] = []
	for use: SeCatalogAudio.Use in uses:
		said.append("%s %s %s" % [use.kind, use.place, use.section])
	assert_array(said).contains_exactly(["timeline Night dock arrive"])
	assert_array(_audio.cue_uses(&"sound", &"low_tide")).is_empty()


func test_a_third_party_recording_is_written_where_the_build_finds_it() -> void:
	# Saved as the workspace saves a track; the file itself need not be here.
	var recording: String = "res://assets/third_party/audio/ship/waves_shore.ogg"
	var track: MusicTrack = MusicTrack.new()
	track.recording = recording
	var path: String = _folder.path_join("waves.tres")
	assert_int(ResourceSaver.save(track, path)).is_equal(OK)

	assert_array(ExportList.named_in(FileAccess.get_file_as_string(path))) \
			.contains([recording])


func test_a_missing_recording_shows_as_not_ready() -> void:
	var clip: SoundClip = SoundClip.new()
	clip.title = "Gone"
	clip.recording = "res://assets/audio/no_such_file.ogg"
	DirAccess.make_dir_recursive_absolute(_audio.sound_folder)
	ResourceSaver.save(clip, _audio.sound_folder.path_join("gone.tres"))

	assert_bool(_audio.sound(&"gone").ready).is_false()


func test_where_a_track_is_used_lines_and_code() -> void:
	SeAudioTestFiles.write(_audio.dialogue_folder.path_join("night_talk.dlg"),
			"~ start\n@music low_tide 2.0\nfisher: Hm.\n@music crossfade sunset_sit\n"
			+ "@music stop\n~ later\n@music crossfade low_tide 4.0\n")
	SeAudioTestFiles.write(_audio.script_folders[0].path_join("night.gd"),
			"func dusk() -> void:\n\tAudio.play_music(&\"low_tide\")\n")

	var uses: Array[SeCatalogAudio.Use] = _audio.cue_uses(&"music", &"low_tide")

	var said: Array[String] = []
	for use: SeCatalogAudio.Use in uses:
		said.append("%s %s %s %d" % [use.kind, use.place, use.section, use.line])
	assert_array(said).contains_exactly([
		"conversation Night talk start 2", "conversation Night talk later 7",
		"script night.gd  2",
	])
	assert_array(_audio.cue_uses(&"music", &"stop")).is_empty()


func test_where_a_file_is_used_tracks_and_scenes() -> void:
	SeAudioFiles.make_track(_audio.music_folder, "Bells", SeAudioTestFiles.RECORDING, true,
			0.0, false, [])
	SeAudioTestFiles.write(_audio.mention_folders[0].path_join("belfry.tscn"),
			"[ext_resource path=\"%s\"]\n" % SeAudioTestFiles.RECORDING)
	_catalog.clear()

	var uses: Array[SeCatalogAudio.Use] = _audio.file_uses(SeAudioTestFiles.RECORDING)

	var places: Array[String] = []
	for use: SeCatalogAudio.Use in uses:
		places.append("%s %s" % [use.kind, use.place])
	assert_array(places).contains_exactly(["music Bells", "file belfry.tscn"])


func test_sound_files_are_found_and_grouped() -> void:
	var names: Dictionary[String, String] = {}
	for each: SeCatalogAudio.SoundFile in _audio.sound_files():
		names[each.path] = each.group

	assert_str(names.get(SeAudioTestFiles.RECORDING, "")).is_equal("Intro")
	assert_str(_audio.group_of("res://assets/third_party/audio/ship/x.ogg")) \
			.is_equal("Third party: ship")


func test_the_game_s_own_tracks_are_read() -> void:
	var real: SeCatalogAudio = SeCatalogAudio.of(SeCatalog.new(SeFakeEditor.new()))

	assert_object(real.track(&"sunset_sit")).is_not_null()
