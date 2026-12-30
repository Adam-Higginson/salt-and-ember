extends "res://scripts/great_mooring/spaces/space.gd"
## Two spillways and two locked wheels. Standing on the brass plate frees them, so
## one twin stands while the other turns. The right wheel moves both spillways.

const PLATE: Vector3 = Vector3(0, 6, 1.2)
const WHEELS: Array[Vector3] = [Vector3(-3, 6, -3.6), Vector3(3, 6, -3.6)]
## A shut gate, and how loud an open one pours.
const QUIET: float = -60.0
const POUR: float = -1.0
const SPILL: Array[Vector3] = [Vector3(-5.4, 6, -6.6), Vector3(5.4, 6, -6.6)]
const TRAVEL: float = 3.6
## Where a pawl rests on its wheel's rim, over the wheel's foot, and how far up it lifts.
const PAWL: float = 1.42
const LIFTS: float = 0.4

## Whether each spillway pours. The left starts shut.
var pouring: Array[bool] = [false, true]
var _leaves: Array[Node3D] = []
var _falls: Array[Waterfall] = []
var _rush: Array[AudioStreamPlayer3D] = []
var _hands: Array[Node3D] = []
var _rests: Array[float] = [0.0, 0.0]
var _pawls: Array[Node3D] = []
var _sunk: MeshInstance3D
var _clem_on: bool = false
var _free: bool = false
var _turning: float = 0.0
## The wheel pressed again while one was still going round, or none.
var _queued: int = -1


func build() -> void:
	var rock: Cave = cave("sluices")
	for side: float in [-1.0, 1.0]:
		# The channels' banks, worn round by the water.
		for i: int in 11:
			rock.boulder(rock.into.affine_inverse() * Vector3(side * 6.7, 6.0, -5.6 + i * 1.25),
					Vector3(0.42, 0.3 + 0.12 * sin(i * 2.9), 0.7), sin(i * 1.7) * 0.4)
	hew(rock, 0.4, 0.75)
	for side: float in [-1.0, 1.0]:
		for i: int in 4:
			fern(Vector3(side * (7.2 + 0.2 * sin(i * 2.0)), 6.0, -5.2 + i * 3.3 + side),
					1.3 + 0.5 * sin(i * 2.7))
		trail(rock, transform * Vector3(side * 7.9, 12.2, -2.0), 4.0, 2.0)
		trail(rock, transform * Vector3(side * 7.9, 12.8, 3.5), 3.0, 1.6)
	_sunk = plate(PLATE)
	lamp(PLATE + Vector3.UP * 3.4, GLOW, 8, 2.6)
	lamp(Vector3(0, 11, -4), Color("b3aec6"), 17, 4.0)
	# The head tank stands over the back wall.
	block(Vector3(0, 13.2, -6.2), Vector3(15, 1.4, 2.6), END)
	for i: int in 2:
		var at: Vector3 = SPILL[i]
		block(at + Vector3(0, -0.02, 6.4), Vector3(1.9, 0.08, 15), Color("0c445b"))
		# It hangs from its lip, so shutting the gate draws it up into the tank.
		var fall: Waterfall = Waterfall.new()
		fall.position = at + Vector3.UP * 6.8
		add_child(fall)
		fall.build([Vector2(0, -0.5), Vector2(0, 0.1), Vector2(0, 0.9)], 0.0, 6.7, 1.05, 11 + i)
		_falls.append(fall)
		_rush.append(drone(&"channel", at + Vector3.UP, QUIET, 34.0))
		var leaf: Node3D = Node3D.new()
		leaf.position = at + Vector3(0, 6.9, 0.1)
		add_child(leaf)
		if not fit(MODEL_SLUICE_LEAF, Vector3.ZERO, Vector3(2.7, 2.6, 0.4), Basis.IDENTITY, leaf):
			chunk(leaf, Vector3.ZERO, Vector3(2.7, 2.6, 0.4), OAK)
		_leaves.append(leaf)
		for side: float in [-1.0, 1.0]:
			block(at + Vector3(side * 1.5, 4.2, 0.1), Vector3(0.3, 8.4, 0.5), END)
		_wheel(WHEELS[i])
		# A brass cable from each wheel to what it moves.
		var from: Vector3 = WHEELS[i] + Vector3(0, HandsOn.HUB, -0.3)
		var high: Vector3 = Vector3(from.x, 12.2, -6)
		span(from, high, 0.06, 0.06, GOLD)
		span(high, Vector3(at.x, 12.2, -6), 0.06, 0.06, GOLD)
		if i == 1:
			span(high, Vector3(SPILL[0].x, 12.2, -5.9), 0.06, 0.06, GOLD)
	_lamp(Vector3(-1.9, 9.0, 7.1), 8)
	_lamp(Vector3(1.9, 9.0, 7.1), 8)
	_show(0.0)


