extends GameTestSuite
## The same campfire and bee senses as the island, on a small flat stretch of ground.
const Fire = preload("res://scripts/first_voyage/bay_fire.gd")
const Lunch = preload("res://scripts/first_voyage/bay_lunch.gd")
const STICK := preload("res://data/tools/bay_stick.tres")

var _runner: GdUnitSceneRunner
var _hero: Player3D
var _fire: Fire
var _pit: Node3D
var _water: ReefSwimmer
var _taken: int
var _learned: int


func before_test() -> void:
	_taken = 0
	_learned = 0
	_hero = new_player_3d_on_floor()
	var world := _hero.get_parent()
	_runner = scene_runner(world)
	_hero.controls_enabled = true
	_water = auto_free(ReefSwimmer.new())
	_pit = Lunch.FIRE.instantiate() as Node3D
	_pit.set_script(null)
	for path: String in ["Reach", "GroundSnap", "OnTheFire", "Bunch", "Clearing"]:
		_pit.get_node(path).free()
	_pit.position = Vector3(0, 0, 1.15)
	world.add_child(_pit)
	_fire = Fire.new()
	_fire.position = Vector3(10, 0, 0)
	world.add_child(_fire)
	_fire.patch = Vector3(-4, 0, 0)
	_fire.flowers = Vector3(4, 0, 0)
	_fire.kindling = Vector3(0, 0, -4)
	_fire._bees(_hero)
	_fire.bind_fire(_hero, _water, _pit)
	_fire.harvested.connect(func() -> void: _taken += 1)
	_fire.smoked.connect(func() -> void: _learned += 1)
	await physics_ticks(_runner, 2)


func _use(has_box: bool = true) -> void:
	assert_bool(_fire.use(_fire.action(has_box, false))).is_true()


func test_smoke_allows_one_harvest_even_after_swimming_and_relighting() -> void:
	_use(false)
	assert_bool(_fire.lit).is_false()
	assert_bool(_pit.is_in_group(Flames.GROUP)).is_false()
	_use()
	assert_bool(_pit.is_in_group(Flames.GROUP)).is_true()
	place_player_3d(_runner, _fire.patch)
	_use()
	assert_bool(_hero.toolbar.has_item(HeatherSmoke.HEATHER.id)).is_true()
	place_player_3d(_runner, Vector3.ZERO)
	_use()
	assert_bool(_fire.smoke.is_lit()).is_true()
	_water.state = ReefSwimmer.State.SURFACE
	await physics_ticks(_runner, 2)
	assert_bool(_fire.smoke.is_lit()).is_false()
	_water.state = ReefSwimmer.State.LAND
	_use()
	await physics_ticks(_runner, 6)
	var hot := _fire.record()
	var remaining := _fire.smoke.left()
	_fire.restore({})
	assert_bool(_fire.smoke.is_lit()).is_false()
	_fire.restore(hot)
	assert_bool(_fire.lit).is_true()
	assert_float(_fire.smoke.left()).is_equal_approx(remaining, 0.001)
	place_player_3d(_runner, _fire.position + Vector3.FORWARD)
	await physics_ticks(_runner, 6)
	assert_int(_learned).is_equal(1)
	assert_bool(_fire.swarm.lets_you_pick()).is_true()
	_use()
	assert_int(_taken).is_equal(1)
	_fire.restore(_fire.record(), true)
	assert_str(_fire.action(true, true)).is_empty()
	assert_bool(_fire.use(Fire.WAX)).is_false()
	assert_int(_taken).is_equal(1)


func test_flame_is_not_smoke_and_green_fuel_can_be_lit_from_the_stick() -> void:
	_use()
	var gear := _hero.toolbar
	assert_bool(gear.add_tool(STICK)).is_true()
	for slot: int in Toolbar.SLOT_COUNT:
		if gear.get_tool(slot) == STICK:
			gear.select(slot)
			break
	_use()
	assert_bool(_fire.torch_lit).is_true()
	place_player_3d(_runner, _fire.position + Vector3.FORWARD)
	_fire.swarm.warning_seconds = 0.2
	var hearts := (_hero.get_node(^"Duellist") as Duellist).hearts
	var before := hearts.halves
	await physics_ticks(_runner, 50)
	_use()
	assert_int(_taken).is_zero()
	assert_int(hearts.halves).is_less(before)
	place_player_3d(_runner, _fire.flowers)
	_use()
	assert_bool(_fire.smoke.is_lit()).is_true()
	assert_bool(_fire.torch_lit).is_false()
	assert_bool(gear.has_tool(STICK.id)).is_true()
