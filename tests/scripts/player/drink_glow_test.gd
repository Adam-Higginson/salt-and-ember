extends GameTestSuite
## Tests for DrinkGlow (#950): it shows with the drink, goes when the drink is
## broken off, and leaves nothing on the character. (How it looks isn't tested.)

const JAR: Item = preload("res://data/items/jar.tres")
const CRAB: Item = preload("res://data/items/pan_seared_crab.tres")
const NightFlask = preload("res://scripts/night/night_flask.gd")


func test_it_glows_with_the_drink_and_then_nothing_is_left() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 60)
	var glow: DrinkGlow = _glow(player)
	_assert_nothing_left(player)

	assert_bool(_eater(player).begin()).is_true()
	assert_bool(glow.is_glowing()).is_true()
	await _eater(player).healed
	await physics_ticks(runner, 6)

	assert_int(_painted_parts(player)).is_greater(0)
	assert_bool(glow.is_fading()).is_false()
	await physics_ticks(runner, 180)
	_assert_nothing_left(player)


func test_a_blow_partway_puts_it_out_and_leaves_the_body_to_the_rim() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 60)
	_eater(player).begin()
	await physics_ticks(runner, 50)
	assert_int(_painted_parts(player)).is_greater(0)

	duellist_of(player).receive_hit(1, player.global_position + Vector3.FORWARD)
	assert_int(_painted_parts(player)).is_equal(0)
	assert_bool(_has_the_rim(player)).is_true()
	assert_bool(_glow(player).is_fading()).is_true()
	await physics_ticks(runner, 40)

	_assert_nothing_left(player)


func test_breaking_it_off_fades_it_rather_than_cutting_it() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 60)
	_eater(player).begin()
	await physics_ticks(runner, 50)

	_eater(player).stop()
	assert_bool(_glow(player).is_glowing()).is_true()
	assert_bool(_glow(player).is_fading()).is_true()
	await physics_ticks(runner, 30)

	_assert_nothing_left(player)


func test_moving_off_with_the_hearts_back_keeps_the_glow() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 60)
	_eater(player).begin()
	await _eater(player).healed

	_eater(player).stop()
	await physics_ticks(runner, 15)

	assert_bool(_glow(player).is_glowing()).is_true()
	assert_bool(_glow(player).is_fading()).is_false()


func test_it_can_start_again_while_the_last_one_fades() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 60)
	_eater(player).begin()
	await physics_ticks(runner, 50)
	_eater(player).stop()

	assert_bool(_eater(player).begin()).is_true()
	await physics_ticks(runner, 30)

	assert_bool(_glow(player).is_glowing()).is_true()
	assert_bool(_glow(player).is_fading()).is_false()


func test_no_ember_shows_before_the_hearts_are_back() -> void:
	var player: Player3D = _hurt_holding(NightFlask.full())
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 60)
	var embers: GPUParticles3D = _glow(player).get_node(^"Embers") as GPUParticles3D
	# The second drink follows straight on from the first one's embers.
	for drink: int in 2:
		assert_bool(_eater(player).begin()).is_true()
		for tick: int in 10:
			assert_bool(embers.visible).is_false()
			await physics_ticks(runner, 5)
		await _eater(player).healed
		assert_bool(embers.visible).is_true()
		_eater(player).stop()
		await physics_ticks(runner, 5)
		duellist_of(player).hearts.hurt(2)
		player.toolbar.add(NightFlask.full())
		for slot: int in Toolbar.SLOT_COUNT:
			if not _eater(player).has_food_in_hand():
				player.toolbar.select(slot)


func test_solid_food_warms_you_without_any_steam() -> void:
	var jar: ItemInstance = ItemInstance.new(JAR)
	jar.contents.add_item(ItemInstance.new(CRAB, 2))
	var player: Player3D = _hurt_holding(jar)
	var runner: GdUnitSceneRunner = scene_runner(player.get_parent())
	await physics_ticks(runner, 60)

	assert_bool(_eater(player).begin()).is_true()
	await physics_ticks(runner, 25)
	assert_float(_steam_strength(player)).is_equal(0.0)
	await _eater(player).healed
	await physics_ticks(runner, 6)

	assert_int(_painted_parts(player)).is_greater(0)


func _assert_nothing_left(player: Player3D) -> void:
	var glow: DrinkGlow = _glow(player)
	assert_bool(glow.is_glowing()).is_false()
	assert_bool(glow.is_processing()).is_false()
	assert_int(_painted_parts(player)).is_equal(0)
	for piece: Node in glow.get_children():
		assert_bool((piece as Node3D).visible).is_false()


# The parts of the body and what's in the hand with the drink's own paint on.
func _painted_parts(player: Player3D) -> int:
	return _parts_with(player, DrinkGlow.WARMTH)


func _has_the_rim(player: Player3D) -> bool:
	return _parts_with(player, preload("res://shaders/ember_rim.gdshader")) > 0


func _parts_with(player: Player3D, look: Shader) -> int:
	var total: int = 0
	for node: Node in player.find_children("*", "MeshInstance3D", true, false):
		var paint: ShaderMaterial = (node as MeshInstance3D).material_overlay as ShaderMaterial
		if paint != null and paint.shader == look:
			total += 1
	return total


func _steam_strength(player: Player3D) -> float:
	var steam: MeshInstance3D = _glow(player).get_node(^"Steam") as MeshInstance3D
	var paint: ShaderMaterial = steam.material_override as ShaderMaterial
	var strength: float = paint.get_shader_parameter(&"strength")
	return strength


func _eater(player: Player3D) -> Eater:
	return player.get_node(^"Eater") as Eater


func _glow(player: Player3D) -> DrinkGlow:
	return player.get_node(^"DrinkGlow") as DrinkGlow


# On one heart, with something to drink or eat in hand.
func _hurt_holding(vessel: ItemInstance) -> Player3D:
	var player: Player3D = new_player_3d_on_floor()
	player.ready.connect(func() -> void:
		duellist_of(player).hearts.hurt(4)
		player.toolbar.add(vessel), CONNECT_ONE_SHOT)
	return player
