extends "res://scripts/great_mooring/spaces/space.gd"
## Behind the mill stream's fall: wet steps down to the shutter.

signal left_for_home

const SKY: Shader = preload("res://shaders/great_mooring/sky_hole.gdshader")
const MOUTH: Vector3 = Vector3(-12, 10.4, 35)
const TOP: Vector3 = Vector3(-12, 10.4, 41)
const FOOT: Vector3 = Vector3(-12, 6, 49.4)
## The way the lens faces as you come in: the light on the water and the barred shutter together.
const FIRST_LOOK: Vector3 = Vector3(0.32, 0, 1)
const Guard = preload("res://scripts/great_mooring/shutter_guard.gd")
const GUARD: PackedScene = preload("res://scenes/prototype/great_mooring/shutter_guard.tscn")
## Set once both of them are beaten.
const CLEARED: String = "guards"
## How long after the last one falls the beams let go, in seconds.
const UNBARS: float = 1.5
## A save from before there were guards is through the shutter already.
const PASSED: String = "mill_shutter_disturbed"
## Old brass on the beams, duller than the gold you can hook.
const BRASS: Color = Color("8f6a30")
const SHUTTER: Vector3 = Vector3(-4, 6, 53.6)
const POSTS: Array[Vector3] = [Vector3(-6.0, 6.05, 49.3), Vector3(-1.8, 6.05, 49.3)]
## Where you wake if they beat you, in sight of them and out of theirs.
const WAKES_AT: Vector3 = Vector3(-12, 10.45, 39.4)

## The ones still standing.
var guards: Array[Guard] = []
var _landing: Marker3D
var _bars: Array[Node3D] = []
var _since_rattle: float = 9.0
var _is_barred: bool = false
# The mist where the spring lands. It thins as the lens comes near, so it never hides anybody.
var _spray: MultiMeshInstance3D
var _aside: Marker3D = Marker3D.new()

var _roar: AudioStreamPlayer3D


