extends "res://scripts/great_mooring/spaces/space.gd"
## The hoist between the chain chamber and the hall. You ride it: nothing loads.

const Mill = preload("res://scripts/great_mooring/spaces/mill.gd")
const SHAFT: Vector3 = Vector3(-23, 0, 88)
const TOP: float = 6.0
## A little proud of the floor, so whoever steps on stands on the deck and not the stone.
const FOOT: float = -8.93
const PACE: float = 3.0
## As low as the deck can be with rock still all round it.
const HIDDEN: float = -2.0
## The call lever, by the shaft's foot.
const CALL: Vector3 = Vector3(-25.6, -9, 89.4)
const DOOR_TOP: float = -5.0
## How often Clem knocks on the frame once they are wanted, in seconds.
const KNOCKS: float = 16.0
## The way to it from the middle of the hall, in island terms.
const WAY: float = Mill.HOIST_WAY + PI

## Clem is waiting here, or on the way down.
var has_clem: bool = false
var _dark_stone: BaseMaterial3D
var _deck: AnimatableBody3D
var _guard: Array[CollisionShape3D] = []
var _grille: StaticBody3D
var _top_light: OmniLight3D
var _call: Node3D
var _goal: float = TOP
# The deck itself reads back a tick late, because it moves with the physics.
var _level: float = TOP
var _shut: bool = true
var _boarding: float = 0.0
# Just ridden: nothing offers the way back until they have stepped off.
var _fresh: bool = false
## Whether the player has found out that they need Clem, and how long since Clem last knocked.
var is_wanted: bool = false
## While the look is up in the hall, which has to be there to be looked at.
var is_seen_above: bool = false
var _quiet: float = 0.0
var _ride: Camera3D
var _running: AudioStreamPlayer3D


func build() -> void:
	_deck = float_deck(Vector3(SHAFT.x, TOP, SHAFT.z), Vector3(2.9, 0.3, 2.9))
	_deck.set_meta(&"step_surface", "wood")
	_rails(_deck, true)
	_running = drone(&"hoist_runs", Vector3.UP * 2.0, -2.0, 40.0, _deck)
	_running.stop()
	# Rides along above and behind, so the hall opens round the twins as they rise.
	_ride = Camera3D.new()
	_ride.fov = 74.0
	_deck.add_child(_ride)
	_ride.position = Vector3(-1.3, 3.3, 0.0)
	_ride.basis = Basis.looking_at(Vector3(2.4, -2.0, 0))
	# Closed walls through the rock, so the lit hall comes as a surprise.
	_shaft_walls()
	for side: float in [-1.0, 1.0]:
		for back: float in [-1.0, 1.0]:
			block(SHAFT + Vector3(side * 1.72, 0.7, back * 1.72), Vector3(0.12, 19.6, 0.12), IRON)
	_headframe()
	mass(SHAFT + Vector3(-1.6, -9.4, -1.6), SHAFT + Vector3(1.6, -9.3, 1.6), DARK)
	block(SHAFT + Vector3.UP * 10.4, Vector3(3.8, 0.3, 3.8), IRON)
	drum(SHAFT + Vector3.UP * 10.0, 0.5, 0.3, GOLD, Vector3.BACK)
	# Rails at the top on the three sides with no way on.
	for rail: Array in [[Vector3(-1.75, 0, 0), Vector3(0.14, 2, 3.5)],
			[Vector3(0, 0, 1.75), Vector3(3.5, 2, 0.14)],
			[Vector3(0, 0, -1.75), Vector3(3.5, 2, 0.14)]]:
		var at: Vector3 = rail[0]
		var size: Vector3 = rail[1]
		barrier(SHAFT + at + Vector3.UP * (TOP + 1), size)
		block(SHAFT + at + Vector3.UP * (TOP + 0.95), Vector3(size.x, 0.12, size.z), OAK)
	var way: Basis = Basis(Vector3.UP, WAY)
	var door: Vector3 = Mill.on_walk(WAY, 17.6)
	_grille = bars(Vector3(-4, TOP, 83) + door, way, 4.0, 3.4)
	_call = lever(CALL)
	_lamp(SHAFT + Vector3(-2.2, FOOT + 2.5, 1.95), 8)
	_lamp(SHAFT + Vector3(1.45, TOP + 2.6, -1.5), 8)
	_top_light = get_child(-1) as OmniLight3D
	# The island has found its way in over the wall behind.
	for root: Vector3 in [Vector3(-0.95, 3.1, 1.9), Vector3(0.75, 3.3, 1.5), Vector3(1.3, 2.5, 0.8)]:
		moss(SHAFT + Vector3(-1.78, TOP + root.y, root.x), 1.0, root.z, Basis(Vector3.UP, PI / 2))


