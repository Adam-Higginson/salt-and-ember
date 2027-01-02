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


func test_shadows_are_soft_low_on_a_4096_atlas_and_the_picture_is_supersampled() -> void:
	# Medium on 8192 was a little smoother (#449). Chosen from pictures of both: this is 2.4 to 3.6 ms a
	# frame quicker on an RTX 4090 at 4K (#1215). 1.5x supersampling feeds the painted filter
	# more pixels.
	assert_int(ProjectSettings.get_setting(
			"rendering/lights_and_shadows/directional_shadow/size")).is_equal(4096)
	assert_int(ProjectSettings.get_setting(
			"rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality")).is_equal(
			RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	assert_float(ProjectSettings.get_setting("rendering/scaling_3d/scale")).is_equal_approx(
			1.5, 0.0001)
	assert_int(ProjectSettings.get_setting("rendering/scaling_3d/mode", 0)).is_equal(
			Viewport.SCALING_3D_MODE_BILINEAR)
	# Measured no visible difference, so the positional atlas stays at its default.
	assert_int(ProjectSettings.get_setting(
			"rendering/lights_and_shadows/positional_shadow/atlas_size", 4096)).is_equal(4096)


func test_msaa_is_off_because_supersampling_replaces_it() -> void:
	assert_int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0)).is_equal(
			Viewport.MSAA_DISABLED)
