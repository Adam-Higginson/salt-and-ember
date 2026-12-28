extends GameTestSuite
## The sums behind the storm night's props (#834): the door the wind has, the
## thing's broken walk and the pot that must fill every mug.

const Cellar = preload("res://scripts/night/night_cellar.gd")
const WindDoor = preload("res://scripts/night/wind_door.gd")
const BrokenWalk = preload("res://scripts/night/broken_walk.gd")
const PotDrink = preload("res://scripts/night/pot_drink.gd")
const Kitchen = preload("res://scripts/night/night_kitchen.gd")
## One each for the twins and Otis.
const MUGS: int = 3
## As far as a door still on its latch can give, in radians.
const RATTLE: float = 0.1


func test_the_door_holds_bursts_and_never_goes_through_the_wall() -> void:
	var door: WindDoor = WindDoor.new()
	var bangs: Array[float] = []
	door.banged.connect(func(speed: float) -> void: bangs.append(speed))
	# Shut until it bursts, or somebody at the table would notice.
	while door.elapsed < WindDoor.BURSTS_AT - 0.05:
		door.advance(1.0 / 60.0)
		assert_float(door.angle).is_between(WindDoor.SHUT, RATTLE)
	assert_array(bangs).is_empty()
	# Slow frames too: this is where a door is thrown through its wall.
	for i: int in 200:
		door.advance(0.1)
		assert_float(door.angle).is_between(WindDoor.SHUT, WindDoor.WALL)
	assert_int(bangs.size()).is_greater(0)
	assert_float(bangs[0]).is_equal(bangs.max())


func test_the_door_gathers_speed_as_it_bursts_and_never_leaps() -> void:
	var door: WindDoor = WindDoor.new()
	# Up to the last frames it is held, so the burst itself is watched.
	while door.elapsed < WindDoor.BURSTS_AT - 0.05:
		door.advance(1.0 / 60.0)
	var last: float = 0.0
	while door.elapsed < WindDoor.BURSTS_AT + 1.0:
		var from: float = door.angle
		door.advance(1.0 / 60.0)
		if door.angle > 1.0 and door.speed < 0.0:
			# It has hit the wall and is on its way back.
			break
		var turned: float = door.angle - from
		# No frame may jump ahead and leave the next one crawling.
		assert_float(turned).is_greater_equal(last)
		last = turned
	assert_float(door.angle).is_greater(1.0)


func test_the_broken_walk_gets_there_but_only_in_lurches() -> void:
	var walk: BrokenWalk = BrokenWalk.new()
	var gone: float = 0.0
	var still: float = 0.0
	for i: int in 60 * 8:
		walk.advance(1.0 / 60.0, true)
		gone += walk.pace / 60.0
		still += 1.0 / 60.0 if is_zero_approx(walk.pace) else 0.0
	assert_float(gone).is_greater(2.0)
	assert_float(still).is_greater(3.0)


func test_with_nowhere_to_go_it_stays_where_it_is() -> void:
	var walk: BrokenWalk = BrokenWalk.new()
	for i: int in 60 * 6:
		walk.advance(1.0 / 60.0, false)
		assert_float(walk.pace).is_equal(0.0)


func test_what_is_left_in_the_pot_always_reaches_the_lip() -> void:
	# As it was for the third mug, which could never be filled.
	for poured: int in MUGS:
		var level: float = Kitchen.LEVEL - Kitchen.A_MUG * poured - Kitchen.HEAD
		var tilt: float = PotDrink.tilt_for(level)
		assert_float(tilt).is_between(0.0, PI * 0.5)
		assert_float(PotDrink.brim(tilt)).is_equal_approx(level, 0.002)


func test_a_full_bag_never_leaves_you_without_the_milk_and_the_chocolate() -> void:
	var player: Player3D = auto_free(Player3D.new())
	player.toolbar = auto_free(Toolbar.new())
	fill_toolbar(player.toolbar)
	Kitchen.pocket(player, Kitchen.MILK)
	Kitchen.pocket(player, Kitchen.TIN)
	var in_pot: Array[ItemInstance] = []
	for i: int in 2:
		var next: Item = Kitchen.next_to_add(player.toolbar, in_pot)
		assert_object(next).is_not_null()
		in_pot.append(ItemInstance.new(next))
	assert_object(Kitchen.next_to_add(player.toolbar, in_pot)).is_null()


func test_with_both_in_the_bag_you_choose_which_goes_in() -> void:
	var bag: Toolbar = auto_free(Toolbar.new())
	bag.add(ItemInstance.new(Kitchen.MILK))
	bag.add(ItemInstance.new(Kitchen.TIN))
	var in_pot: Array[ItemInstance] = []
	for i: int in Toolbar.SLOT_COUNT:
		bag.select(i)
		var held: ItemInstance = bag.get_item(i)
		if held == null:
			assert_object(Kitchen.next_to_add(bag, in_pot)).is_null()
		else:
			assert_object(Kitchen.next_to_add(bag, in_pot)).is_same(held.item)


# A camera whose arm starts inside one of a body's shapes passes through all the
# others, so brushing past a crate would let it out through the cellar's walls.
func test_each_cellar_wall_stops_the_camera_by_itself() -> void:
	var cellar: Cellar = Cellar.new()
	auto_free(cellar)
	var walls: int = 0
	for child: Node in cellar.get_children():
		if child is StaticBody3D and child.scene_file_path.is_empty():
			walls += 1
			assert_int(child.get_child_count()).is_equal(1)
	assert_int(walls).is_greater(4)


## The floor stops a lamp that casts a shadow. One that doesn't would shine
## through it, so it has to leave the cellar out, however the player's setting
## stands or changes while they are down there (#928).
func test_no_lamp_without_a_shadow_lights_the_cellar_through_the_floor() -> void:
	var house: Node3D = Node3D.new()
	auto_free(house)
	var lamps: Array[OmniLight3D] = []
	for casts: bool in [true, false, true]:
		var lamp: OmniLight3D = OmniLight3D.new()
		lamp.shadow_enabled = casts
		house.add_child(lamp)
		lamp.owner = house
		lamps.append(lamp)
	lamps[2].add_to_group(PictureDetail.KEEPS_SHADOW_GROUP)
	add_child(house)
	var masks: Array[int] = []
	for lamp: OmniLight3D in lamps:
		masks.append(lamp.light_cull_mask)
	GameSettings.set_lamp_shadows(false)
	var cellar: Cellar = Cellar.new()
	cellar.fit(house)
	for on: bool in [false, true, false]:
		GameSettings.set_lamp_shadows(on)
		for lamp: OmniLight3D in lamps:
			assert_bool(lamp.light_cull_mask & Cellar.LAYER != 0).is_equal(lamp.shadow_enabled)
		assert_bool(lamps[0].shadow_enabled).is_equal(on)
	# They are all put right when the night is over.
	cellar.free()
	for i: int in lamps.size():
		assert_int(lamps[i].light_cull_mask).is_equal(masks[i])
	GameSettings.restore_defaults()
