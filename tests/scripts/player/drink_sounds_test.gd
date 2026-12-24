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
		assert_int(sounds.times_played(cue)).is_greater(0)
	assert_bool(sounds.is_waiting()).is_false()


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
	for voice: Node in sounds.get_children():
		assert_bool((voice as AudioStreamPlayer).playing).is_false()


func _all_played(sounds: DrinkSounds) -> int:
	var total: int = 0
	for cue: DrinkSounds.Cue in DrinkSounds.RECORDINGS:
		total += sounds.times_played(cue)
	return total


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
