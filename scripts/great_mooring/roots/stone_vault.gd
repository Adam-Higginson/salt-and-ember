extends "res://scripts/great_mooring/spaces/space.gd"
## Off the foot of the black stair: a stone too heavy to shift, in grooves that lead round
## a stub of wall to a sun plate. Hang from a ring by one hook and the other drags it.
## Its weight on the plate lifts the bars across the way to the nest.

const Nest = preload("res://scripts/great_mooring/roots/guardians_nest.gd")
const WIDE: float = 2.0
## At the back, out in the room, across the end of the wall, and home on the plate.
const STOPS: Array[Vector3] = [Vector3(0, 1, -4.6), Vector3(0, 1, 1.2), Vector3(3.4, 1, 1.2),
		Vector3(3.4, 1, -3.4)]
const HOME: int = 3
## One in line with the end of each groove, and which way it faces.
const HOOKS: Array[Vector3] = [Vector3(0, 3.5, 6.45), Vector3(6.45, 3.5, 1.2),
		Vector3(3.4, 3.5, -6.45)]
const FACES: Array[Vector3] = [Vector3.FORWARD, Vector3.LEFT, Vector3.BACK]
const WAY_IN: Vector3 = Vector3(-7, 0, 3.7)
## The low wall between where it starts and where it belongs, by two corners. The plate shows
## over it.
const STUB: Array[Vector3] = [Vector3(1.32, 0, -7.0), Vector3(2.08, 0.82, -2.0)]
const SINKS: float = 0.09
## From a ring, how far along towards the stone and how far to one side it is watched from.
const WATCHED: Vector2 = Vector2(1.7, 3.9)
## To which side, for each ring.
const SIDES: Array[float] = [1.0, 1.0, 1.0]
## Half the width of the channel it runs in.
const RUT: float = 0.72
## Its floor, ground to dust by the stone.
const WORN: Color = Color("6a5c5c")
## How far it gives to somebody who pulls it from the floor, before they do.
const GIVES: float = 0.13
## How the camera tips to see the floor from up on a ring.
const DOWN: float = -0.42
## What you see from the door, and from where, in this space's own metres.
const FIRST_LOOK: Array[Vector3] = [Vector3(-5.2, 4.4, 5.4), Vector3(1.5, 0.2, -0.8)]

## Where the bars are.
var nest: Nest
var stone: HeavyBlock = HeavyBlock.new()
## Whether you have been shown the room.
var has_looked: bool = false
var _view: Node3D = Node3D.new()
var _plate: MeshInstance3D
var _glow: OmniLight3D
var _drag: AudioStreamPlayer3D
var _dust: CPUParticles3D
# The bars wait until whoever moved the stone is down and can see them go.
var _owes_look: bool = false
var _straining: float = 0.0
# How far down it lies, once it is home.
var _rests: Vector3 = Vector3.ZERO
# A breath between the stone going home and the bars.
var _quiet: float = 0.0
var _watch: Camera3D = Camera3D.new()
var _watched: Vector3 = Vector3.ZERO


func build() -> void:
	chill = 0.75
	var rock: Cave = cave("vault", "", true, true)
	rock.square = 6.5
	rock.dim = 0.8
	for door: Array in rock.doors:
		var middle: Vector3 = door[0]
		var wide: float = door[2]
		var tall: float = door[3]
		_portal(rock.into * middle, wide, tall)
	hew(rock, 0.15, 0.45)
	_flags()
	_grooves()
	_low_wall()
	_masonry(rock)
	_old_works()
	_leak()
	rubble(Vector3(-5.6, 0, -5.9), 2.4, 0.6)
	_plate = plate(STOPS[HOME] * Vector3(1, 0, 1))
	_glow = lamp(STOPS[HOME] * Vector3(1, 0, 1) + Vector3.UP * 1.5, Color("ffc979"), 5.5, 1.8)
	for i: int in 3:
		var hook: GoldRing = GoldRing.make(HOOKS[i], HOOKS[i] * Vector3(1, 0, 1) + FACES[i], FACES[i],
				4.0, true)
		hook.hangs = true
		add_child(hook)
		# You hang with your back to it, so the camera can come right up against it.
		for part: Node in hook.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).visibility_range_begin = 1.3
	_lamp(Vector3(-6.1, 2.4, 0.6), 6, 0.8)
	_lamp(Vector3(6.1, 2.4, 4.4), 6, 0.7)
	# Cold on the walls, so that what is warm is what matters.
	for at: Vector3 in [Vector3(-4.6, 4.6, -4.4), Vector3(4.6, 4.8, 4.0), Vector3(4.8, 4.6, -4.6)]:
		lamp(at, Color("6f7fd0"), 8.5, 1.5)
	# On the stone, whichever way you come at it.
	lamp(Vector3(-1.9, 3.4, -1.9), Color("ffcf94"), 5.5, 1.5)
	_build_stone()
	_watch.fov = 60.0
	_watch.top_level = true
	add_child(_watch)
	for place: Vector4 in [Vector4(-6.2, 0, -5.8, 1.2),
			Vector4(6.0, 0, -5.9, 0.8), Vector4(-5.9, 0, 6.2, 1.0)]:
		fern(Vector3(place.x, place.y, place.z), place.w)


