extends GameTestSuite
## Tests for the new opening's title on home waters (#232): it opens close on
## the swinging lantern, a button shows the boy or girl choice before the
## pull-back, the choice goes into the game, the rowing input waits for the
## pull-back, and the camera ends exactly on the rowing camera.

const SCENE: String = "res://scenes/prototype/intro/home_waters.tscn"

var _runner: GdUnitSceneRunner = null
var _world: HomeWaters = null
var _title: HomeTitle = null


## The pull-back is timed by the game's clock, so it's waited for in ticks: a
## busy machine takes longer over the same ones. Far more than it needs.
const PULL_BACK_TICKS: int = 600


func before_test() -> void:
	var root: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	root.title.enabled = true
	# This suite is the rowing ending; the walk ashore has its own (home_walk_test).
	(root.get_node(^"Walk") as HomeWalk).walk_after_title = false
	root.title.settle_seconds = 0.1
	root.title.pullback_seconds = 0.4
	root.title.lettering_fade = 0.05
	auto_free(root)
	_runner = scene_runner(root)
	_world = root
	_title = root.title


func after_test() -> void:
	Game.set_look(PlayerLook.Body.BOY)
	Game.set_hero_name("")


func test_the_title_holds_the_boat_and_your_sibling() -> void:
	await physics_ticks(_runner, 30)
	assert_int(_title.phase).is_equal(HomeTitle.Phase.HELD)
	assert_bool(_world.boat.controls_enabled).is_false()
	assert_str(_world.sibling.saying).is_equal("")
	assert_array(_world.played).is_empty()
	assert_bool(_title.lettering.visible).is_true()


func test_it_opens_close_on_the_swinging_lantern() -> void:
	var camera: Camera3D = _world.get_viewport().get_camera_3d()
	assert_object(camera).is_not_same(_world.get_node(^"Camera"))
	var lantern: Node3D = _world.get_node(^"Rowboat/BowPole/TitleSwing/Lantern") as Node3D
	assert_float(camera.global_position.distance_to(lantern.global_position)).is_less(2.0)
	assert_bool(_title.is_swinging()).is_true()
	var swing: Node3D = _world.get_node(^"Rowboat/BowPole/TitleSwing") as Node3D
	var view: Transform3D = camera.global_transform
	var before: Basis = swing.basis
	await physics_ticks(_runner, 40)
	assert_bool(swing.basis.is_equal_approx(before)).is_false()
	assert_bool(camera.global_transform.is_equal_approx(view)).is_true()
	assert_float(camera.fov).is_equal_approx(_title.shot_fov, 0.001)


func test_close_shot_stays_fixed_and_normal_waves_return_afterwards() -> void:
	var waves: WaveSettings = load("res://data/sea/dusk_swell.tres") as WaveSettings
	var camera: Camera3D = _title.title_camera()
	var view: Transform3D = camera.global_transform
	assert_object(_world.sea.settings).is_not_same(waves)
	assert_float(_world.sea.settings.layers[0].amplitude).is_less(waves.layers[0].amplitude)
	_title.press()
	await physics_ticks(_runner, 35)
	assert_bool(camera.global_transform.is_equal_approx(view)).is_true()
	_title.choice.choose(PlayerLook.Body.BOY)
	assert_bool(await _pulled_back()).is_true()
	await physics_ticks(_runner, 145)
	assert_object(_world.sea.settings).is_same(waves)


func test_the_name_is_lit_by_the_swing() -> void:
	var seen: Array[float] = []
	for i: int in 12:
		await physics_ticks(_runner, 20)
		seen.append(_title.title_name.modulate.a)
	var brightest: float = seen.max()
	var dimmest: float = seen.min()
	assert_float(brightest).is_greater(dimmest + 0.2)


func test_the_choice_shows_before_the_camera_pulls_back() -> void:
	var camera: Camera3D = _world.get_viewport().get_camera_3d()
	_title.press()
	await physics_ticks(_runner, 10)
	assert_bool(_title.choice.is_open()).is_true()
	assert_int(_title.phase).is_equal(HomeTitle.Phase.CHOOSING)
	var lantern: Node3D = _world.get_node(^"Rowboat/BowPole/TitleSwing/Lantern") as Node3D
	assert_float(camera.global_position.distance_to(lantern.global_position)).is_less(2.0)
	await physics_ticks(_runner, 90)
	assert_bool(_title.is_swinging()).is_false()


func test_the_rowing_input_is_ignored_until_the_pull_back_ends() -> void:
	_title.press()
	_title.choice.choose(PlayerLook.Body.BOY)
	assert_int(_title.phase).is_equal(HomeTitle.Phase.PULLING_BACK)
	assert_bool(_world.boat.controls_enabled).is_false()
	assert_str(_world.sibling.saying).is_equal("")
	assert_bool(await _pulled_back()).is_true()
	assert_bool(_world.boat.controls_enabled).is_true()


func test_any_button_counts_but_not_motion_or_a_held_key() -> void:
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	assert_bool(HomeTitle.is_any_button(key)).is_true()
	key.echo = true
	assert_bool(HomeTitle.is_any_button(key)).is_false()
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.pressed = true
	assert_bool(HomeTitle.is_any_button(pad)).is_true()
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.pressed = true
	assert_bool(HomeTitle.is_any_button(click)).is_true()
	assert_bool(HomeTitle.is_any_button(InputEventMouseMotion.new())).is_false()
	click.pressed = false
	assert_bool(HomeTitle.is_any_button(click)).is_false()