func build() -> void:
	chill = 0.15
	# Warm like the rock up here, where daylight still comes.
	masonry = Color(1.15, 0.94, 0.78)
	var mouth: Cave = cave("mouth", "n")
	# A broken lip hangs over the water, and two rocks stand in the spray.
	var here: Transform3D = mouth.into.affine_inverse()
	# One brow, sunk into the roof and both walls, with no light over it.
	for i: int in 5:
		mouth.boulder(here * Vector3(-15.0 + i * 1.5, 13.75 - 0.15 * absf(sin(i * 2.3)), 31.2 + 0.12 * sin(i * 4.1)),
				Vector3(1.7, 1.35 + 0.15 * sin(i * 3.7), 1.5), 0.12 * sin(i * 1.7),
				Vector2(0.05, 0.07) * sin(i * 5.3))
	# It comes down the walls on both sides, and one buttress stands further in.
	for side: float in [-1.0, 1.0]:
		mouth.boulder(here * Vector3(-12 + side * 3.35, 12.2, 31.2), Vector3(0.8, 1.7, 1.0), 0.3 * side,
				Vector2(0.1, side * 0.2))
		mouth.boulder(here * Vector3(-12 + side * 3.5, 11.9, 34.3 + side * 0.6), Vector3(0.75, 2.1, 0.9),
				0.5 * side, Vector2(0.08, side * 0.14))
	mouth.boulder(here * Vector3(-14.7, 10.6, 30.9), Vector3(0.8, 0.7, 0.7), 0.5, Vector2(0.2, 0.1))
	mouth.boulder(here * Vector3(-9.2, 10.5, 30.8), Vector3(0.6, 0.45, 0.6), 1.9, Vector2(0.1, -0.2))
	mouth.dim = 0.62
	hew(mouth, 0.85, 0.9)
	ferns([Vector4(-14.7, 10.4, 31.5, 1.5), Vector4(-14.2, 10.4, 32.3, 0.8), Vector4(-14.8, 10.4, 33.0, 0.5),
			Vector4(-9.3, 10.4, 34.6, 1.3), Vector4(-9.5, 10.4, 35.5, 0.6)])
	var rock: Cave = cave("falls", "", true, true, [10.4])
	rock.swept = true
	crag(rock, Vector3(-14.5, 6, 37.5), Vector3(-9.5, 10.4, 41))
	hewn_flight(rock, TOP, FOOT, 5.0)
	_kerb(rock)
	var back: Transform3D = rock.into.affine_inverse()
	rock.walk_ends = (back * Vector3(-7.5, 6, 45)).x
	rock.arch(back * Vector3(-12, 10.4, 37.7), Vector3.RIGHT, 3.0, 2.6)
	# Its feet are cut stone, like the parapet's.
	for side: float in [-1.0, 1.0]:
		pillar(Vector3(-12 + side * 3.24, 10.3, 37.4), 2.8, 1.14, Basis.IDENTITY)
	# The pool's bank, low where the player would look into it.
	for i: int in 13:
		var way: float = TAU * i / 13.0
		var size: float = 0.34 + 0.16 * sin(i * 2.7)
		var low: bool = absf(angle_difference(way, 2.5)) < 0.6
		var bank: Vector3 = Vector3(-0.9 + cos(way) * 3.35, 6.0, 44.5 + sin(way) * 2.05)
		# The kerb that was built round it, sunk and shifted since.
		fallen(bank + Vector3.DOWN * (0.16 if low else 0.05), size * 1.5, -way + PI / 2 + 0.25 * sin(i * 3.3))
	# The spring's spout: a flat stone it runs off, and one each side.
	rock.boulder(back * Vector3(3.2, 11.3, 44.6), Vector3(0.9, 0.3, 0.95), 0.1, Vector2(0.0, 0.08))
	rock.boulder(back * Vector3(3.1, 11.6, 43.5), Vector3(0.8, 0.7, 0.55), 0.5, Vector2(0.2, 0.1))
	rock.boulder(back * Vector3(3.2, 11.5, 45.8), Vector3(0.9, 0.55, 0.6), 2.1, Vector2(-0.1, 0.2))
	# Broken rock round the crack the daylight comes through.
	var crack: Vector3 = back * rock.surface(Vector3(-0.5, 20, 42.6))
	for i: int in 14:
		var way: float = TAU * i / 14.0 + 0.3 * sin(i * 2.9)
		var size: float = 0.34 + 0.16 * sin(i * 3.7)
		rock.boulder(crack + Vector3(cos(way) * (1.42 + 0.22 * sin(i * 5.1)), -0.12 + 0.1 * sin(i * 1.9),
				sin(way) * (1.08 + 0.18 * sin(i * 4.3))), Vector3(size * 1.2, size * 0.8, size), way,
				Vector2(0.3 * sin(i * 2.3), 0.3 * sin(i * 3.1)))
	# The stone the shutter's passage was cut through, standing proud of the wall.
	# By itself, so that it can clear when the camera comes round it.
	rib(Vector3(-4, 6, 51.45), 2.45, 5.6, Basis(Vector3.UP, PI), true)
	courses(Vector3(3.3, 6, 51.3), Vector3(-14.3, 6, 51.3), 4.0, [Vector3(-4, 6, 51.3)], 3.4)
	hew(rock, 0.4, 0.8)
	ferns([Vector4(-9.0, 6, 41.8, 0.6), Vector4(2.4, 6, 43.0, 1.5), Vector4(1.6, 6, 42.2, 0.8), Vector4(-5.6, 6, 43.4, 0.7),
			Vector4(2.8, 6, 48.4, 0.9),
			Vector4(-14.0, 6, 50.6, 1.2), Vector4(-8.6, 6, 50.9, 0.9), Vector4(-7.6, 6, 38.2, 1.2)])
	lining("way_in", Vector3.BACK)
	# What is left of the path from the stair to the shutter, and round to the spring.
	sunken([Vector4(-11.4, 6, 50.4, 0.1), Vector4(-10.1, 6, 50.0, -0.25), Vector4(-8.8, 6, 50.5, 0.3), Vector4(-7.6, 6, 49.7, -0.1),
			Vector4(-6.4, 6, 50.3, 0.2), Vector4(-5.0, 6, 50.6, -0.05), Vector4(-3.7, 6, 50.7, 0.12), Vector4(-4.4, 6, 49.5, -0.35),
			Vector4(-2.9, 6, 49.3, 0.5), Vector4(-6.9, 6, 48.4, 0.7), Vector4(-3.6, 6, 47.7, 0.15), Vector4(-9.6, 6, 48.5, 0.9)])
	# Stone either side of the shutter.
	for side: float in [-1.0, 1.0]:
		mass(Vector3(-4 + side * 1.9, 6, 53.8), Vector3(-4 + side * 2.6, 11.5, 54.2), DARK)
	mass(Vector3(-5.9, 10.3, 53.8), Vector3(-2.1, 11.5, 54.2), DARK)
	_porch()
	_bar()
	_water()
	_spring(rock)
	_light()
	_roar = drone(&"fall", Vector3(-12, 11.6, 31), 0.0, 34.0)