func to_island(at: Vector3) -> Vector3:
	return transform * at


# Flags of every width, laid in courses, some sunk and some lifted a finger, green between.
func _flags() -> void:
	barrier(Vector3(0, -0.5, 0), Vector3(13.4, 1, 13.4))
	block(Vector3(0, -0.545, 0), Vector3(13.4, 0.91, 13.4), DARK)
	paving(Vector3(-6.8, 0, -6.8), Vector3(6.8, 0, 6.8))


# A channel worn into the floor between kerb stones, edged with brass. Some of each has gone.
func _grooves() -> void:
	var beds: Array[Rect2] = []
	for i: int in STOPS.size() - 1:
		var a: Vector2 = Vector2(STOPS[i].x, STOPS[i].z)
		var b: Vector2 = Vector2(STOPS[i + 1].x, STOPS[i + 1].z)
		beds.append(Rect2(a, Vector2.ZERO).expand(b).grow(RUT))
	for bed: Rect2 in beds:
		var middle: Vector2 = bed.get_center()
		block(Vector3(middle.x, 0.012, middle.y), Vector3(bed.size.x, 0.024, bed.size.y), WORN)
		# Two iron runners let into it, bitten short in places, with grit ground off the stone.
		var lies: bool = bed.size.x > bed.size.y
		var long: float = maxf(bed.size.x, bed.size.y)
		var half_wide: float = minf(bed.size.x, bed.size.y) * 0.5
		var turn: Basis = Basis.IDENTITY if lies else Basis(Vector3.UP, PI / 2)
		var lengths: int = maxi(2, roundi(long / 0.9))
		for i: int in lengths:
			var along: float = (i + 0.5) / lengths * long - long * 0.5
			for side: float in [-1.0, 1.0]:
				if sin(i * 5.3 + side * 2.0 + middle.x) < -0.8:
					continue
				block(Vector3(middle.x, 0.024, middle.y) + turn * Vector3(along, 0, side * half_wide * 0.55),
						Vector3(long / lengths - 0.03, 0.03, 0.12), Color("2e2723"), turn)
			block(Vector3(middle.x, 0.026, middle.y) + turn * Vector3(along + 0.2 * sin(i * 3.1), 0, half_wide * 0.3 * sin(i * 2.3)),
					Vector3(0.7, 0.008, 0.035), DARK, turn * Basis(Vector3.UP, 0.12 * sin(i * 4.7)))
	for bed: Rect2 in beds:
		var corners: Array[Vector2] = [bed.position, bed.position + Vector2(bed.size.x, 0), bed.end,
				bed.position + Vector2(0, bed.size.y)]
		for side: int in 4:
			_kerb(corners[side], corners[(side + 1) % 4], beds)


