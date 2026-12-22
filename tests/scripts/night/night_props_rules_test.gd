extends GameTestSuite
## The sums behind the storm night's props (#834): the door the wind has, the
## thing's broken walk and the pot that must fill every mug.

const Cellar = preload("res://scripts/night/night_cellar.gd")
const PaintedProp = preload("res://scripts/art/painted_prop.gd")
const WindDoor = preload("res://scripts/night/wind_door.gd")
const BrokenWalk = preload("res://scripts/night/broken_walk.gd")
const PotDrink = preload("res://scripts/night/pot_drink.gd")
const Kitchen = preload("res://scripts/night/night_kitchen.gd")
const Clock = preload("res://scripts/night/hiding_clock.gd")


func test_the_door_holds_bursts_and_never_goes_through_the_wall() -> void:
	var door: WindDoor = WindDoor.new()
	var bangs: Array[float] = []
	door.banged.connect(func(speed: float) -> void: bangs.append(speed))
	while door.elapsed < WindDoor.BURSTS_AT:
		door.advance(1.0 / 60.0)
	assert_float(door.angle).is_less(0.6)
	assert_array(bangs).is_empty()
	# Slow frames too: this is where a door is thrown through its wall.
	for i: int in 200:
		door.advance(0.1)
		assert_float(door.angle).is_between(WindDoor.SHUT, WindDoor.WALL)
	assert_int(bangs.size()).is_greater(0)
	assert_float(bangs[0]).is_equal(bangs.max())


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
	for poured: int in Clock.MUGS:
		var level: float = Kitchen.LEVEL - Kitchen.A_MUG * poured - Kitchen.HEAD
		var tilt: float = PotDrink.tilt_for(level)
		assert_float(tilt).is_between(0.0, PI * 0.5)
		assert_float(PotDrink.brim(tilt)).is_equal_approx(level, 0.002)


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


# Every part of our own models is painted: with strokes, or a picture of its own.
func test_nothing_of_ours_is_left_a_plain_colour() -> void:
	for file: String in ["cellar", "chocolate_tin", "milk_bottle", "mug", "salt_pot", "sword", "torch"]:
		var from: PackedScene = load("res://assets/placeholder/night/%s.glb" % file) as PackedScene
		var prop: Node3D = PaintedProp.make(from)
		auto_free(prop)
		for node: Node in prop.find_children("*", "MeshInstance3D", true, false):
			var part: MeshInstance3D = node as MeshInstance3D
			for i: int in part.mesh.get_surface_count():
				var plain: StandardMaterial3D = part.get_active_material(i) as StandardMaterial3D
				if plain != null and plain.resource_name != "Dark":
					assert_object(plain.albedo_texture) \
							.override_failure_message("%s: %s is bare" % [file, plain.resource_name]) \
							.is_not_null()
