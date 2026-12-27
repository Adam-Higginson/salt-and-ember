extends Node3D
## A repeatable detour in the rehearsal only. All four lamps can be lit in
## either direction. Riding down again resets the crossing for another go.

const SLIDE: PackedScene = preload("res://scenes/props/home/slide.tscn")
const LAMP: PackedScene = preload("res://scenes/prototype/props/lantern.tscn")
const TIMBER: Material = preload("res://assets/placeholder/materials/weathered_wood.tres")
const CENTRES: Array[Vector3] = [
	Vector3(-19.35, 14.48, 29.55), Vector3(-16.35, 14.67, 29.55),
	Vector3(-13.35, 14.86, 29.55), Vector3(-10.35, 15.05, 29.55),
]

var player: Player3D
var across: HookLine
var lamps: Array[Lantern] = []
var boards: Array[StaticBody3D] = []
var _halos: Array[MeshInstance3D] = []
var _edges: Array[StandardMaterial3D] = []
var _celebration: Tween
var _wood: StandardMaterial3D = StandardMaterial3D.new()
var _paint: StandardMaterial3D = StandardMaterial3D.new()
var _gold: StandardMaterial3D = StandardMaterial3D.new()


func _ready() -> void:
	_wood.albedo_color = Color("593339")
	_paint.albedo_color = Color("126567")
	_gold.albedo_color = Color("ffbc49")
	across = SLIDE.instantiate() as HookLine
	across.name = "Across"
	# Keep the post out of the camera's path as the rider swings under the rope.
	var top: Node3D = across.get_node(^"TopPost") as Node3D
	top.position = Vector3(-9.6, 26.3, 39.15)
	top.rotation.y = -0.695
	across.top.position.z = 1.17
	across.reach.position.z = 1.17
	_beam(top, Vector3(0, 2.76, 0.57), Vector3(0.12, 0.12, 1.48), _wood)
	_beam(top, Vector3(0, 2.76, 1.22), Vector3(0.16, 0.16, 0.16), _gold)
	# Hang the rope out from the post to leave room for the dismount.
	var bottom: Node3D = across.get_node(^"BottomPost") as Node3D
	bottom.position = Vector3(-21.25, 14.3, 28.55)
	across.bottom.position.z = 2.6
	_beam(bottom, Vector3(0, 2.76, 1.3), Vector3(0.17, 0.16, 2.9), _wood)
	_beam(bottom, Vector3(0, 2.76, 2.65), Vector3(0.2, 0.2, 0.18), _gold)
	across.sag = 0.25
	across.start_speed = 6.8
	across.ridden.connect(reset_lights)
	add_child(across)
	for at: Vector3 in CENTRES:
		_make_stage(at)
	# The lower planks catch a short hop. Jump from them to either neighbour.
	for i: int in CENTRES.size() - 1:
		var here: Vector3 = CENTRES[i].lerp(CENTRES[i + 1], 0.5)
		_deck(here + Vector3.DOWN * 0.55, 1.0, 2.1)
	var flags: Bunting = Bunting.new()
	flags.start = CENTRES[0] + Vector3(0, 2.7, -1.03)
	flags.end = CENTRES[-1] + Vector3(0, 2.7, -1.03)
	flags.flag_count = 17
	flags.sag = 0.28
	add_child(flags)
	reset_lights()


func _physics_process(_delta: float) -> void:
	if not player.controls_enabled or not player.is_on_floor():
		return
	for i: int in boards.size():
		var feet: Vector3 = boards[i].to_local(player.global_position)
		if absf(feet.y) < 0.08 and absf(feet.x) < 1.04 and absf(feet.z) < 1.08:
			if not lamps[i].lit:
				_light(i)
			return


func reset_lights() -> void:
	if _celebration != null:
		_celebration.kill()
	for i: int in lamps.size():
		lamps[i].set_lit(false)
		_halos[i].visible = false
		_edges[i].emission_energy_multiplier = 0.0


func _light(index: int) -> void:
	lamps[index].set_lit(true)
	_halos[index].visible = true
	_edges[index].emission_energy_multiplier = 2.0
	for lamp: Lantern in lamps:
		if not lamp.lit:
			return
	# Run the light back along the falls, ending where you stand.
	_celebration = create_tween()
	for i: int in lamps.size():
		var edge: StandardMaterial3D = _edges[(index + 1 + i) % lamps.size()]
		_celebration.tween_property(edge, "emission_energy_multiplier", 7.0, 0.09)
		_celebration.tween_property(edge, "emission_energy_multiplier", 2.0, 0.13)


func _make_stage(at: Vector3) -> void:
	var stage: StaticBody3D = _deck(at, 2.04, 2.16)
	boards.append(stage)
	var rim: StandardMaterial3D = StandardMaterial3D.new()
	rim.albedo_color = Color("ffbf5a")
	rim.emission_enabled = true
	rim.emission = Color("ff992e")
	_edges.append(rim)
	for side: float in [-1.0, 1.0]:
		_beam(stage, Vector3(side * 0.93, 0.01, 0), Vector3(0.12, 0.025, 2.14), rim)
		for z: float in [-0.85, 0.85]:
			_beam(stage, Vector3(side * 0.78, -2.4, z), Vector3(0.17, 4.7, 0.17), _wood)
	_beam(stage, Vector3(0, 1.25, -1.03), Vector3(0.12, 2.95, 0.12), _paint)
	_beam(stage, Vector3(0, 2.7, -1.03), Vector3(0.19, 0.16, 0.19), _gold)
	_beam(stage, Vector3(0, 2.14, -0.88), Vector3(0.1, 0.1, 0.48), _wood)
	var lantern: Lantern = LAMP.instantiate() as Lantern
	lantern.position = Vector3(0, 2.09, -0.69)
	lantern.light_colour = Color("ffb34e")
	lantern.light_range = 4.0
	lantern.light_energy = 3.0
	lantern.casts_shadows = false
	lantern.lit = false
	stage.add_child(lantern)
	lamps.append(lantern)
	var halo: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.8, 1.8)
	quad.material = preload("res://assets/placeholder/materials/lamp_halo.tres")
	halo.mesh = quad
	halo.position.y = -0.62
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern.add_child(halo)
	_halos.append(halo)


func _deck(at: Vector3, width: float, depth: float) -> StaticBody3D:
	var deck: StaticBody3D = StaticBody3D.new()
	deck.position = at
	deck.set_meta(&"step_surface", "wood")
	deck.set_meta(HookAim.NOT_FOR_HOOKS, true)
	add_child(deck)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(width, 0.2, depth)
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	floor_shape.shape = shape
	floor_shape.position.y = -0.1
	deck.add_child(floor_shape)
	for i: int in 6:
		var z: float = (float(i) - 2.5) * depth / 6.0
		_beam(deck, Vector3(0, -0.08, z), Vector3(width, 0.16, depth / 6.0 - 0.018), TIMBER)
	_beam(deck, Vector3(0, -0.19, 0), Vector3(width, 0.12, depth), _paint)
	return deck


func _beam(parent: Node3D, at: Vector3, size: Vector3, surface: Material) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh.material = surface
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