func _kerb(from: Vector2, to: Vector2, beds: Array[Rect2]) -> void:
	var way: Vector2 = (to - from).normalized()
	var out: Vector2 = Vector2(way.y, -way.x)
	var axes: Basis = Basis(Vector3.UP, atan2(-way.y, way.x))
	var count: int = maxi(1, roundi(from.distance_to(to) / 0.42))
	var long: float = from.distance_to(to) / count
	for i: int in count:
		var at: Vector2 = from + way * long * (i + 0.5)
		# Open where one channel runs into another.
		var crosses: bool = false
		for bed: Rect2 in beds:
			crosses = crosses or bed.grow(-0.05).has_point(at)
		if crosses:
			continue
		var worn: float = sin(at.x * 7.3 + at.y * 5.1)
		var stone_at: Vector2 = at + out * 0.11
		if worn > -0.82:
			block(Vector3(stone_at.x, 0.03, stone_at.y), Vector3(long - 0.03, 0.075 + 0.02 * worn, 0.2),
					STONE, axes * Basis(Vector3.UP, 0.05 * worn))
		if worn < 0.7:
			var edge: Vector2 = at - out * 0.02
			block(Vector3(edge.x, 0.05, edge.y), Vector3(long + 0.01, 0.06, 0.05), OLD_BRASS, axes)


# Cut stone up to above your head, course on course, and the bare rock over it.
func _masonry(rock: Cave) -> void:
	for turn: int in 4:
		var axes: Basis = Basis(Vector3.UP, turn * PI / 2)
		for i: int in 5:
			var along: float = (i - 2) * 2.72
			var foot: Vector3 = axes * Vector3(along, 0, -6.86)
			if foot.distance_to(WAY_IN) < 2.6:
				continue
			var high: float = 3.0 + 0.5 * sin(turn * 2.3 + i * 1.9)
			if not fit(MODEL_WALL, foot + Vector3.UP * high * 0.5, Vector3(2.76, high, 0.5), axes):
				block(foot + Vector3.UP * high * 0.5, Vector3(2.7, high, 0.5), STONE, axes)
			barrier(foot + Vector3.UP * high * 0.5, Vector3(2.72, high, 0.5), axes)
			# Fallen from the top of it, with moss where they left.
			if (turn + i) % 3 == 0:
				_root(foot + axes.z * 0.3, axes)
			elif (turn + i) % 3 == 1:
				rock.boulder(rock.into.affine_inverse() * (foot + axes.z * 0.42 + Vector3.UP * 0.14),
						Vector3(0.42, 0.3, 0.3), i * 1.7)


# A root that came through the roof and has found the joints in the wall under it.
# Never beside a ring: whoever hangs there has the camera at their shoulder.
func _root(foot: Vector3, axes: Basis) -> void:
	for hook: Vector3 in HOOKS:
		if Vector2(hook.x - foot.x, hook.z - foot.z).length() < 3.0:
			return
	var hangs: Basis = axes * Basis(Vector3.BACK, PI / 2 + 0.12)
	var root: Node3D = fit(MODEL_ROOT, foot + Vector3.UP * 3.7, Vector3(5.0, 1.5, 0.6), hangs)
	if root:
		_clears_the_lens(root)
	else:
		moss(foot + Vector3.UP * 3.1, 1.9, 1.2, axes)


# The same ribs as the passages have, one cracked and strapped, round the way in.
func _portal(middle: Vector3, wide: float, tall: float) -> void:
	var foot: Vector3 = middle - Vector3.UP * tall
	rib(foot + Vector3(0.1, 0, 0), wide + 0.1, tall * 2.0 + 0.9, Basis(Vector3.UP, PI / 2), true)
	rib(foot + Vector3(-0.75, 0, 0), wide + 0.1, tall * 2.0 + 0.9, Basis(Vector3.UP, -PI / 2))


# Water has found a way in beside the wall, and daylight down the same crack.
func _leak() -> void:
	var foot: Vector2 = Vector2(-6.45, -2.3)
	var trickle: Waterfall = Waterfall.new()
	add_child(trickle)
	drone(&"channel", Vector3(-5.9, 0.6, -2.3), -2.0, 22.0)
	trickle.build([foot, foot + Vector2(0.4, 0), foot + Vector2(0.7, 0)], 5.6, 5.55, 0.17, 71)
	for part: Node in trickle.get_children():
		if "Mist" in part.name:
			(part as Node3D).visible = false
	puddle(Vector3(-5.75, 0.05, -2.2), Vector2(1.5, 2.0), Vector2(-0.35, -0.1), 0.34)
	_roof_light(Vector3(-5.6, 7.0, -5.6), Vector3(-2.4, 0, -3.2), 0.2)
	lamp(Vector3(-3.2, 3.4, -4.4), Color("dfe4ff"), 6.0, 1.3)
	# Enough on whoever sleeps in the other corner to be seen from the door.
	lamp(Vector3(3.9, 1.9, 4.3), Color("9fb0e8"), 3.4, 1.6)


