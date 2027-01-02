extends "res://scripts/great_mooring/spaces/space.gd"
## Behind the Maw's teeth: a well, brim full, with a round stone afloat in it. Step on, and what
## lies under the hill drinks the well dry, and lets you down to it (#1180). The fight itself is
## [Gullet], over a [GulletArena], the same two as in their own trial scene.
##
## This space stands on the cistern's floor, so the top of the well is [constant TOP] up.

const TOP: float = 41.0
## Where the well is, in this space's own metres.
const WELL: Vector3 = Vector3(0, 0, 37.5)
const WIDE: float = 2.75
const FLOATS: float = 2.38
const DEEP_STONE: float = 0.5
## The ride, at its quickest, in metres a second, and how long it takes to get there.
const PACE: float = 5.0
const GATHERS: float = 1.8
## How long you stand on it before it goes.
const SETTLES: float = 0.45
## Past here it wakes: inside the gate.
const WAKES: float = 8.5
## Where a save puts you, and the way you face.
const FOOT: Vector3 = Vector3(0, 0, 13.5)
const XP_SOURCE: StringName = &"gullet"
const SIDES: int = 16
const TORN: Array[String] = ["gullet_left", "gullet_right"]

var arena: GulletArena
var gullet: Gullet
var _stone: AnimatableBody3D
var _water: MeshInstance3D
var _foam: GPUParticles3D
var _runs: AudioStreamPlayer3D
var _height: float = TOP
var _goal: float = TOP
var _speed: float = 0.0
var _stood: float = 0.0
# Just ridden, so it doesn't set off again until they have been off it.
var _is_fresh: bool = false
var _shared: ShaderMaterial


func build() -> void:
	chill = 1.0
	follow = false
	GulletLook.water = global_position.y + GulletArena.WATER
	hew(cave("swallow", "", false, true), 0.25, 0.9)
	_ledge()
	_walls()
	_build_stone()
	lamp(WELL + Vector3(3.4, TOP + 2.6, -2.6), Color("ffb76e"), 7.0, 1.5)
	lamp(WELL + Vector3(-1.5, TOP + 3.0, 1.5), Color("5fb7c9"), 7.5, 1.3)
	lamp(WELL + Vector3(0, 3.6, -1.5), Color("5fb7c9"), 8.0, 1.2)
	arena = GulletArena.new()
	arena.name = "Arena"
	add_child(arena)
	gullet = Gullet.new()
	gullet.name = "Gullet"
	gullet.player = player
	gullet.launcher = launcher
	gullet.arena = arena
	add_child(gullet)
	gullet.plate_lost.connect(func(which: int) -> void: mark(TORN[which]))
	gullet.won.connect(_on_beaten)
	gullet.beaten.connect(_on_beaten)


func restore() -> void:
	if done("nest"):
		gullet.be_gone()
	elif _gone().has(true):
		gullet.take_up(1, _gone())


func _gone() -> Array[bool]:
	return [done(TORN[0]), done(TORN[1])]


## Whether they are, or were when they saved, at the bottom with it.
func is_met() -> bool:
	return done("gullet_met")


## The stone waits at the foot of the well, for somebody whose save is down there.
func wait_below() -> void:
	_height = 0.0
	_goal = 0.0
	_lay_stone()


func is_hushed() -> bool:
	return gullet.is_hushed()


func is_fighting() -> bool:
	return gullet.is_on()


func is_riding() -> bool:
	return not is_equal_approx(_height, _goal)


## How far under the hill they are, 0 at the top of the well and 1 at the bottom.
func depth() -> float:
	return clampf(inverse_lerp(TOP - 3.0, TOP * 0.45, here().y), 0.0, 1.0)


func run(delta: float) -> void:
	_offer_ride(delta)
	_ride(delta)


func tick(_delta: float) -> void:
	if gullet.step != Gullet.Step.ASLEEP or here().y > 4.0 or here().z > WAKES:
		return
	gullet.is_first_look = not is_met()
	mark("gullet_met")
	var gone: Array[bool] = _gone()
	if gone.has(true):
		gullet.take_up(1 + gone.count(true), gone, 1.2)
	else:
		gullet.begin()


func _offer_ride(delta: float) -> void:
	if is_riding() or is_fighting():
		return
	var at: Vector3 = here()
	var off: float = Vector2(at.x - WELL.x, at.z - WELL.z).length()
	var is_aboard: bool = off < FLOATS - 0.35 and absf(at.y - _height) < 0.5 and player.is_on_floor()
	if is_aboard and not _is_fresh:
		_stood += delta
		if _stood >= SETTLES:
			_set_off(0.0 if _height > TOP * 0.5 else TOP)
		return
	_stood = 0.0
	if off > FLOATS + 0.3:
		_is_fresh = false
		# It is always at the end they are at.
		if at.y > TOP - 6.0 and _height < 1.0:
			_set_off(TOP)
		elif at.y < 6.0 and _height > 1.0:
			_set_off(0.0)