func _wheel(at: Vector3) -> void:
	block(at + Vector3.UP * 0.37, Vector3(0.44, 0.74, 0.4), END, Basis.IDENTITY, true)
	var hand: Node3D = Node3D.new()
	hand.position = at + Vector3(0, HandsOn.HUB, 0.3)
	add_child(hand)
	# As thick as small hands can close round, and nothing on the rim to foul them.
	hoop(Vector3.ZERO, HandsOn.WIDE + HandsOn.GRIP, HandsOn.GRIP * 2.0, GOLD, Vector3.BACK, hand)
	for i: int in 3:
		var spoke: MeshInstance3D = chunk(hand, Vector3.ZERO,
				Vector3(HandsOn.WIDE * 2.0 - 0.02, 0.04, 0.03), IRON)
		spoke.rotation.z = PI * i / 3.0
	drum(Vector3.ZERO, 0.075, 0.09, GOLD, Vector3.BACK, hand)
	drum(at + Vector3(0, HandsOn.HUB, 0.2), 0.04, 0.2, IRON, Vector3.BACK)
	block(at + Vector3(0, 0.82, 0.05), Vector3(0.26, 0.3, 0.24), END)
	_hands.append(hand)
	# The pawl that bites the wheel until the plate goes down.
	var pawl: Node3D = Node3D.new()
	pawl.position = at + Vector3(0, PAWL, 0.3)
	add_child(pawl)
	var tooth: MeshInstance3D = chunk(pawl, Vector3(0.05, -0.08, 0), Vector3(0.09, 0.34, 0.1), IRON)
	tooth.rotation.z = 0.35
	var arm: MeshInstance3D = chunk(pawl, Vector3(0.26, 0.09, -0.02), Vector3(0.42, 0.08, 0.08), IRON)
	arm.rotation.z = 0.12
	drum(Vector3(0.45, 0.11, -0.02), 0.07, 0.16, GOLD, Vector3.BACK, pawl)
	# The post the pawl slides on.
	drum(at + Vector3(0.45, 1.05, 0.22), 0.04, 2.1, IRON, Vector3.UP)
	_pawls.append(pawl)
	# A brass strip in the floor from the plate to the wheel.
	span(PLATE + Vector3.UP * 0.02, at + Vector3(0, 0.02, 0.3), 0.14, 0.03, GOLD)


func restore() -> void:
	if done("sluices"):
		pouring = [false, false]
		_show(0.0)


func arrived() -> void:
	_clem_on = false
	follow = true