func _low_wall() -> void:
	var middle: Vector3 = (STUB[0] + STUB[1]) * 0.5
	var size: Vector3 = STUB[1] - STUB[0]
	barrier(middle, size)
	for i: int in 2:
		var at: Vector3 = Vector3(middle.x, middle.y - 0.08, STUB[0].z + size.z * (i + 0.5) / 2)
		if not fit(MODEL_WALL, at, Vector3(size.z / 2 + 0.06, size.y - 0.1, size.x - 0.12),
				Basis(Vector3.UP, PI / 2)):
			block(at, Vector3(size.x - 0.12, size.y - 0.1, size.z / 2), STONE)
	# Worn coping, with a taller stone to finish it.
	for i: int in 4:
		var long: float = size.z / 4
		block(Vector3(middle.x, STUB[1].y - 0.07, STUB[0].z + long * (i + 0.5)),
				Vector3(size.x + 0.08, 0.16, long - 0.03), STONE)
	moss(Vector3(STUB[0].x + 0.1, STUB[1].y - 0.02, -4.1), 0.9, 0.3)


# What the stone was for: a chain from under the plate, up the wall and over to the bars.
func _old_works() -> void:
	var foot: Vector3 = Vector3(4.9, 0.05, -4.6)
	var turn: Vector3 = Vector3(5.4, 5.3, -5.2)
	var out: Vector3 = Vector3(-6.6, 4.9, 1.2)
	links(foot, turn)
	links(turn, out, 0.45)
	for at: Vector3 in [turn, out]:
		drum(at, 0.34, 0.16, OLD_BRASS, Vector3.BACK)
		drum(at, 0.12, 0.4, IRON, Vector3.BACK)
	for corner: Vector3 in [Vector3(6.4, 0, -6.4), Vector3(6.4, 0, 6.4)]:
		if not fit(MODEL_PILLAR, corner + Vector3.UP * 2.2, Vector3(1.5, 4.4, 1.5)):
			block(corner + Vector3.UP * 2.2, Vector3(1.2, 4.4, 1.2), STONE)
		barrier(corner + Vector3.UP * 2.2, Vector3(1.2, 4.4, 1.2))
	# Timber that has held the roof up ever since.
	var first: int = get_child_count()
	for z: float in [-3.4, 3.0]:
		_rib(Vector3(-7.2, 5.3, z), Vector3(7.2, 5.3, z), 0.5, 0.46, OAK)
		for side: float in [-1.0, 1.0]:
			if side < 0.0 and z > 0.0:
				continue
			_rib(Vector3(side * 6.35, 0, z), Vector3(side * 6.35, 5.2, z), 0.5, 0.5, OAK)
			barrier(Vector3(side * 6.35, 2.6, z), Vector3(0.6, 5.2, 0.6))
			_rib(Vector3(side * 6.3, 3.7, z), Vector3(side * 4.7, 5.2, z), 0.3, 0.3, OAK)
			for y: float in [0.3, 3.5]:
				block(Vector3(side * 6.35, y, z), Vector3(0.6, 0.3, 0.6), IRON)
	for beam: Node in get_children().slice(first):
		_clears_the_lens(beam as Node3D)