# Darker the higher it goes. Oak ribs go by as you ride, and halfway up a lantern burns in a
# niche, in the wall the riders face.
func _shaft_walls() -> void:
	var bands: Array[float] = [DOOR_TOP, -2.4, 0.0, 2.5]
	for i: int in 3:
		var low: float = bands[i]
		var high: float = bands[i + 1]
		var tint: Color = DARK.darkened(0.22 + 0.16 * i)
		mass(SHAFT + Vector3(-1.85, low, -1.85), SHAFT + Vector3(-1.6, high, 1.85), tint)
		for side: float in [-1.0, 1.0]:
			mass(SHAFT + Vector3(-1.85, low, side * 1.6), SHAFT + Vector3(1.85, high, side * 1.85), tint)
			if i == 1:
				mass(SHAFT + Vector3(1.6, low, side * 0.5), SHAFT + Vector3(1.85, high, side * 1.85), tint)
		if i != 1:
			mass(SHAFT + Vector3(1.6, low, -1.85), SHAFT + Vector3(1.85, high, 1.85), tint)
		# Dressed stone over it, course on course, for something to go by.
		var middle: float = (low + high) * 0.5
		var tall: float = high - low + 0.02
		for turn: int in 4:
			if turn == 1 and i == 1:
				continue
			var way: Basis = Basis(Vector3.UP, turn * PI / 2)
			# One course has come away, and what grows above has found the hole.
			if i == 2 and turn == 0:
				for side: float in [-0.75, 0.6]:
					moss(SHAFT + way.z * -1.56 + Vector3(side, high - 0.1, 0), 0.9, 2.1 + side * 0.5, way)
				continue
			_in_the_dark(fit(MODEL_WALL, SHAFT + way.z * -1.68 + Vector3.UP * middle,
					Vector3(3.4, tall, 0.26), way * Basis(Vector3.BACK, PI * ((i + turn) % 2))))
	# A string course of worn stone at each joint, standing out for the light to catch, with a
	# length of it gone; and a root down each of two corners.
	for i: int in 2:
		var ledge: float = bands[i + 1]
		for turn: int in 4:
			if (turn + i * 2) % 4 == 2:
				continue
			var way: Basis = Basis(Vector3.UP, turn * PI / 2)
			_air_dry(fit(MODEL_SLAB, SHAFT + way.z * -1.6 + Vector3.UP * ledge, Vector3(3.2, 0.2, 0.2), way))
	moss(SHAFT + Vector3(-1.47, 1.9, -0.95), 0.9, 3.4, Basis(Vector3.UP, PI / 2))
	moss(SHAFT + Vector3(0.8, -1.9, -1.47), 1.0, 2.2)
	# Small flames to pass, with the dark between them.
	_lamp(SHAFT + Vector3(-1.5, -4.3, 1.5), 2.9, 0.62)
	_lamp(SHAFT + Vector3(1.5, 1.5, -1.5), 3.2, 0.8)
	var niche: Color = DARK.darkened(0.38)
	mass(SHAFT + Vector3(2.3, -2.4, -0.7), SHAFT + Vector3(2.5, 0.0, 0.7), niche)
	mass(SHAFT + Vector3(1.6, -2.4, -0.5), SHAFT + Vector3(2.4, -1.75, 0.5), niche)
	mass(SHAFT + Vector3(1.6, -0.45, -0.5), SHAFT + Vector3(2.4, 0.0, 0.5), niche)
	for side: float in [-1.0, 1.0]:
		mass(SHAFT + Vector3(1.85, -2.4, side * 0.5), SHAFT + Vector3(2.4, 0.0, side * 0.7), niche)
	_lamp(SHAFT + Vector3(1.98, -1.2, 0), 5.5, 0.62)
	block(SHAFT + Vector3(1.98, -0.62, 0), Vector3(0.05, 0.36, 0.05), IRON)
	# Clear of the deck by a finger or two.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			block(SHAFT + Vector3(x * 1.6, -1.25, z * 1.6), Vector3(0.24, 7.5, 0.24), OAK.darkened(0.4))
	for i: int in 5:
		var up: float = DOOR_TOP + 1.15 + i * 1.45
		for side: float in [-1.0, 1.0]:
			block(SHAFT + Vector3(0, up, side * 1.59), Vector3(3.1, 0.26, 0.2), OAK.darkened(0.4))
			if i == 2 and side > 0.0:
				# Not across the lantern.
				continue
			block(SHAFT + Vector3(side * 1.59, up, 0), Vector3(0.2, 0.26, 3.1), OAK.darkened(0.4))
			for end: float in [-1.0, 1.0]:
				block(SHAFT + Vector3(end * 1.2, up, side * 1.485), Vector3(0.34, 0.12, 0.02), IRON)
				block(SHAFT + Vector3(side * 1.485, up, end * 1.2), Vector3(0.02, 0.12, 0.34), IRON)


