extends "res://scripts/first_voyage/bay_joinery.gd"
## The green hive faces the twins' path. One flight goes to flowers in the meadow,
## the other traces a route to smoke fuel outside the defensive swarm.
const Planting = preload("res://scripts/first_voyage/bay_planting.gd")
const GREEN := "res://assets/third_party/tripo/beehive/beehive_green.glb"
const YELLOW := "res://assets/third_party/tripo/beehive/beehive_yellow.glb"
const HEATH := "res://assets/third_party/meshy/heather/model/model.glb"
const BUNCH := preload("res://scenes/prototype/props/heather_bundle.tscn")
const HUM := preload("res://assets/audio/life/bees.wav")
const MEADOW := Vector2(-73, 44)

var patch: Vector3
var flowers: Vector3
var swarm := BeeSwarm.new()
var _ground: Terrain3D
var _jar: Node3D


func plant(ground: Terrain3D, hero: Player3D, camp: Vector3) -> void:
	_ground = ground
	rotation.y = PI
	global_position = Vector3(MEADOW.x, GroundSnap.height_at(ground, MEADOW.x, MEADOW.y), MEADOW.y)
	for i: int in [-1, 0, 1]:
		var at := _foot(Vector3(i * 1.16, 0, absf(i) * 0.2))
		var tint := Color("ffedd7") if i != 0 else Color("d4f1cd")
		var turn := PI * 0.5 + i * 0.12
		at.y -= 0.08
		var hive := art(GREEN if i == 0 else YELLOW, at, Vector3(0.96, 1.15, 0.95), turn, tint)
		if hive.model == null:
			box(at + Vector3.UP * 0.5, Vector3(0.8, 1, 0.8), oak)
		solid(at + Vector3.UP * 0.55, Vector3(0.94, 1.1, 0.9))
	_grow()
	patch = to_global(_foot(to_local(camp + Vector3(2.85, 0, 0.48))))
	flowers = to_global(_foot(Vector3(-2.75, 0, -8.8)))
	_heather(to_local(patch))
	_heather(to_local(flowers))
	_flight(Vector3(0, 0.68, -0.5), to_local(flowers) + Vector3.UP * 0.72, true)
	_flight(Vector3(1.16, 0.7, -0.3), _foot(Vector3(4.8, 0, -3.8)) + Vector3.UP, false)
	_bees(hero)


func _foot(at: Vector3) -> Vector3:
	var point := to_global(at)
	at.y = GroundSnap.height_at(_ground, point.x, point.z) - global_position.y
	return at


func _grow() -> void:
	var clearing := GrassClearing.new()
	clearing.position.z = -0.68
	clearing.half_extents = Vector2(1.67, 1.24)
	clearing.margin = 0.97
	add_child(clearing)
	var garden := get_parent().find_child("BayPlanting", true, false) as Planting
	if garden != null:
		var base := _foot(Vector3(-3.38, 0, -1.16))
		var tree := art(Planting.OAK_WOOD, base - Vector3.UP * 0.38,
				Vector3(5.9, 6.2, 5.6), 0.74, Color("dfecda"))
		if tree.model != null:
			# The oak's roots sit off centre. Keep the trunk and its collision together.
			for spot: Vector3 in garden._foot_of(tree, 0.03):
				tree.position -= (tree.basis * spot).slide(Vector3.UP) / 8.0
			garden._leaf(tree, Planting.LEAF_GLOW, 0.68, 0.58)
			solid(base + Vector3.UP * 1.2, Vector3(0.52, 2.4, 0.52))
	for i: int in 52:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var at := _foot(Vector3(side * (2.4 + 0.62 * sin(i * 1.57)), 0, sin(i * 0.84) * 1.62))
		if i > 39:
			at = _foot(Vector3(-3.3 + 1.1 * cos(i * 1.7), 0, -5.3 + sin(i * 1.39) * 2.1))
		elif i > 29:
			at = _foot(Vector3(2.4 + 1.2 * sin(i * 1.6), 0, 2.6 + cos(i * 1.64)))
		elif i > 21:
			at = _foot(Vector3(4.75 + sin(i * 1.31), 0, -3.8 + cos(i * 1.3)))
		var flora: String = [Planting.COW_PARSLEY, Planting.FOXGLOVE, Planting.FERN_BANK][i % 3]
		var shape := Vector3(0.64, 0.81 + 0.28 * cos(i), 0.64)
		if i % 3 == 2:
			shape = Vector3(1.65, 0.57, 1.34)
		art(flora, at - Vector3.UP * 0.07, shape, i * 1.4)


func _heather(at: Vector3) -> void:
	for i: int in [-1, 0, 1]:
		var stem := _foot(at + Vector3(0.54 * i, 0, 0.24 * i * i))
		var growth := art(HEATH, stem, Vector3(0.91, 0.82 + i * 0.14, 0.73), i * 2.7)
		if growth.model == null:
			var sprig := BUNCH.instantiate() as Node3D
			sprig.position = stem
			sprig.scale = Vector3.ONE * 2.0
			add_child(sprig)
		var fern := _foot(stem + Vector3(-0.2, 0, 0.31))
		art(Planting.FERN_BANK, fern, Vector3(1.08, 0.42, 0.81), i * 0.58)


func _flight(start: Vector3, end: Vector3, green: bool) -> void:
	var path := BeeLine.new()
	path.hive = &"green" if green else &"yellow"
	path.flying = 16 if green else 10
	path.foraging = 6
	path.seed_value = 182 if green else 723
	path.bee_size = 0.123
	path.bustle = 0.85
	path.pollen = Color("ebb666") if green else Color("d6a1c7")
	path.curve = Curve3D.new()
	var lift := Vector3.UP * 0.84
	path.curve.add_point(start, Vector3.ZERO, lift + Vector3.FORWARD * 1.42)
	path.curve.add_point(end, lift + Vector3.LEFT * signf(end.x))
	add_child(path)


func _bees(hero: Player3D) -> void:
	# Wax is kept in a jar, matching the overhead discovery and the journal.
	var ledge := Vector3(-0.22, 0.37, -0.56)
	box(ledge, Vector3(0.54, 0.045, 0.36), bark)
	_jar = ItemModel.build(ItemInstance.new(preload("res://data/items/wax.tres")))
	_jar.position = ledge + Vector3.UP * 0.027
	add_child(_jar)
	var hum := AudioStreamPlayer3D.new()
	hum.stream = HUM
	hum.autoplay = true
	hum.volume_db = -11
	hum.unit_size = 2
	hum.max_distance = 18
	hum.bus = &"Ambience"
	hum.position = Vector3.UP
	add_child(hum)
	swarm.hum = hum
	swarm.position = Vector3(0, 0.71, -0.52)
	swarm.spread = Vector3(1.32, 0.38, 0.62)
	swarm.count = 53
	swarm.bee_size = 0.126
	swarm.player = hero
	swarm.warning_seconds = 2.2
	swarm.sting_seconds = 1.7
	swarm.appetite = preload("res://data/appetites/bees.tres")
	add_child(swarm)


func set_picked(picked: bool) -> void:
	_jar.visible = not picked
	swarm.guards = not picked
	swarm.settle()