func _set_off(goal: float) -> void:
	_goal = goal
	_stood = 0.0
	_is_fresh = true
	_foam.emitting = true
	say(&"gullet_drinks_warn", WELL + Vector3.UP * _height, -9.0, 0.7 if goal == 0.0 else 0.95)
	_runs.play()


func _ride(delta: float) -> void:
	if not is_riding():
		return
	# Quicker and quicker, and it eases up as it comes to the end.
	var left: float = absf(_goal - _height)
	var eases: float = sqrt(2.0 * PACE / GATHERS * left) + 0.05
	_speed = minf(move_toward(_speed, PACE, PACE / GATHERS * delta), eases)
	_height = move_toward(_height, _goal, _speed * delta)
	_lay_stone()
	_runs.volume_db = lerpf(-30.0, -11.0, _speed / PACE)
	if is_riding():
		return
	_speed = 0.0
	_foam.emitting = false
	_runs.stop()
	say(&"stone_plate", _stone.position, -3.0, 0.7)
	player.camera_rig.shake(0.03, Vector3.DOWN)


func _lay_stone() -> void:
	_stone.position = WELL + Vector3.UP * _height
	_water.position = WELL + Vector3.UP * (_height - 0.16)
	_foam.position = _water.position


func _on_beaten(quality: float) -> void:
	if done("nest"):
		return
	Game.crafts.grant(Crafts.COMBAT, XP_SOURCE, quality, player.global_position + Vector3.UP)
	mark("nest")


# The floor round the well, with a round hole in it.
func _ledge() -> void:
	var size: Vector2 = half("swallow") + Vector2(0.3, 0.3)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = 48
	for i: int in count:
		var a: Vector2 = Vector2.from_angle(TAU * i / count)
		var b: Vector2 = Vector2.from_angle(TAU * (i + 1) / count)
		var far_a: Vector2 = a * minf(size.x / maxf(absf(a.x), 0.001), size.y / maxf(absf(a.y), 0.001))
		var far_b: Vector2 = b * minf(size.x / maxf(absf(b.x), 0.001), size.y / maxf(absf(b.y), 0.001))
		for at: Vector2 in [a * WIDE, far_a, far_b, a * WIDE, far_b, b * WIDE]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(at.x, 0, at.y))
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = tool.commit()
	view.material_override = _basalt()
	view.position = WELL + Vector3.UP * TOP
	add_child(view)
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta(&"step_surface", "stone")
	var shape: CollisionShape3D = CollisionShape3D.new()
	var skin: ConcavePolygonShape3D = view.mesh.create_trimesh_shape()
	skin.backface_collision = true
	shape.shape = skin
	body.add_child(shape)
	body.position = view.position
	add_child(body)


func _walls() -> void:
	var side: float = 2.0 * (WIDE + 0.5) * tan(PI / SIDES) + 0.03
	for i: int in SIDES:
		var turn: float = TAU * i / SIDES
		var faces_in: bool = absf(angle_difference(turn, PI)) < 0.85
		var low: float = 4.6 if faces_in else -1.0
		var axes: Basis = Basis(Vector3.UP, turn)
		var out: Vector3 = axes.z * (WIDE + 0.25)
		var tall: Vector3 = Vector3(side, TOP - 0.02 - low, 0.5)
		barrier(WELL + out + Vector3.UP * (low + TOP - 0.02) * 0.5, tall, axes)
		# What you see through the joints is further back than what you lean on.
		_stonework(WELL + out + axes.z * 0.3 + Vector3.UP * (low + TOP - 0.02) * 0.5, tall + Vector3.RIGHT * 0.2, axes, false)
	_line_it()
	_stonework(WELL + Vector3.DOWN * 1.1, Vector3(7, 1.0, 7), Basis.IDENTITY)
	# From the foot of it to the causeway.
	_stonework(Vector3(0, -0.5, 34.05), Vector3(5.2, 1.0, 2.3), Basis.IDENTITY)
	for way: float in [-1.0, 1.0]:
		barrier(Vector3(way * 2.75, 2.2, 34.2), Vector3(0.6, 5.4, 3.6))
		_stonework(Vector3(way * 2.95, 2.2, 34.2), Vector3(0.6, 5.4, 3.6), Basis.IDENTITY, false)
	barrier(Vector3(0, 5.0, 34.2), Vector3(6.1, 0.8, 3.6))
	_stonework(Vector3(0, 5.2, 34.2), Vector3(6.1, 0.8, 3.6), Basis.IDENTITY, false)