# Nothing but the flames lights it, so the stone itself is nearly black.
func _in_the_dark(stones: Node3D) -> void:
	if stones == null:
		return
	for child: Node in stones.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		if _dark_stone == null and mesh.get_active_material(0) is BaseMaterial3D:
			_dark_stone = mesh.get_active_material(0).duplicate() as BaseMaterial3D
			_dark_stone.albedo_color = Color(0.4, 0.4, 0.52)
		mesh.material_override = _dark_stone


# In the chamber the shaft comes out of a hanging shoulder of rock, on oak props.
func _headframe() -> void:
	# It stops short of the floor of the well above.
	for side: Vector3 in [Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT]:
		var axes: Basis = Basis.looking_at(-side, Vector3.UP)
		for i: int in 3:
			var high: float = 5.4 + 0.7 * sin(i * 3.1 + side.x * 2.0 + side.z)
			var rock: Vector3 = SHAFT + side * 2.55 + axes.x * (i - 1) * 1.5
			rock.y = DOOR_TOP - 0.25 * absf(sin(i * 5.0 + side.z)) + high * 0.5
			# Courses of the same stone as inside it, the lowest of them broken away unevenly.
			for course: int in 2:
				_in_the_dark(fit(MODEL_WALL, Vector3(rock.x, rock.y + high * (0.5 * course - 0.25), rock.z),
						Vector3(1.62, high * 0.5 + 0.04, 0.9 - 0.1 * course), axes * Basis(Vector3.BACK, PI * ((i + course) % 2))))
		if side != Vector3.RIGHT:
			moss(SHAFT + side * 3.1 + axes.x * 0.6 + Vector3.UP * (DOOR_TOP + 0.5), 2.2, 0.9,
					Basis.looking_at(-side, Vector3.UP))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var post: Vector3 = SHAFT + Vector3(x * 1.86, -7.0, z * 1.86)
			if not fit(MODEL_OAK, post, Vector3(0.62, 4.2, 0.62)):
				block(post, Vector3(0.42, 4.2, 0.42), OAK)
			block(post + Vector3.DOWN * 1.75, Vector3(0.66, 0.24, 0.66), IRON)
	for side: float in [-1.0, 1.0]:
		block(SHAFT + Vector3(side * 1.86, DOOR_TOP - 0.1, 0), Vector3(0.44, 0.44, 4.4), OAK)
		block(SHAFT + Vector3(0, DOOR_TOP - 0.1, side * 1.86), Vector3(4.4, 0.44, 0.44), OAK)


# Low rails round the deck that hold the riders in while it moves.
func _rails(deck_body: AnimatableBody3D, solid_when_moving: bool) -> void:
	for i: int in 4:
		var axes: Basis = Basis(Vector3.UP, PI * 0.5 * i)
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(2.9, 2.4, 0.1)
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = box
		shape.transform = Transform3D(axes, axes.z * 1.42 + Vector3.UP * 1.2)
		shape.disabled = solid_when_moving
		deck_body.add_child(shape)
		_guard.append(shape)


