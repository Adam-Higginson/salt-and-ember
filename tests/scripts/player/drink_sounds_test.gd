extends GameTestSuite
## Tests for DrinkSounds (#950): it follows the drink, and stops when the
## drink does. The recordings are private, so these count the cues. (What
## they sound like isn't tested.)

const JAR: Item = preload("res://data/items/jar.tres")
const CRAB: Item = preload("res://data/items/pan_seared_crab.tres")
const NightFlask = preload("res://scripts/night/night_flask.gd")


func test_a_whole_drink_plays_every_sound_and_ends_on_a_breath() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	var sounds: DrinkSounds = _sounds(player)

	assert_bool(_eater(player).begin()).is_true()
	await physics_ticks(runner, 130)

	for cue: DrinkSounds.Cue in DrinkSounds.RECORDINGS:
		if cue != DrinkSounds.Cue.RECORK:
			assert_int(sounds.times_played(cue)).is_greater(0)
	assert_int(sounds.times_played(DrinkSounds.Cue.RECORK)).is_equal(0)
	assert_bool(sounds.is_waiting()).is_false()


func test_the_breath_and_the_warmth_go_on_after_the_drink_is_finished() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	for part: String in ["Sigh", "Warmth"]:
		_voice(player, part).stream = _long_silence()
	_eater(player).begin()
	await _eater(player).ended
	await physics_ticks(runner, 15)

	for part: String in ["Sigh", "Warmth"]:
		assert_bool(_voice(player, part).playing).is_true()


func test_the_racing_heart_dips_for_the_drink_and_comes_back_if_you_are_stopped() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	var heart: AudioStreamPlayer = player.get_node(^"DuelSounds/Heartbeat") as AudioStreamPlayer
	var before: float = heart.volume_db
	_eater(player).begin()
	await physics_ticks(runner, 15)
	assert_float(heart.volume_db).is_less(before - 1.0)

	_eater(player).stop()
	await physics_ticks(runner, 15)
	assert_float(heart.volume_db).is_equal_approx(before, 0.1)


func test_moving_off_halfway_is_heard_as_the_cork_going_back_in() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	_eater(player).begin()
	await physics_ticks(runner, 30)
	_eater(player).stop()
	await physics_ticks(runner, 30)

	assert_int(_sounds(player).times_played(DrinkSounds.Cue.RECORK)).is_equal(1)
	assert_int(_sounds(player).times_played(DrinkSounds.Cue.SIGH)).is_equal(0)


func test_a_blow_partway_silences_the_rest() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	_eater(player).begin()
	await physics_ticks(runner, 15)
	assert_int(_sounds(player).times_played(DrinkSounds.Cue.LIFT)).is_equal(1)

	duellist_of(player).receive_hit(1, player.global_position + Vector3.FORWARD)
	await _nothing_more_plays(runner, _sounds(player))


func test_breaking_off_after_the_hearts_come_back_silences_the_rest_too() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	_eater(player).begin()
	await _eater(player).healed
	assert_bool(_sounds(player).is_waiting()).is_true()

	_eater(player).stop()
	await _nothing_more_plays(runner, _sounds(player))


func test_solid_food_from_a_jar_has_no_cork_and_no_gulps() -> void:
	var jar: ItemInstance = ItemInstance.new(JAR)
	jar.contents.add_item(ItemInstance.new(CRAB, 2))
	var player: Player3D = _hurt_holding(jar)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 30)
	var sounds: DrinkSounds = _sounds(player)

	assert_bool(_eater(player).begin()).is_true()
	await physics_ticks(runner, 130)

	for cue: DrinkSounds.Cue in DrinkSounds.CORKS + DrinkSounds.RUNNY:
		assert_int(sounds.times_played(cue)).is_equal(0)
	assert_int(sounds.times_played(DrinkSounds.Cue.WARMTH)).is_equal(1)


func _nothing_more_plays(runner: GdUnitSceneRunner, sounds: DrinkSounds) -> void:
	var before: int = _all_played(sounds)
	await physics_ticks(runner, 130)
	assert_int(_all_played(sounds)).is_equal(before)
	assert_bool(sounds.is_waiting()).is_false()
	# The cork going back in is meant to be heard, and sounds run in real time here.
	for voice: Node in sounds.get_children():
		if voice.name != &"Recork":
			assert_bool((voice as AudioStreamPlayer).playing).is_false()


func _all_played(sounds: DrinkSounds) -> int:
	var total: int = 0
	for cue: DrinkSounds.Cue in DrinkSounds.RECORDINGS:
		if cue != DrinkSounds.Cue.RECORK:
			total += sounds.times_played(cue)
	return total


func _voice(player: Player3D, part: String) -> AudioStreamPlayer:
	return _sounds(player).get_node(part) as AudioStreamPlayer


func _long_silence() -> AudioStreamWAV:
	var quiet: AudioStreamWAV = AudioStreamWAV.new()
	quiet.mix_rate = 8000
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(8000 * 4)
	quiet.data = bytes
	return quiet


func _eater(player: Player3D) -> Eater:
	return player.get_node(^"Eater") as Eater


func _sounds(player: Player3D) -> DrinkSounds:
	return player.get_node(^"DrinkSounds") as DrinkSounds


# On one heart, with something to drink or eat in hand.
func _hurt_holding(vessel: ItemInstance) -> Player3D:
	var player: Player3D = new_player_3d_on_floor()
	# Until the player's scene has one of its own.
	if player.get_node_or_null(^"DrinkSounds") == null:
		var sounds: DrinkSounds = DrinkSounds.new()
		sounds.name = "DrinkSounds"
		player.add_child(sounds)
	player.ready.connect(func() -> void:
		duellist_of(player).hearts.hurt(4)
		player.toolbar.add(vessel), CONNECT_ONE_SHOT)
	return player