# Boulders along the drop, so nobody walks off the stairs without meaning to.
func _kerb(rock: Cave) -> void:
	var kerb: Vector3 = (TOP + FOOT) * 0.5 + Vector3(2.4, 0.5, 0)
	var slope: Basis = Basis.looking_at((FOOT - TOP).normalized())
	# The lens may pass over it. Stopped by a rail nobody can see, it jumps at their back.
	var rail: StaticBody3D = StaticBody3D.new()
	var length: BoxShape3D = BoxShape3D.new()
	length.size = Vector3(0.24, 0.9, TOP.distance_to(FOOT))
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = length
	rail.add_child(collision)
	rail.transform = Transform3D(slope, kerb)
	add_child(rail)
	(player.camera_rig.get_node(^"Pitch/SpringArm3D") as SpringArm3D).add_excluded_object(rail.get_rid())
	barrier(Vector3(-9.6, 10.85, 39.2), Vector3(0.2, 0.9, 3.5))
	# A parapet of cut stone, stepping down with the stairs, its coping gone in places.
	var side: Basis = Basis(Vector3.UP, PI / 2)
	for i: int in 3:
		var tall: float = [1.0, 0.72, 0.95][i]
		_parapet_stone(Vector3(-9.72, 10.4, 38.2 + i * 1.15), tall, 1.2, side, i != 1)
	for i: int in 7:
		var way: float = (i + 0.5) / 7.0
		var tread: Vector3 = TOP.lerp(FOOT, way) + Vector3(2.66, 0, 0)
		var broken: float = [0.0, 0.0, 0.34, 0.0, 0.42, 0.1, 0.0][i]
		var tall: float = tread.y - FOOT.y + 0.62 - broken
		_parapet_stone(Vector3(tread.x, FOOT.y - 0.05, tread.z), tall, (FOOT.z - TOP.z) / 7.0 + 0.04,
				side, broken < 0.05)
	fallen(Vector3(-8.9, 6.05, 46.0), 0.5, 0.9)
	fallen(Vector3(-8.75, 6.0, 46.9), 0.4, 1.3)
	# Fallen from the roof, out of the way of the walk to the shutter.
	for stone: Vector4 in [Vector4(1.7, 47.6, 0.9, 0.4), Vector4(2.6, 46.6, 1.6, 2.0),
			Vector4(-6.9, 40.3, 0.7, 0.7),
			Vector4(-6.6, 39.4, 1.2, 1.1), Vector4(2.6, 48.7, 1.0, 0.9)]:
		fallen(Vector3(stone.x, 6.0 + stone.z * 0.16, stone.y), stone.z * 0.8, stone.w)
		barrier(Vector3(stone.x, 6.2, stone.y), Vector3(1.5, 0.9, 1.4) * stone.z)
	# What broke smaller lies between them, against the wall.
	heap(Vector3(2.5, 6, 47.7), 2.4, 1.2)
	heap(Vector3(-7.2, 6, 39.7), 1.9, 4.0)


# One length of it, [param tall] from its foot, with a coping stone if it still has one.
func _parapet_stone(foot: Vector3, tall: float, long: float, side: Basis, coped: bool) -> void:
	var middle: Vector3 = foot + Vector3.UP * tall * 0.5
	if not fit(MODEL_WALL, middle, Vector3(long, tall, 0.62), side):
		block(middle, Vector3(long, tall, 0.5), STONE, side)
	if coped:
		var top: Vector3 = foot + Vector3.UP * (tall + 0.06)
		_air_dry(fit(MODEL_SLAB, top, Vector3(0.68, 0.2, long - 0.05), Basis(Vector3.UP, 0.02 * sin(foot.z * 3.0))))