func _build_stone() -> void:
	stone.name = "Stone"
	stone.stops = STOPS
	stone.grooves = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3)]
	stone.pace = 2.2
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(WIDE - 0.04, WIDE - 0.02, WIDE - 0.04)
	shape.shape = box
	stone.add_child(shape)
	stone.add_child(_view)
	add_child(stone)
	if fit(MODEL_BLOCK, Vector3.ZERO, Vector3.ONE * WIDE, Basis.IDENTITY, _view) == null:
		_plain_stone()
	# A green ring on every side: here is something to hook, and it is the stone that comes.
	for turn: int in 4:
		var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, turn * PI / 2)
		hoop(way * 1.07 + Vector3.UP * 0.18, 0.5, 0.17, GoldRing.COMES, way, _view)
		stone.rings.append(Transform3D(Basis.looking_at(-way), way * 1.07 + Vector3.UP * 0.18))
	_drag = AudioStreamPlayer3D.new()
	_drag.stream = Sounds.loop(&"stone_drags")
	_drag.bus = &"MooringCavern"
	_drag.unit_size = 12.0
	_drag.volume_db = -50.0
	stone.add_child(_drag)
	_dust = _silt()
	stone.add_child(_dust)
	stone.settled.connect(_settle)
	stone.refused.connect(_strain)
	stone.started.connect(_start_watching)
	launcher.bit.connect(_bitten)


func _plain_stone() -> void:
	chunk(_view, Vector3.ZERO, Vector3.ONE * (WIDE - 0.1), STONE)
	for y: float in [-0.92, 0.0, 0.92]:
		chunk(_view, Vector3(0, y, 0), Vector3(WIDE, 0.16, WIDE), IRON)
	for turn: int in 4:
		var way: Vector3 = Vector3.BACK.rotated(Vector3.UP, turn * PI / 2)
		drum(way * 1.0, 0.36, 0.1, OLD_BRASS, way, _view)


func _silt() -> CPUParticles3D:
	var silt: CPUParticles3D = CPUParticles3D.new()
	silt.position = Vector3.DOWN * 0.92
	silt.emitting = false
	silt.amount = 40
	silt.lifetime = 0.9
	silt.local_coords = false
	silt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	silt.emission_box_extents = Vector3(1.05, 0.03, 1.05)
	silt.direction = Vector3.UP
	silt.spread = 70.0
	silt.gravity = Vector3(0, -0.5, 0)
	silt.initial_velocity_min = 0.2
	silt.initial_velocity_max = 0.7
	silt.scale_amount_min = 0.5
	silt.scale_amount_max = 1.2
	var fades: Gradient = Gradient.new()
	fades.colors = PackedColorArray([Color(0.6, 0.58, 0.6, 0.3), Color(0.6, 0.58, 0.6, 0)])
	silt.color_ramp = fades
	var soft: Gradient = Gradient.new()
	soft.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var puff: GradientTexture2D = GradientTexture2D.new()
	puff.gradient = soft
	puff.width = 32
	puff.height = 32
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = puff
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.6, 0.6)
	quad.material = paint
	silt.mesh = quad
	return silt


func restore() -> void:
	if not done("vault"):
		return
	stone.at_stop = HOME
	stone.position = STOPS[HOME]
	_rests = Vector3.DOWN * SINKS
	_view.position = _rests
	_lock()
	_plate.position.y -= SINKS


## Whether the stone is being dragged, or nothing has been owed since it stopped.
func is_at_rest() -> bool:
	return not stone.is_moving() and not _owes_look


func run(delta: float) -> void:
	var goes: bool = stone.is_moving()
	if goes and not _drag.playing:
		_drag.pitch_scale = randf_range(0.95, 1.05)
		_drag.play()
	_drag.volume_db = move_toward(_drag.volume_db, 2.0 if goes else -50.0, delta * 230.0)
	if not goes and _drag.volume_db < -49.0:
		_drag.stop()
	_straining = maxf(0.0, _straining - delta)
	_dust.emitting = goes or _straining > 0.0
	if _is_watching():
		_keep_watching(goes, delta)
	_quiet = maxf(0.0, _quiet - delta)
	if _owes_look and _quiet <= 0.0 and player.controls_enabled and not launcher.is_busy():
		_owes_look = false
		_show_bars()


func arrived() -> void:
	if has_looked or done("vault"):
		return
	has_looked = true
	look.at_work(player, to_global(FIRST_LOOK[0]), to_global(FIRST_LOOK[1]), 3.0)


func tick(delta: float) -> void:
	follow = done("clem_back")
	face_work(stone.global_position, delta, DOWN)