func restore() -> void:
	var low: bool = done("clem_back") or done("chain")
	_goal = FOOT if low else TOP
	_level = _goal
	_deck.position.y = _level
	has_clem = false
	_set_grille(not low and done("chain"), 0.0)


func is_moving() -> bool:
	return not is_equal_approx(_level, _goal)


func is_boarding() -> bool:
	return _boarding > 0.0


func is_aboard(body: Node3D) -> bool:
	var on: Vector3 = body.global_position - _deck.global_position
	return absf(on.x) < 1.4 and absf(on.z) < 1.4 and on.y > -0.4 and on.y < 1.5


# In the shaft with the deck coming down on them. It waits until they step out.
func _is_under(body: Node3D) -> bool:
	var off: Vector3 = body.global_position - _deck.global_position
	return absf(off.x) < 1.7 and absf(off.z) < 1.7 and off.y < -0.4 and off.y > -2.6


func run(delta: float) -> void:
	# Clem waits by the grille until the player's stair is behind them.
	if done("stair") and not done("clem_back") and not has_clem:
		if clem.global_position.distance_to(_gate_side()) < 2.0 \
				and not (clem.get_node(^"Walker") as GroundWalker).is_walking:
			has_clem = true
			_set_grille(true, 0.6)
			send_clem([SHAFT + Vector3.UP * TOP], 2.6)
	if has_clem and _bound and clem_got_there(CALL):
		_set_grille(false, 0.6)
	if is_wanted and has_clem and not _bound and not is_moving():
		_quiet += delta
		if _quiet > KNOCKS:
			_knock()
	if _boarding > 0.0:
		_board(delta)
	if not is_moving():
		return
	if _goal < _level and _is_under(player):
		return
	_level = move_toward(_level, _goal, PACE * delta)
	_deck.position.y = _level
	# Down at the twins in the shaft, then up as the hall opens round them.
	_ride.basis = Basis.looking_at(Vector3(2.4,
			lerpf(-2.0, -0.8, smoothstep(0.0, 4.5, _level)), 0))
	if has_clem or is_aboard(clem) and done("clem_back"):
		clem.global_position = Vector3(clem.global_position.x, _level,
				clem.global_position.z)
	if not is_moving():
		_arrive()


func _gate_side() -> Vector3:
	return Vector3(-4, TOP, 83) + Mill.on_walk(WAY)


func _arrive() -> void:
	for shape: CollisionShape3D in _guard:
		shape.set_deferred(&"disabled", true)
	# Dies away in a breath: a hard stop would click.
	create_tween().tween_property(_running, "volume_db", -40.0, 0.15)
	say(&"stone_plate", _deck.position, -1.0, 0.7)
	_let_go()
	_fresh = is_aboard(player)
	if _goal == TOP:
		_set_grille(true, 0.7)
	if has_clem:
		has_clem = false
		_bound = false
		mark("clem_back")
	if done("clem_back"):
		companion.join()


func _let_go() -> void:
	if player.camera_rig.held_shot() == _ride:
		player.camera_rig.release_shot()


func _exit_tree() -> void:
	if is_instance_valid(player) and player.camera_rig.held_shot() == _ride:
		player.camera_rig.release_shot(true)


func _set_grille(open: bool, seconds: float) -> void:
	_shut = not open
	slide_gate(_grille, 3.2 if open else 0.0, seconds)


## The lever and the deck, for whoever is near. [param room] is where they stand.
func offer(room: Node3D) -> void:
	var space: Room = room as Room
	if is_moving() or _boarding > 0.0:
		return
	var low: bool = is_equal_approx(_goal, FOOT)
	if not done("clem_back"):
		if done("nest") and _is_call_pressed(space):
			if has_clem and not _bound:
				_pull_down()
			else:
				# Nobody on it yet: the brake is still on up there.
				var stuck: Callable = say.bind(&"lever", CALL, -10.0, 0.8)
				if not hands_of(player).tug(_call, stuck):
					stuck.call()
		elif _shut and player.global_position.y > 4.0 \
				and space.use(space.to_local(_gate_side() + Vector3.UP * 0.02), "Open", 2.2):
			_rattle()
		return
	if not is_aboard(player):
		_fresh = false
	if is_aboard(player):
		if done("chain") and not _fresh and space.use(space.to_local(player.global_position),
				"Ride up" if low else "Ride down"):
			_boarding = 2.5
			if space.follow:
				send_clem([SHAFT + Vector3(0.7, _level, 0.6)], 3.6)
	elif not low and _is_call_pressed(space):
		_pull_down()
	elif low and _shut and done("chain") and player.global_position.y > 4.0 \
			and space.use(space.to_local(_gate_side()), "Call", 2.2):
		_move(TOP)