# The shutter's passage is cut stone too: walls, floor and all.
func _porch() -> void:
	for side: float in [-1.0, 1.0]:
		var turn: Basis = Basis(Vector3.UP, -side * PI / 2)
		for i: int in 2:
			var middle: Vector3 = Vector3(-4 + side * 2.56, 8.6, 52.55 if i == 0 else 54.9)
			fit(MODEL_WALL, middle, Vector3(2.5 if i == 0 else 1.5, 5.4, 0.34), turn * Basis(Vector3.BACK, PI * i))
	paving(Vector3(-6.4, 6, 51.6), Vector3(-1.6, 6, 53.4))
	paving(Vector3(-6.4, 6, 54.5), Vector3(-1.6, 6, 55.6))


# The mill stream's own fall, from behind.
func _water() -> void:
	barrier(Vector3(-12, 12, 29.8), Vector3(6, 4, 0.3))
	var fall: Waterfall = Waterfall.new()
	add_child(fall)
	fall.build([Vector2(-12, 30.5), Vector2(-12, 30.1), Vector2(-12, 29.6)], 14.2, 4.6, 3.3, 7)
	# A nearer, narrower sheet, so that the water has some depth to it.
	var near: Waterfall = Waterfall.new()
	add_child(near)
	near.build([Vector2(-12.7, 30.95), Vector2(-12.7, 30.6), Vector2(-12.7, 30.2)], 14.0, 4.4, 1.5, 23)


# The stream finds its way in: a thread of it down the far wall into a pool, under a
# crack in the roof. The first thing you see from the top of the stair.
func _spring(rock: Cave) -> void:
	var fall: Waterfall = Waterfall.new()
	add_child(fall)
	fall.build([Vector2(2.7, 44.6), Vector2(1.9, 44.6), Vector2(1.1, 44.6)], 11.2, 5.2, 0.7, 11)
	puddle(Vector3(-0.9, 6.1, 44.5), Vector2(4.4, 2.8), Vector2(2.0, 0.1), 0.85)
	_spray = fall.get_node_or_null(^"Mist") as MultiMeshInstance3D
	_aside.position = Vector3(-1.1, 7.9, 51.6)
	add_child(_aside)
	drone(&"channel", Vector3(1, 6.4, 44.6), -12.0, 14.0)
	var crack: Vector3 = rock.into.affine_inverse() * Vector3(-0.5, 20, 42.6)
	var roof: Vector3 = rock.surface(rock.into * crack) + Vector3.DOWN * 0.3
	var sky: ShaderMaterial = ShaderMaterial.new()
	sky.shader = SKY
	sky.set_shader_parameter(&"noise", (Finish.surface(BOARD) as ShaderMaterial).get_shader_parameter(&"brush"))
	sky.set_shader_parameter(&"core", Color("dff2ff"))
	sky.set_shader_parameter(&"energy", 0.7)
	sky.set_shader_parameter(&"rim", Color("8fb6dc"))
	sky.set_shader_parameter(&"lip", Color("2b3650"))
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.6, 1.9)
	quad.material = sky
	var hole: MeshInstance3D = MeshInstance3D.new()
	hole.mesh = quad
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), roof)
	add_child(hole)
	# Day on the broken edge of it, and what grows there.
	lamp(roof + Vector3.DOWN * 0.75, Color("bcdcec"), 2.6, 1.8)
	for hang: Vector3 in [Vector3(-1.1, -0.05, 0.5), Vector3(0.9, -0.05, 0.6), Vector3(0.2, -0.05, -0.9)]:
		moss(roof + hang, 0.5, 0.8 + 0.3 * hang.x)
	var foot: Vector3 = Vector3(-1.4, 6, 44.8)
	_roof_light(roof + Vector3.UP * 0.3, foot, 0.5)
	var ray: SpotLight3D = SpotLight3D.new()
	add_child(ray)
	ray.look_at_from_position(roof, foot, Vector3.BACK)
	ray.light_color = Color("bfe6f0")
	ray.light_energy = 9.0
	ray.spot_range = 11.0
	ray.spot_angle = 26.0


