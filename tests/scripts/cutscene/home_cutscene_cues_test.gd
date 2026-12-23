extends GameTestSuite
## Tests that the home island can direct a cutscene (#328): its Story has the
## cue handlers a .dlg needs. Read from the scene's text, so no scene loads.

const SCENE_FILE: String = "res://scenes/prototype/intro/home_waters.tscn"
## Each handler node under Story, and the script that makes it one.
const HANDLERS: Dictionary[String, String] = {
	"ShotCues": "res://scripts/camera/shot_cues.gd",
	"ActorCues": "res://scripts/cutscene/actor_cues.gd",
	"SpeechCues": "res://scripts/cutscene/speech_cues.gd",
	"WaitCues": "res://scripts/cutscene/wait_cues.gd",
	"FadeCues": "res://scripts/cutscene/fade_cues.gd",
	"CutsceneKeys": "res://scripts/debug/cutscene_keys.gd",
}


func test_the_home_islands_story_has_the_cutscene_handlers() -> void:
	var text: String = FileAccess.get_file_as_string(SCENE_FILE)
	for handler: String in HANDLERS:
		assert_str(text).override_failure_message("Story/%s" % handler) \
				.contains('[node name="%s" type="Node" parent="Story"' % handler)
		assert_str(text).override_failure_message(HANDLERS[handler]) \
				.contains('path="%s"' % HANDLERS[handler])


func test_the_shot_and_actor_cues_are_given_the_player() -> void:
	var text: String = FileAccess.get_file_as_string(SCENE_FILE)
	for handler: String in ["ShotCues", "ActorCues"]:
		var at: int = text.find('[node name="%s" type="Node" parent="Story"' % handler)
		assert_int(at).override_failure_message("Story/%s" % handler).is_not_equal(-1)
		var node: String = text.substr(at, text.find("\n[node", at) - at)
		assert_str(node).override_failure_message(handler) \
				.contains('player = NodePath("../../Player")')
