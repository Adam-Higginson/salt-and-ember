extends GameTestSuite
## Checks project settings that are easy to lose: an editor left open from
## before a change can save its old settings back over project.godot.

const BOOT: String = "res://scenes/boot.tscn"


func test_running_the_project_starts_the_boot_scene() -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene", "")

	# F5 (Run Project) runs this: the bare boot scene, which sends a new game to the opening and a
	# saved voyage to the ship (#232).
	assert_str(main_scene).is_equal(BOOT)
	assert_bool(ResourceLoader.exists(main_scene)).is_true()


func test_the_audio_service_is_an_autoload_and_music_has_its_own_bus() -> void:
	var autoload: String = ProjectSettings.get_setting("autoload/Audio", "")

	assert_str(autoload).is_equal("*res://scripts/audio/audio_service.gd")
	assert_int(AudioServer.get_bus_index(&"Music")).is_greater(0)