func _light() -> void:
	var sun: SpotLight3D = SpotLight3D.new()
	add_child(sun)
	sun.look_at_from_position(Vector3(-13.5, 14.8, 25.5), Vector3(-11, 10.0, 41), Vector3.UP)
	sun.light_color = Color("ffe9c4")
	sun.light_energy = 15.0
	sun.spot_range = 30.0
	sun.spot_angle = 24.0
	sun.light_volumetric_fog_energy = 2.5
	sun.shadow_enabled = true
	lamp(Vector3(-12, 12.0, 31.6), Color("bfe9f2"), 9, 0.8)
	# Thrown back up off the water, under the brow.
	lamp(Vector3(-12, 11.3, 33.0), Color("8fc4d6"), 4.5, 0.8)
	# The evening through it, on the floor and the near rocks.
	lamp(Vector3(-12, 11.5, 34.6), Color("ffbe82"), 5.5, 1.5)
	lamp(Vector3(-4, 10.0, 43), Color("4f74b8"), 16, 2.2)
	# On the jambs, clear of the shutter as it goes up.
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = Vector3(-4 + side * 2.9, 8.5, 50.8)
		_lamp(at, 9)
		block(at + Vector3(0, 0.62, 0.4), Vector3(0.09, 0.09, 1.0), IRON)
		block(at + Vector3(0, 0.52, 0), Vector3(0.04, 0.2, 0.04), IRON)


func restore() -> void:
	if done(CLEARED) or done(PASSED):
		for i: int in 2:
			_bars[i].rotation.z = _hangs(i)
		return
	_is_barred = true
	for at: Vector3 in POSTS:
		var guard: Guard = GUARD.instantiate() as Guard
		guard.position = at
		# Looking at the foot of the stair.
		guard.rotation.y = PI / 2
		add_child(guard)
		guard.died.connect(_on_guard_beaten.bind(guard))
		guards.append(guard)
	for i: int in guards.size():
		guards[i].fellows = guards
		guards[i].offset(i * 3.6)
	_landing = Marker3D.new()
	_landing.position = WAKES_AT
	add_child(_landing)
	_landing.add_to_group(Duellist.LANDING_GROUP)
	(player.get_node(^"Duellist") as Duellist).defeated.connect(_on_beaten)


## Whether either of them still stands in the way.
func is_guarded() -> bool:
	return not guards.is_empty()


## Whether the beams are still across it, which they are for a moment after the fight.
func is_barred() -> bool:
	return _is_barred


func is_fighting() -> bool:
	return guards.any(func(guard: Guard) -> bool: return guard.is_after_you())


## The shutter can be tried before they are beaten. It rattles, and they come.
func try_shutter() -> void:
	if is_fighting():
		# Whoever makes a run for it finds out why not.
		if near(SHUTTER, 1.5) and _since_rattle > 3.0:
			_rattle()
		return
	if not use(SHUTTER, "Try door", 1.96):
		return
	_rattle()
	for guard: Guard in guards:
		guard.rouse()


# Two iron-shod beams that meet across the shutter, seen from the top of the stair. Each
# turns on a pin at its own jamb, and hangs beside it once it is down.
func _bar() -> void:
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var beam: Node3D = Node3D.new()
		beam.position = SHUTTER + Vector3(side * 2.02, 2.15, 0.05 + 0.03 * i)
		add_child(beam)
		_bars.append(beam)
		piece(Vector3(2.1, 0.44, 0.14), DARK.darkened(0.45), Vector3(-side * 0.98, 0, 0), beam)
		for edge: float in [-0.21, 0.21]:
			piece(Vector3(2.1, 0.05, 0.18), IRON, Vector3(-side * 0.98, edge, 0), beam)
		for at: float in [0.08, 0.72, 1.36]:
			drum(Vector3(-side * at, 0, -0.08), 0.08, 0.05, IRON, Vector3.BACK, beam)
			drum(Vector3(-side * at, 0, -0.1), 0.045, 0.06, BRASS, Vector3.BACK, beam)
		# The front beam carries the clasp that holds them both.
		if ResourceLoader.exists(MODEL_CLASP):
			if i == 1:
				fit(MODEL_CLASP, Vector3(-side * 2.02, 0, -0.19), Vector3(0.92, 0.92, 0.2),
						Basis(Vector3.UP, PI), beam)
			continue
		# Half of the clasp each, so that together they are one round boss.
		var face: float = -0.07 - 0.1 * i
		drum(Vector3(-side * 2.02, 0, face), 0.34 - 0.13 * i, 0.07, IRON, Vector3.BACK, beam)
		drum(Vector3(-side * 2.02, 0, face - 0.03), 0.28 - 0.13 * i, 0.07, BRASS, Vector3.BACK, beam)


