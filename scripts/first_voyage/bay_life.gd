extends Node3D
## Wildlife at the waterline. Use the same gull, shoal and vegetation as the rest of home.
const Wildlife = preload("res://scripts/first_voyage/bay_wildlife.gd")
const MEADOW: Array[Vector2] = [
	Vector2(-0.5, 19), Vector2(0.9, 18.4), Vector2(2.6, 18), Vector2(4.6, 19), Vector2(1.2, 15.2),
	Vector2(2.4, 13), Vector2(5.2, 14), Vector2(6.2, 15.6), Vector2(5, 11.7), Vector2(2.9, 9.8),
	Vector2(6.9, 10.6), Vector2(0.3, 12.4), Vector2(5.5, 17), Vector2(3.2, 21), Vector2(7.6, 18)]

var _player: Player3D
var _bird: Gull
var _watch: ReefWatcher = ReefWatcher.new()


func setup(world: ReefWaters, terrain: Terrain3D) -> void:
	_player = world.walk.player
	var flock: Node3D = preload("res://scenes/prototype/weather/coastal_gulls.tscn").instantiate() as Node3D
	flock.position = Vector3(-75, 0, 88)
	flock.set("birds", 3)
	flock.set("height", 6.0)
	flock.set("call_range", 37.0)
	add_child(flock)
	_bird = Gull.new()
	add_child(_bird)
	_bird.flee_range = 4.5
	_bird.sit_on(GullPerch.make(GullPerch.Kind.JETTY, self,
			BayFrame.point(-4.9, 17.37, 1.72)), _player.global_position)
	for centre: Vector3 in [Vector3(-77.3, -0.6, 72.6), Vector3(-74.6, -0.6, 77.2)]:
		var fish: ReefSchool = ReefSchool.new()
		fish.watcher = _watch
		fish.plan = ReefSchoolPlan.new()
		fish.plan.home = centre
		fish.plan.band = Vector2(-1.3, -0.24)
		fish.plan.size = 1.3
		fish.plan.seed_value = int(centre.z)
		fish.plan.roam = 1.3
		fish.plan.spread = 1.25
		add_child(fish)
	_eelgrass(terrain)
	var wild: Wildlife = Wildlife.new()
	add_child(wild)
	wild.setup(_player, terrain)


# Tall clumps between the mossy domes, as the painting has them.
func _eelgrass(terrain: Terrain3D) -> void:
	var count: int = 0
	for clump: Vector2 in MEADOW:
		for i: int in 4:
			var off: Vector2 = Vector2.from_angle(i * 2.38) * 0.17 * sqrt(i) * 1.3
			var at: Vector2 = BayFrame.spot(clump.x + off.x, clump.y + off.y)
			var bed: float = GroundSnap.height_at(terrain, at.x, at.y)
			if bed > -0.12 or bed < -3.5:
				continue
			count += 1
			var kind: String = "ribbon_weed" if count % 23 else "starfish"
			var tuft: MeshInstance3D = MeshInstance3D.new()
			tuft.mesh = ReefKit.mesh(kind)
			tuft.material_override = ReefKit.paint(kind)
			tuft.position = Vector3(at.x, bed, at.y)
			tuft.rotation.y = i * 1.4
			tuft.scale = Vector3(1.6, clampf(-bed * 1.5, 0.7, 1.9), 1.6)
			add_child(tuft)


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var at: Vector3 = _player.global_position
	_bird.live(delta, at, WindModel.shared)
	_watch.see(delta, at, _player.get_real_velocity(), at.y < 0.2, at.y < -1.2)