# While it comes, you are seen from the side: the ring, whoever hangs there, both chains and it.
func _start_watching() -> void:
	var rig: CameraRig = player.camera_rig
	if launcher.hangs_from() == null or rig.held_shot() != null:
		return
	var at: Vector3 = to_local(player.global_position)
	var ring: int = 0
	for i: int in HOOKS.size():
		if at.distance_to(HOOKS[i]) < at.distance_to(HOOKS[ring]):
			ring = i
	var along: Vector3 = FACES[ring]
	_watched = stone.position
	_watch.position = to_global(HOOKS[ring] + along * WATCHED.x
			+ along.cross(Vector3.UP) * SIDES[ring] * WATCHED.y + Vector3.UP * 0.1)
	_frame()
	_watch.reset_physics_interpolation()
	rig.hold_shot(_watch)


func _is_watching() -> bool:
	return player.camera_rig.held_shot() == _watch


func _keep_watching(goes: bool, delta: float) -> void:
	_watched = _watched.lerp(stone.position, 1.0 - exp(-5.0 * delta))
	_frame()
	if launcher.hangs_from() == null or not goes and launcher.state == Grapple.State.HANGING:
		player.camera_rig.release_shot()


# Between the two of them, but never so far towards the stone that whoever pulls it is lost.
func _frame() -> void:
	var to_child: Vector3 = (player.global_position + Vector3.UP * 0.9) - _watch.position
	var to_stone: Vector3 = to_global(_watched) - _watch.position
	var apart: float = to_child.angle_to(to_stone)
	var share: float = minf(0.5, deg_to_rad(36.0) / maxf(apart, 0.01))
	var way: Vector3 = to_child.normalized().slerp(to_stone.normalized(), share)
	_watch.basis = Basis.looking_at(way)


# From the floor it comes a hand's breadth and then you do: heavy, but not fixed.
func _bitten(caught: HookCatch) -> void:
	if caught.heavy == stone and caught.kind != HookCatch.Kind.HEAVE and not stone.is_moving():
		_give(GIVES, 0.34)


# Hung in the wrong place for its groove, it strains after you and drops back.
func _strain() -> void:
	_give(GIVES * 0.6, 0.5)


func _give(far: float, seconds: float) -> void:
	var way: Vector3 = (player.global_position - stone.global_position).slide(Vector3.UP).normalized()
	var voice: AudioStreamPlayer3D = say(&"stone_drags", stone.position, 3.0, 0.9, 1.0)
	var hush: Tween = voice.create_tween()
	hush.tween_interval(seconds)
	hush.tween_property(voice, "volume_db", -50.0, 0.18)
	hush.tween_callback(voice.queue_free)
	_dust.emitting = true
	_straining = seconds + 0.2
	var slides: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	slides.tween_property(_view, "position", _rests + way * far, seconds) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	slides.tween_property(_view, "position", _rests, 0.16) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slides.tween_callback(func() -> void:
		knock(preload("res://assets/audio/ship/door_knock_2.ogg"), stone.position, 1.0, 0.55))


func _settle(stop: int) -> void:
	say(&"stone_plate", STOPS[stop] * Vector3(1, 0, 1), 3.0 if stop == HOME else -2.0, 0.8)
	if stop != HOME or done("vault"):
		return
	_lock()
	create_tween().tween_property(_plate, "position:y", _plate.position.y - SINKS, 0.35)
	# What you see of it sinks, and not the stone: that would only set off again to come back up.
	_rests = Vector3.DOWN * SINKS
	create_tween().tween_property(_view, "position", _rests, 0.35)
	knock(preload("res://assets/audio/ship/door_knock_2.ogg"), STOPS[HOME] * Vector3(1, 0, 1), 4.0, 0.5)
	_quiet = 0.8
	create_tween().tween_property(_glow, "light_energy", 4.5, 0.3)
	_owes_look = true
	mark("vault")


# Home, and there it stays.
func _lock() -> void:
	stone.grooves.clear()


func _show_bars() -> void:
	var from: Vector3 = to_global(WAY_IN + Vector3(2.4, 2.1, 0.5))
	if look.at_work(player, from, nest.to_global(nest.bars_at()) + Vector3.UP * 1.9, 3.4):
		look.keep(1.4)
	nest.lift_bars()