func _hangs(which: int) -> float:
	return -PI / 2 if which == 0 else PI / 2


func _rattle() -> void:
	_since_rattle = 0.0
	knock(preload("res://assets/audio/combat/impactMetal_heavy_003.ogg"), SHUTTER + Vector3.UP, 0.0, 0.8)
	for i: int in 2:
		var jolt: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		for turn: float in [0.08, -0.05, 0.03, 0.0]:
			jolt.tween_property(_bars[i], "rotation:z", turn * (1 if i == 0 else -1), 0.06)


# One after the other: they let go, swing down and knock against the stone.
func _unbar() -> void:
	create_tween().tween_callback(func() -> void: _is_barred = false).set_delay(1.2)
	for i: int in 2:
		var fall: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		fall.tween_interval(0.45 + 0.28 * i)
		fall.tween_callback(func() -> void:
			knock(preload("res://assets/audio/combat/impactMetal_heavy_001.ogg"),
					SHUTTER + Vector3.UP * 2.1, 2.0, 0.9 + 0.1 * i))
		fall.tween_property(_bars[i], "rotation:z", _hangs(i), 0.34) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_callback(func() -> void:
			knock(preload("res://assets/audio/ship/door_knock_2.ogg"), SHUTTER + Vector3.UP, 5.0, 0.6 - 0.05 * i))
		fall.tween_property(_bars[i], "rotation:z", _hangs(i) * 0.9, 0.16) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fall.tween_property(_bars[i], "rotation:z", _hangs(i), 0.18) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _on_guard_beaten(guard: Guard) -> void:
	guards.erase(guard)
	if is_guarded():
		return
	# From here on a lost fight has nothing to do with this stair.
	_landing.remove_from_group(Duellist.LANDING_GROUP)
	mark(CLEARED)
	get_tree().create_timer(UNBARS, false, true).timeout.connect(_unbar)
	# Seen as soon as the last one is falling to sand, before anybody can run into the lens.
	get_tree().create_timer(0.6, false, true).timeout.connect(func() -> void:
		# Behind them as the view comes back, whichever way the fight left them.
		player.camera_rig.look_along(Vector3.BACK)
		if look.at_work(player, Vector3(-6.1, 7.9, 47.2), SHUTTER + Vector3.UP * 1.7, 0.6 + UNBARS):
			# A press still going from the fight mustn't end it before both beams are down.
			look.keep(1.9)
			_lantern_aside(0.6 + UNBARS))


# The lantern waits at the side of the door, and not in front of what it has come to see.
func _lantern_aside(seconds: float) -> void:
	var spirit: LanternSpirit = player.get_node_or_null(^"LanternSpirit") as LanternSpirit
	if spirit == null:
		return
	spirit.hold_at(_aside, true)
	get_tree().create_timer(seconds, false, true).timeout.connect(spirit.let_go)


# Whoever is left goes back to the shutter. One that was beaten stays beaten.
func _on_beaten() -> void:
	if not is_guarded():
		return
	for guard: Guard in guards:
		guard.go_home()
	player.face_towards(FOOT)
	player.camera_rig.look_along(FIRST_LOOK)
	companion.appear(Vector3.BACK)


func _clear_the_mist() -> void:
	var lens: Camera3D = get_viewport().get_camera_3d()
	var mist: ShaderMaterial = _spray.material_override as ShaderMaterial if _spray != null else null
	if lens == null or mist == null:
		return
	var off: float = lens.global_position.distance_to(to_global(Vector3(1.1, 6.6, 44.6)))
	mist.set_shader_parameter(&"mist", lerpf(0.02, 0.1, smoothstep(3.0, 7.5, off)))


func tick(delta: float) -> void:
	_since_rattle += delta
	_clear_the_mist()
	# On the way home the open air is heard from the shutter.
	if done("chain"):
		_roar.max_distance = 80.0
		_roar.unit_size = 16.0
	if done("chain") and here().z < 32.2:
		left_for_home.emit()