func tick(delta: float) -> void:
	if done("sluices"):
		follow = true
		# Not on to the wheel while it is still going round.
		_turning = maxf(0.0, _turning - delta)
		_set_free(_turning > 0.0)
		return
	var standing: bool = Vector2(here().x - PLATE.x, here().z - PLATE.z).length() < 1.0
	if _clem_on:
		clem_got_there(to_global(Vector3(0, 6, -4)))
	var held: bool = _clem_on and not _bound
	weigh(_sunk, PLATE, standing or held)
	_set_free(standing or held)
	_turning = maxf(0.0, _turning - delta)
	if standing and not _clem_on and use(PLATE, "Call Clem"):
		_clem_on = true
		follow = false
		send_clem([to_global(PLATE + Vector3(-1.0, 0, 0.6)), to_global(PLATE)])
	for i: int in 2:
		var asked: bool = use(WHEELS[i] + Vector3.BACK * 0.6, "Turn", 1.9)
		if _turning > 0.0 or hands_of(player).is_busy():
			# A press late in the turn is kept for when it stops. An early one is a slip.
			if _free and _turning < 0.85 and (asked or _presses(i)):
				_queued = i
			continue
		if not asked and _queued != i:
			continue
		_queued = -1
		if _free:
			_turn(i)
		else:
			_rattle(i)


# With their hands on the wheel, [method use] doesn't hear them.
func _presses(i: int) -> bool:
	if not hands_of(player).is_busy() or not near(WHEELS[i] + Vector3.BACK * 0.6, 1.0):
		return false
	prompt = "Turn"
	return _pressed


func _set_free(free: bool) -> void:
	if free == _free:
		return
	_free = free
	for i: int in 2:
		create_tween().tween_property(_pawls[i], "position:y",
				WHEELS[i].y + PAWL + (LIFTS if free else 0.0), 0.18)
	say(&"stone_plate", PLATE, -1.0, 1.0 if free else 0.85)


func _rattle(i: int) -> void:
	_turning = 0.5
	var clunk: Callable = knock.bind(Grapple.MISS_SOUND, WHEELS[i], -4.0, 1.5)
	if not hands_of(player).stick(_hands[i], clunk):
		var shake: Tween = create_tween()
		for turn: float in [0.09, -0.07, 0.05, 0.0]:
			shake.tween_property(_hands[i], "rotation:z", _rests[i] + turn, 0.06)
		clunk.call()
	# They can see what it is that's holding it.
	if not _clem_on:
		clem.face_towards(to_global(PLATE))


func _turn(i: int) -> void:
	var from: float = _rests[i]
	_rests[i] = wrapf(from - PI, -PI, PI)
	pouring[0] = not pouring[0]
	if i == 1:
		pouring[1] = not pouring[1]
	# Counted from the press, so leaving half way round loses nothing.
	var takes: float = HandsOn.WHEEL_LANDS - HandsOn.WHEEL_GOES
	if hands_of(player).wheel_round(_hands[i], _spill.bind(i, takes)):
		_turning = HandsOn.WHEEL_LANDS + 0.4
	else:
		_turning = 1.3
		create_tween().tween_property(_hands[i], "rotation:z", from - PI, 1.1).from(from) \
				.set_trans(Tween.TRANS_SINE)
		_spill(i, 1.1)
	if not pouring[0] and not pouring[1]:
		_clem_on = false
		follow = true
		mark("sluices")


# The gates go with the wheel.
func _spill(i: int, seconds: float) -> void:
	say(&"valve", WHEELS[i], -5.0, 0.95 + 0.1 * i)
	_show(seconds)


func _show(seconds: float) -> void:
	for i: int in 2:
		var high: float = SPILL[i].y + 6.9 + (TRAVEL if pouring[i] else 0.0)
		var loud: float = POUR if pouring[i] else QUIET
		var thick: Vector3 = Vector3.ONE if pouring[i] else Vector3(1, 0.001, 1)
		if seconds <= 0.0:
			_leaves[i].position.y = high
			_rush[i].volume_db = loud
			_falls[i].scale = thick
			_falls[i].visible = pouring[i]
			continue
		_falls[i].show()
		var slide: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		slide.tween_property(_leaves[i], "position:y", high, seconds)
		slide.tween_method(func(share: float) -> void: _rush[i].volume_db = linear_to_db(share),
				db_to_linear(_rush[i].volume_db), db_to_linear(loud), seconds)
		slide.tween_property(_falls[i], "scale", thick, seconds)
		slide.chain().tween_callback(func() -> void: _falls[i].visible = pouring[i])
