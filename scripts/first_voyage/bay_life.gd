extends Node3D
## Wildlife at the waterline. Use the same gull, shoal and vegetation as the rest of home.
var _player: Player3D
var _bird: Gull
var _watch: ReefWatcher = ReefWatcher.new()


func setup(world: ReefWaters, terrain: Terrain3D) -> void:
	_player = world.walk.player
	var flock: Node3D = preload("res://scenes/prototype/weather/coastal_gulls.tscn").instantiate() as Node3D
	flock.position = Vector3(-77, 0, 85)
	flock.set("birds", 3)
	flock.set("height", 6.0)
	flock.set("call_range", 37.0)
	add_child(flock)
	_bird = Gull.new()
	add_child(_bird)
	_bird.flee_range = 4.5
	_bird.sit_on(GullPerch.make(GullPerch.Kind.JETTY, self,
			Vector3(-71.28, 1.09, 74.4)), _player.global_position)
	for centre: Vector3 in [Vector3(-74, -0.76, 86.5), Vector3(-74.5, -0.75, 65)]:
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
		for i: int in 33:
			var x: float = centre.x + sin(i * 2.38) * (1.8 + i * 0.04)
			var z: float = centre.z + cos(i * 2.38) * (1.7 + i * 0.09)
			var y: float = GroundSnap.height_at(terrain, x, z)
			if y > -0.22 or y < -3.5:
				continue
			var kind: String = "eelgrass" if i % 5 else "starfish"
			var tuft: MeshInstance3D = MeshInstance3D.new()
			tuft.mesh = ReefKit.mesh(kind)
			tuft.material_override = ReefKit.paint(kind)
			tuft.position = Vector3(x, y, z)
			tuft.rotation.y = i * 1.4
			tuft.scale = Vector3.ONE * clampf(-y * 0.87, 0.48, 1.45)
			add_child(tuft)


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var at: Vector3 = _player.global_position
	_bird.step(delta, at, WindModel.shared)
	_watch.see(delta, at, _player.get_real_velocity(), at.y < 0.2, at.y < -1.2)