# The other half has a moment to step on. Nobody is ever left behind.
func _board(delta: float) -> void:
	_boarding -= delta
	if not is_aboard(player):
		_boarding = 0.0
		_bound = false
		companion.join()
		return
	if clem_got_there(player.global_position) or is_aboard(clem) and not _bound or _boarding <= 0.0:
		_boarding = 0.0
		if not is_aboard(clem):
			stand_clem(SHAFT + Vector3(0.7, _level, 0.6), player.global_position)
		companion.halt()
		_move(TOP if is_equal_approx(_goal, FOOT) else FOOT)


func _is_call_pressed(space: Room) -> bool:
	return space.use(space.to_local(CALL + Vector3.UP * 0.02), "Pull")


## They can't turn the capstan alone, and the one who could help is up there: Clem knocks,
## and we see them, then what brings them down. Returns whether it was seen.
func show_clem() -> bool:
	if not has_clem or _bound or is_moving() or done("clem_back"):
		return false
	var above: Vector3 = SHAFT + Vector3.UP * TOP
	# From inside the grille, or its bars are all there is to see.
	if not look.at_work(player, above + Vector3(1.95, 1.3, -0.75), above + Vector3(-0.1, 0.92, 0), 5.2):
		return false
	is_seen_above = true
	# Clem's own lantern makes the light up there, so the bare wall behind falls away.
	_top_light.light_energy *= 0.12
	get_tree().create_timer(2.9, false, true).timeout.connect(func() -> void:
		is_seen_above = false
		_top_light.light_energy /= 0.12)
	look.then(2.9, CALL + Vector3(-1.7, 1.55, 2.5), CALL + Vector3(0.65, 0.95, -0.3))
	is_wanted = true
	_knock()
	return true


func _knock() -> void:
	_quiet = 0.0
	hail(SHAFT + Vector3(4.0, TOP, 0.6))
	# Once the call is out. Carried down the shaft, so it comes out where the lever is.
	for i: int in 3:
		get_tree().create_timer(1.0 + 0.24 * i, false, true).timeout.connect(knock.bind(
				preload("res://assets/audio/ship/door_knock_2.ogg"),
				SHAFT + Vector3.UP * (DOOR_TOP - 1.0), 3.0, 0.82 + 0.03 * i))


# The deck starts as the lever does.
func _pull_down() -> void:
	pull_lever(player, _call, _move.bind(FOOT, true), _watch_it_land)


# The twins have been apart since the bridge: this is seen, not only heard.
func _watch_it_land() -> void:
	if has_clem and is_moving():
		look.at_work(player, SHAFT + Vector3(-6.2, -6.9, 0.4), SHAFT + Vector3(0, -7.7, 0), 2.4)


func _move(goal: float, by_hand: bool = false) -> void:
	_goal = goal
	if goal == FOOT and not is_aboard(player):
		# Well on its way already, inside the shaft where nobody sees it.
		_level = minf(_level, HIDDEN)
	if not by_hand:
		throw_lever(_call, goal == FOOT)
	say(&"lever", CALL, -7.0)
	_running.volume_db = -2.0
	_running.play()
	if goal == FOOT:
		_set_grille(false, 0.5)
	if is_aboard(player) and player.camera_rig.held_shot() == null:
		player.camera_rig.hold_shot(_ride)
	for shape: CollisionShape3D in _guard:
		shape.set_deferred(&"disabled", false)


func _rattle() -> void:
	var rest: float = _grille.position.x
	var shake: Tween = create_tween()
	for step: float in [0.05, -0.04, 0.03, 0.0]:
		shake.tween_property(_grille, "position:x", rest + step, 0.05)
	knock(Grapple.MISS_SOUND, _grille.position, -3.0, 1.3)
