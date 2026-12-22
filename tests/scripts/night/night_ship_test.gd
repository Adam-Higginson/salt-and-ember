extends GameTestSuite
## The spyglass's ships out in the storm (#834): each rides on a plain far ship.

const NightShip = preload("res://scripts/night/night_ship.gd")
const FAR_SHIP: PackedScene = preload("res://scenes/prototype/weather/far_ship.tscn")


func test_every_rig_has_its_lantern_and_gives_the_far_ship_back() -> void:
	for masts: int in [1, 2, 3]:
		var ship: FarShip = FAR_SHIP.instantiate() as FarShip
		auto_free(ship)
		ship.masts = masts
		add_child(ship)
		var body: Node3D = ship.get_node(^"Body") as Node3D
		var hull: NightShip = NightShip.new()
		hull.board(ship, 0.0)
		assert_bool(body.visible).is_false()
		# Hung out over the bow, clear of the water.
		var bow: Vector3 = ship.to_local(hull.flame())
		assert_float(bow.z).is_less(-0.4 * ship.hull_length)
		assert_float(bow.y).is_greater(0.0)
		hull.free()
		assert_bool(body.visible).is_true()
