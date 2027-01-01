extends GameTestSuite
## Tests for Sit, the sunset sit at the summit (#301): you sit, the camera
## frames the view, any button gets you up.

var _player: Player3D
var _sit: Sit


func before_test() -> void:
	_player = new_player_3d_on_floor()
	var scene: PackedScene = load("res://scenes/props/home/sunset_sit.tscn") as PackedScene
	_sit = scene.instantiate() as Sit
	_sit.swing_seconds = 0.05
	_sit.settle_seconds = 0.0
	_sit.music_fade = 0.05
	_sit.position = Vector3(3, 0, 0)
	_player.get_parent().add_child(_sit)
	# Running the world is what readies the nodes in it.
	await physics_ticks(scene_runner(_player.get_parent()), 2)


func test_sitting_holds_you_on_the_seat() -> void:
	_sit.use(_player)

	assert_bool(_sit.is_sitting()).is_true()
	assert_bool(_player.controls_enabled).is_false()
	assert_vector(_player.global_position).is_equal_approx(Vector3(3, 0, 0), Vector3.ONE * 0.01)
	assert_str(_sit.prompt()).is_equal("")


func test_standing_up_gives_the_controls_back() -> void:
	_sit.use(_player)

	_sit.stand_up()
	var fired: bool = await wait_for_signal(_sit.stood)

	assert_bool(fired).is_true()
	assert_bool(_sit.is_sitting()).is_false()
	assert_bool(_player.controls_enabled).is_true()
	assert_str(_sit.prompt()).is_not_empty()


func test_any_key_gets_you_up() -> void:
	_sit.use(_player)
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true

	_sit._unhandled_input(key)

	assert_bool(_sit.is_sitting()).is_false()


func test_moving_the_mouse_does_not() -> void:
	_sit.use(_player)

	_sit._unhandled_input(InputEventMouseMotion.new())

	assert_bool(_sit.is_sitting()).is_true()


func test_the_press_that_sat_you_down_does_not_stand_you_up() -> void:
	_sit.settle_seconds = 5.0
	_sit.use(_player)
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true

	_sit._unhandled_input(key)

	assert_bool(_sit.is_sitting()).is_true()


func test_sitting_again_before_the_music_has_faded_keeps_it_playing() -> void:
	var music: AudioStreamPlayer = _sit.get_node("Music") as AudioStreamPlayer
	_sit.use(_player)
	_sit.stand_up()
	await wait_for_signal(_sit.stood)

	_sit.use(_player)
	await get_tree().create_timer(_sit.music_fade + 0.3).timeout

	assert_bool(music.playing).is_true()


func test_the_tune_loops_over_its_whole_length() -> void:
	var music: AudioStreamPlayer = _sit.get_node("Music") as AudioStreamPlayer
	var wav: AudioStreamWAV = music.stream as AudioStreamWAV

	assert_int(wav.loop_mode).is_equal(AudioStreamWAV.LOOP_FORWARD)
	assert_int(wav.loop_end).is_equal(int(wav.get_length() * float(wav.mix_rate)))


func test_a_listening_seat_lets_you_up_with_the_button_that_sat_you_down() -> void:
	var seat: Sit = (load("res://scenes/wildlife/listening_seat.tscn") as PackedScene).instantiate()
	seat.settle_seconds = 0.0
	_player.get_parent().add_child(seat)
	seat.use(_player)
	var detector: InteractionDetector3D = _player.get_node("InteractionDetector")
	assert_str(detector.interact_prompt()).is_not_empty()
	var press: InputEventAction = InputEventAction.new()
	press.pressed = true
	press.action = &"ui_left"
	seat._unhandled_input(press)
	assert_bool(seat.is_sitting()).is_true()

	press.action = &"interact"
	seat._unhandled_input(press)

	assert_bool(seat.is_sitting()).is_false()
	assert_bool(_player.controls_enabled).is_true()


func test_walking_up_to_a_listening_seat_does_not_walk_you_off_it() -> void:
	var seat: Sit = (load("res://scenes/wildlife/listening_seat.tscn") as PackedScene).instantiate()
	seat.settle_seconds = 0.0
	_player.get_parent().add_child(seat)
	Input.action_press("move_up")
	seat.use(_player)
	seat._process(1.0)
	assert_bool(seat.is_sitting()).is_true()

	Input.action_release("move_up")
	seat._process(0.1)
	Input.action_press("move_up")
	seat._process(0.1)
	Input.action_release("move_up")
	assert_bool(seat.is_sitting()).is_false()


func test_a_scene_that_takes_over_while_you_listen_keeps_the_controls() -> void:
	var seat: Sit = (load("res://scenes/wildlife/listening_seat.tscn") as PackedScene).instantiate()
	_player.get_parent().add_child(seat)
	seat.use(_player)
	# Whatever took over holds them off.
	_player.controls_enabled = false

	seat._process(0.1)

	assert_bool(seat.is_sitting()).is_false()
	assert_bool(_player.controls_enabled).is_false()
