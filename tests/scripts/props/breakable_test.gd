extends GameTestSuite
## Tests for what a cut smashes (#1209): it breaks once and pays once, what was inside lies
## in reach, a save never pays twice or loses any, and the pieces tidy themselves away.

const POT: PackedScene = preload("res://scenes/props/breakables/pot_blue_wave.tscn")
const BARREL: PackedScene = preload("res://scenes/props/breakables/barrel.tscn")
const TOMATO: Item = preload("res://data/items/tomato.tres")
const FLAG: StringName = &"cove_smashed_test"

var _place: Node3D
var _runner: GdUnitSceneRunner


func before_test() -> void:
	_place = Node3D.new()
	auto_free(_place)
	_runner = scene_runner(_place)


func after_test() -> void:
	Game.dialogue.reset()
	Game.pockets.reset()
	Kept.forget(_place)


func test_it_breaks_once_and_what_was_inside_is_put_out_once() -> void:
	var pot: Breakable = _pot(TOMATO, 2)

	assert_bool(pot.smash(Vector3.BACK)).is_true()
	assert_bool(pot.smash(Vector3.BACK)).is_false()

	assert_bool(pot.visible).is_false()
	assert_int(_lying().size()).is_equal(2)


# However the pieces fly, the food stays inside an arm's length of where the pot stood.
func test_what_was_inside_stays_in_reach() -> void:
	var pot: Breakable = _pot(TOMATO, 5)
	pot.smash(Vector3.BACK)

	for pickup: Pickup3D in _lying():
		assert_float(pickup.global_position.distance_to(pot.global_position)).is_less(1.0)


# It comes down beside the pot, where whoever broke it can see it, unless a wall is there.
func test_what_was_inside_lands_to_the_side_but_never_in_a_wall() -> void:
	_floor()
	var wall: StaticBody3D = StaticBody3D.new()
	var slab: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.2, 2.0, 6.0)
	slab.shape = box
	wall.add_child(slab)
	_place.add_child(wall)
	wall.global_position = Vector3(0.5, 1.0, 0.0)
	var pot: Breakable = _pot(TOMATO, 2)
	await physics_ticks(_runner, 2)
	pot.smash(Vector3.BACK)
	for pickup: Pickup3D in _lying():
		assert_float(pickup.global_position.x).is_less(0.3)
		assert_float(absf(pickup.global_position.x)).is_greater(0.3)


# It can't be pocketed before it has been seen.
func test_tideglass_is_only_taken_once_it_is_down() -> void:
	_floor()
	var pot: Breakable = _pot(null, 1, 1)
	pot.smash(Vector3.BACK)
	assert_bool(_glass().by_touch).is_false()
	await physics_ticks(_runner, 80)
	assert_bool(_glass().by_touch).is_true()
	# Its shadow is under it, so you can tell where it hangs.
	var shade: Node3D = _glass().find_child("Shade", true, false) as Node3D
	assert_bool(shade.is_visible_in_tree()).is_true()
	assert_float(shade.global_position.y).is_equal_approx(0.0, 0.1)


func test_a_broken_one_is_still_broken_after_a_load_and_pays_nothing_more() -> void:
	var pot: Breakable = _pot(TOMATO)
	pot.smash(Vector3.BACK)
	var kept: Dictionary = Kept.capture(_place)
	for pickup: Pickup3D in _lying():
		pickup.free()
	pot.name = "Gone"
	pot.free()

	var again: Breakable = _pot(TOMATO)
	Kept.restore(_place, kept)

	assert_bool(again.is_broken).is_true()
	assert_bool(again.visible).is_false()
	assert_bool(again.smash(Vector3.BACK)).is_false()
	assert_int(_lying().size()).is_equal(0)


func test_an_untouched_one_is_whole_again_when_an_earlier_save_is_loaded() -> void:
	var pot: Breakable = _pot(TOMATO)
	assert_dict(pot.to_dict()).is_empty()
	pot.smash(Vector3.BACK)
	pot.restore({})

	assert_bool(pot.is_broken).is_false()
	assert_bool(pot.visible).is_true()


# Money left lying is still there after a load, and money pocketed never comes back.
func test_tideglass_left_lying_survives_a_load_and_is_paid_once() -> void:
	var pot: Breakable = _pot(null, 1, 3)
	pot.smash(Vector3.BACK)
	var data: Dictionary = pot.to_dict()
	pot.name = "Gone"
	_glass().free()
	pot.free()

	var again: Breakable = _pot(null, 1, 3)
	again.restore(data)
	assert_object(_glass()).is_not_null()
	_glass().pick_up(null)
	assert_int(Game.pockets.coins).is_equal(3)

	_glass().free()
	again.name = "GoneToo"
	again.free()
	var last: Breakable = _pot(null, 1, 3)
	last.restore(data)
	assert_object(_glass()).is_null()


func test_after_a_night_it_is_back_and_empty() -> void:
	var pot: Breakable = _pot(TOMATO)
	pot.smash(Vector3.BACK)
	for pickup: Pickup3D in _lying():
		pickup.free()

	Breakable.mend_all(_place)
	assert_bool(pot.visible).is_true()
	assert_bool(pot.smash(Vector3.BACK)).is_true()
	assert_int(_lying().size()).is_equal(0)