func test_a_key_press_moves_on_to_the_choice() -> void:
	_runner.simulate_key_pressed(KEY_SPACE)
	await physics_ticks(_runner, 3)
	assert_int(_title.phase).is_equal(HomeTitle.Phase.CHOOSING)
	assert_bool(_title.choice.is_open()).is_true()
	# Still held: nobody can row or call yet.
	assert_bool(_world.boat.controls_enabled).is_false()
	assert_str(_world.sibling.saying).is_equal("")


func test_pressing_twice_asks_only_once() -> void:
	assert_bool(_title.press()).is_true()
	assert_bool(_title.press()).is_false()


func test_the_choice_is_saved_in_the_game_and_play_begins() -> void:
	_title.press()
	_title.choice.called = "Ola"
	_title.choice.choose(PlayerLook.Body.GIRL)
	assert_int(Game.look).is_equal(PlayerLook.Body.GIRL)
	assert_str(Game.hero_name).is_equal("Ola")
	assert_int(_title.phase).is_equal(HomeTitle.Phase.PULLING_BACK)
	assert_bool(await _pulled_back()).is_true()
	assert_int(_title.phase).is_equal(HomeTitle.Phase.DONE)
	assert_bool(_world.boat.controls_enabled).is_true()
	assert_str(_world.sibling.saying).is_equal(_world.sibling_line)
	assert_array(_world.played).is_equal([HomeWaters.SIBLING])


func test_the_boy_is_chosen_too() -> void:
	Game.set_look(PlayerLook.Body.GIRL)
	_title.press()
	_title.choice.choose(PlayerLook.Body.BOY)
	assert_int(Game.look).is_equal(PlayerLook.Body.BOY)


func test_the_camera_ends_at_the_rowing_camera() -> void:
	_title.press()
	_title.choice.choose(PlayerLook.Body.BOY)
	assert_bool(await _pulled_back()).is_true()
	await physics_ticks(_runner, 2)
	var rowing: Camera3D = _world.get_node(^"Camera") as Camera3D
	assert_object(_world.get_viewport().get_camera_3d()).is_same(rowing)
	assert_bool(rowing.current).is_true()
	assert_object(_title.get_node_or_null("TitleCamera")).is_null()


func test_without_the_title_home_waters_starts_at_once() -> void:
	var plain: HomeWaters = (load(SCENE) as PackedScene).instantiate() as HomeWaters
	auto_free(plain)
	var runner: GdUnitSceneRunner = scene_runner(plain)
	assert_int(plain.title.phase).is_equal(HomeTitle.Phase.OFF)
	assert_bool(plain.boat.controls_enabled).is_true()
	assert_array(plain.played).is_equal([HomeWaters.SIBLING])
	assert_bool(plain.title.lettering.visible).is_false()
	assert_object(runner.scene().get_viewport().get_camera_3d()) \
			.is_same(plain.get_node(^"Camera"))


func test_the_pull_back_ends_exactly_on_the_rowing_camera() -> void:
	_title.press()
	_title.choice.choose(PlayerLook.Body.GIRL)
	var rowing: Camera3D = _world.get_node(^"Camera") as Camera3D
	# How far the camera on screen is from the rowing camera, a tick at a time.
	var last_gap: float = 99.0
	while _title.phase == HomeTitle.Phase.PULLING_BACK:
		await physics_ticks(_runner, 1)
		var camera: Camera3D = _world.get_viewport().get_camera_3d()
		if _title.phase == HomeTitle.Phase.PULLING_BACK:
			last_gap = camera.global_position.distance_to(rowing.global_position)
	assert_float(last_gap).is_less(0.3)
	assert_bool(rowing.current).is_true()
	var lantern: Node3D = _world.get_node(^"Rowboat/BowPole/Lantern") as Node3D
	assert_object(lantern.get_parent()).is_same(_world.get_node(^"Rowboat/BowPole"))
	assert_object(_world.get_node_or_null(^"Rowboat/BowPole/TitleSwing")).is_null()


func test_the_pull_back_moves_smoothly_and_keeps_clear_of_the_kid() -> void:
	_title.pullback_seconds = 2.0
	_title.press()
	_title.choice.choose(PlayerLook.Body.BOY)
	var rower: Node3D = _world.get_node(^"Rowboat/Rower") as Node3D
	var last: Vector3 = _world.get_viewport().get_camera_3d().global_position
	var biggest_step: float = 0.0
	var closest: float = 99.0
	while _title.phase == HomeTitle.Phase.PULLING_BACK:
		await physics_ticks(_runner, 1)
		var camera: Camera3D = _world.get_viewport().get_camera_3d()
		if _title.phase != HomeTitle.Phase.PULLING_BACK:
			break
		biggest_step = maxf(biggest_step, camera.global_position.distance_to(last))
		closest = minf(closest, camera.global_position.distance_to(rower.global_position))
		last = camera.global_position
	assert_float(biggest_step).is_less(0.5)
	# The rowing camera itself sits about 6 m back; in between it stays clear.
	assert_float(closest).is_greater(1.5)


func test_choosing_mid_fade_still_hides_the_lettering() -> void:
	# The fade outlasts the pull-back, which used to cancel it half done.
	_title.lettering_fade = 0.6
	_title.press()
	_title.choice.choose(PlayerLook.Body.GIRL)
	assert_bool(await _pulled_back()).is_true()
	await physics_ticks(_runner, 40)
	assert_bool(_title.lettering.visible).is_false()


# Waits for the title to hand over, and returns whether it did.
func _pulled_back() -> bool:
	return await signal_within_ticks(_runner, _title.started, PULL_BACK_TICKS)