# Cut blocks, with a ledge every six metres so that you can see how fast you are going, and a cold
# light at every other one for it to pass through.
func _line_it() -> void:
	var kit: Node = (load(GulletArena.CISTERN) as PackedScene).instantiate()
	var lining: Mesh = (kit.get_node(^"Well") as MeshInstance3D).mesh
	var foot: Mesh = (kit.get_node(^"WellFoot") as MeshInstance3D).mesh
	kit.free()
	for k: int in 7:
		var ring: MeshInstance3D = MeshInstance3D.new()
		ring.mesh = foot if k == 0 else lining
		ring.material_override = _basalt()
		ring.position = WELL + Vector3.UP * (TOP - 0.03 - 6.0 * (7 - k) if k > 0 else 0.0)
		ring.rotation.y = k * 1.1 if k > 0 else 0.0
		add_child(ring)
		if k in [2, 4, 6]:
			var way: Vector3 = Vector3(1.9, 0, 0).rotated(Vector3.UP, k * 1.9)
			lamp(ring.position + way + Vector3.UP * 4.4, Color("5fb7c9"), 7.5, 1.7)


func _stonework(at: Vector3, size: Vector3, axes: Basis, is_solid: bool = true) -> void:
	var view: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	view.mesh = box
	view.transform = Transform3D(axes, at)
	view.material_override = _basalt()
	add_child(view)
	if is_solid:
		barrier(at, size, axes)


func _basalt() -> ShaderMaterial:
	if _shared == null:
		_shared = GulletLook.stone()
		_shared.set_shader_parameter(&"wet", 0.35)
		_shared.set_shader_parameter(&"rust", Color("3a2f24"))
		_shared.set_shader_parameter(&"veins", 0.6)
	return _shared


func _build_stone() -> void:
	_stone = AnimatableBody3D.new()
	_stone.name = "Afloat"
	# The space is switched off while nobody is near. A moving body taken out of the physics then comes
	# back in the wrong place, and whoever steps on it drops down the well.
	_stone.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	_stone.set_meta(&"step_surface", "stone")
	var shape: CollisionShape3D = CollisionShape3D.new()
	var disc: CylinderShape3D = CylinderShape3D.new()
	disc.radius = FLOATS
	disc.height = DEEP_STONE
	shape.shape = disc
	shape.position.y = -DEEP_STONE * 0.5
	_stone.add_child(shape)
	# Its grain is its own, or it would slide over it as it goes down.
	var look: ShaderMaterial = GulletLook.stone(null, true)
	look.set_shader_parameter(&"water_level", -99.0)
	look.set_shader_parameter(&"wet", 0.5)
	for ring: Vector2 in [Vector2(FLOATS, 0.0), Vector2(1.55, 0.05), Vector2(0.75, 0.09)]:
		var slab: CylinderMesh = CylinderMesh.new()
		slab.top_radius = ring.x - 0.05
		slab.bottom_radius = ring.x
		slab.height = DEEP_STONE
		slab.radial_segments = 40
		slab.add_uv2 = true
		var view: MeshInstance3D = MeshInstance3D.new()
		view.mesh = slab
		view.material_override = look
		view.position.y = -DEEP_STONE * 0.5 + ring.y * 0.35
		_stone.add_child(view)
	add_child(_stone)
	_water = MeshInstance3D.new()
	var sheet: CylinderMesh = CylinderMesh.new()
	sheet.top_radius = WIDE + 0.05
	sheet.bottom_radius = WIDE + 0.05
	sheet.height = 0.02
	_water.mesh = sheet
	var wet: StandardMaterial3D = StandardMaterial3D.new()
	wet.albedo_color = Color(0.012, 0.045, 0.06)
	wet.roughness = 0.06
	wet.metallic_specular = 0.7
	_water.material_override = wet
	add_child(_water)
	_foam = GulletLook.spume(40, 0.9, Vector3(WIDE, 0.05, WIDE) * 0.75, Vector2(0.3, 1.1), 2.0,
			Vector2(0.5, 1.2), Color(0.55, 0.72, 0.78, 0.22), 0.6)
	_foam.emitting = false
	add_child(_foam)
	_runs = drone(&"gullet_drinks", Vector3.ZERO, -30.0, 60.0, _stone)
	_runs.stop()
	_lay_stone()