func test_the_pieces_land_and_go_and_never_pile_up() -> void:
	_floor()
	for index: int in 12:
		var pot: Breakable = POT.instantiate() as Breakable
		pot.position = Vector3(index * 0.8, 0.0, 0.0)
		_place.add_child(pot)
		pot.smash(Vector3.BACK)
	assert_int(BrokenPieces.count()).is_less_equal(BrokenPieces.MOST)
	await physics_ticks(_runner, 60)
	for node: Node in _place.find_children("*", "RigidBody3D", true, false):
		assert_float((node as RigidBody3D).global_position.y).is_greater(-0.3)
	await physics_ticks(_runner, 130)
	assert_int(_place.find_children("*", "RigidBody3D", true, false).size()).is_equal(0)


func test_a_cut_breaks_what_it_reaches_in_front_and_nothing_behind() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_place.add_child(player.get_parent())
	await physics_ticks(_runner, 2)
	var cut: KnifeCut = KnifeCut.new()
	cut.reach = 1.4
	cut.arc_degrees = 110.0
	var ahead: Breakable = _pot()
	ahead.global_position = player.global_position + player.facing
	var behind: Breakable = _pot()
	behind.global_position = player.global_position - player.facing
	var above: Breakable = _pot()
	above.global_position = ahead.global_position + Vector3.UP * 3.0

	assert_int(Breakable.swept(player, cut)).is_equal(1)
	assert_bool(ahead.is_broken).is_true()
	assert_bool(behind.is_broken).is_false()
	assert_bool(above.is_broken).is_false()


# The knife itself, not just the sum: there needn't be a creature about.
func test_a_swing_of_the_knife_breaks_a_pot() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_place.add_child(player.get_parent())
	await physics_ticks(_runner, 10)
	var pot: Breakable = _pot()
	pot.global_position = player.global_position + player.facing * 0.9
	await strike_and_land(_runner, player)
	assert_bool(pot.is_broken).is_true()


# The press mustn't be lost to what the last pot dropped.
func test_the_knife_still_swings_with_something_lying_in_reach() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_place.add_child(player.get_parent())
	await physics_ticks(_runner, 10)
	player.toolbar.select_knife()
	Pickup3D.spawn(_place, player.global_position + player.facing * 0.6, ItemInstance.new(TOMATO))
	await physics_ticks(_runner, 4)
	var detector: InteractionDetector3D = player.get_node("InteractionDetector") \
			as InteractionDetector3D
	assert_object(detector.focused).is_not_null()
	assert_bool(detector.try_use()).is_false()


func test_a_wall_keeps_a_pot_behind_it_whole() -> void:
	var player: Player3D = new_player_3d_on_floor()
	_place.add_child(player.get_parent())
	var wall: StaticBody3D = StaticBody3D.new()
	var slab: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(3.0, 3.0, 0.1)
	slab.shape = box
	wall.add_child(slab)
	_place.add_child(wall)
	await physics_ticks(_runner, 2)
	wall.look_at_from_position(player.global_position + player.facing * 1.0,
			player.global_position + player.facing * 2.0)
	var pot: Breakable = _pot()
	pot.global_position = player.global_position + player.facing * 1.4
	await physics_ticks(_runner, 2)
	var cut: KnifeCut = KnifeCut.new()
	cut.reach = 1.6
	cut.arc_degrees = 110.0
	assert_int(Breakable.swept(player, cut)).is_equal(0)

	# Nor does one tall enough to hide the wall let the blade through to it.
	var near: Breakable = BARREL.instantiate() as Breakable
	_place.add_child(near)
	near.global_position = player.global_position + player.facing * 0.6
	await physics_ticks(_runner, 2)
	assert_int(Breakable.swept(player, cut)).is_equal(1)
	assert_bool(near.is_broken).is_true()
	assert_bool(pot.is_broken).is_false()


func test_a_run_of_smashes_climbs_and_a_pause_starts_again() -> void:
	assert_int(BreakSounds.step_after(0, 30)).is_equal(1)
	assert_int(BreakSounds.step_after(BreakSounds.SCALE.size() - 1, 30)).is_equal(
			BreakSounds.SCALE.size() - 1)
	assert_int(BreakSounds.step_after(4, BreakSounds.RUN_TICKS)).is_equal(0)


func _pot(item: Item = null, how_many: int = 1, glass: int = 0) -> Breakable:
	var pot: Breakable = POT.instantiate() as Breakable
	pot.name = "Pot"
	pot.item = item
	pot.how_many = how_many
	pot.tideglass = glass
	pot.found_flag = FLAG if glass > 0 else &""
	_place.add_child(pot)
	return pot


func _floor() -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	var slab: CollisionShape3D = CollisionShape3D.new()
	slab.shape = WorldBoundaryShape3D.new()
	ground.add_child(slab)
	_place.add_child(ground)


func _lying() -> Array[Pickup3D]:
	var found: Array[Pickup3D] = []
	for child: Node in _place.get_children():
		if child is Pickup3D and not child.is_queued_for_deletion():
			found.append(child as Pickup3D)
	return found


func _glass() -> LooseCoins:
	for child: Node in _place.get_children():
		if child is LooseCoins:
			return child as LooseCoins
	return null
