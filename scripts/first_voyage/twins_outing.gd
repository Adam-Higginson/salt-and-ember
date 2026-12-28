extends Node
## Share the walk home, then let each twin choose the way down to the boat.
## The village still owns the day. Resting or finding the leak ends the outing.

signal guidance_ended

const Guide = preload("res://scripts/first_voyage/hideout_guide.gd")
const HomeShelf = preload("res://scripts/first_voyage/home_shelf/home_shelf.gd")
const Planting = preload("res://scripts/first_voyage/bay_planting.gd")
const Den = preload("res://scripts/first_voyage/twins_den.gd")
const CAN = preload("res://scenes/prototype/people/watering_can.tscn")
const STOOL = preload("res://scenes/prototype/dressing/nells_stool.tscn")
const HUT_TIME: float = 32.0

enum Leg { FREE, UP_TO_HUT, AT_HUT, DOWN_TO_WATER, AT_WATER }

var active: bool:
	get:
		return _leg != Leg.FREE

var visited_hut: bool = false
var guiding: bool:
	get:
		return active and not visited_hut and not _skipped_hut

var _guide: Guide = Guide.new()
var _skipped_hut: bool = false
var _welcomed: bool = false
var _leg: Leg = Leg.FREE
var _days: VoyageDays
var _clem: Crewmate
var _walker: GroundWalker
var _player: Player3D
var _home: HomeShelf
var _den: HutPoints
var _bailer: HeldProp
var _usual_speed: float
var _usual_space: float
var _rounding: bool
var _left: float


func setup(days: VoyageDays, twin: Crewmate, player: Player3D, home: HomeShelf) -> void:
	_days = days
	_clem = twin
	_walker = twin.get_node(^"Walker") as GroundWalker
	_player = player
	_home = home
	_den = home.shelf.points
	_guide.setup(player, twin, _walker, home)
	_days.clock.skipped.connect(_on_skipped)
	# Seat is a placement mark on the otherwise bare deck.
	var stool: Node3D = STOOL.instantiate() as Node3D
	stool.position = _den.point(&"Seat").position.slide(Vector3.UP)
	_den.add_child(stool)


## Take over the opening's loan without a frame of ordinary timetable in between.
func begin(opening: Object) -> void:
	var first: PackedVector3Array = _walker.remaining()
	_borrow()
	_days.village.give_back(RowingMate.WHO, opening)
	_days.clock.resume(opening)
	_leg = Leg.UP_TO_HUT
	var start: Vector3 = _clem.global_position if first.is_empty() else first[-1]
	first.append_array(_days.village.paths.route_in_world(start, _fork()))
	first.append_array(_hut_path())
	_walker.walk_via(first)


func _borrow() -> void:
	_days.clock.pause(self)
	_days.village.lend(RowingMate.WHO, self)
	_walker.stop()
	_usual_speed = _walker.speed
	_usual_space = _walker.personal_space
	_walker.personal_space = 0.0
	_rounding = false
	_walker.speed = _walker.lead_run_speed
	visited_hut = false
	_skipped_hut = false
	_welcomed = false
	_guide.restore({})
	# A small second bucket. The one catching the roof leak stays where it is.
	_bailer = CAN.instantiate() as HeldProp
	_bailer.name = "Bailer"
	_bailer.get_node(^"Model").free()
	var bucket: MeshInstance3D = _days.village.get_parent().get_node(
			^"ShrineWood/Hideout/Shelter/Bucket").duplicate() as MeshInstance3D
	bucket.scale = Vector3(0.28, 0.23, 0.28)
	bucket.position = Vector3.UP * 0.115
	_bailer.add_child(bucket)
	var loop: MeshInstance3D = MeshInstance3D.new()
	var hoop: TorusMesh = TorusMesh.new()
	hoop.inner_radius = 0.1275
	hoop.outer_radius = 0.1525
	loop.mesh = hoop
	loop.material_override = bucket.material_override
	loop.rotation.x = PI * 0.5
	loop.position.y = _bailer.grip.position.y - 0.14
	_bailer.add_child(loop)
	_bailer.position = _den.point(&"Seat").position.slide(Vector3.UP) + Vector3.UP * 0.41
	_den.add_child(_bailer)


func _fork() -> Vector3:
	var turn: Vector2 = Planting.WOOD_PATH[0]
	return BayFrame.point(turn.x, turn.y, 11.6)


func _hut_path() -> PackedVector3Array:
	var path: PackedVector3Array = PackedVector3Array()
	for i: int in range(Planting.HUT_PATH.find(Planting.WOOD_PATH[0]) + 1,
			Planting.HUT_PATH.size()):
		var step: Vector2 = Planting.HUT_PATH[i]
		path.append(BayFrame.point(step.x, step.y, Den.ENTRY.y))
	path.append(Den.ENTRY)
	path.append(_den.to_global(Vector3(-1.15, 0, 2.22)))
	path.append(_den.to_global(Vector3(-1.15, 0, 0.85)))
	path.append(_den.point(&"ClemStands").global_position)
	return path


func nearby() -> bool:
	return active and _clem.global_position.distance_to(_player.global_position) < RowingMate.IN_CALL


func _physics_process(delta: float) -> void:
	if not active:
		return
	# The den sits over a steep bank. A walker seeing terrain a metre below
	# can't step onto the boards. Follow the same sloping stair as the player.
	var local: Vector3 = _den.to_local(_clem.global_position)
	if absf(local.x) < 3.0 and local.z >= -1.5 and local.z < 4.3:
		var stairs: float = clampf((local.z - 2.28) * 0.776, 0.0, 1.5)
		_clem.global_position.y = maxf(_clem.global_position.y, Den.CENTRE.y - stairs)
	if guiding:
		_check_destination()
	if _walker.is_walking and _leg in [Leg.UP_TO_HUT, Leg.DOWN_TO_WATER]:
		_step_around_player()
	match _leg:
		Leg.UP_TO_HUT:
			if _walker.is_walking:
				if guiding:
					_guide.tick(delta)
			else:
				_guide.finish()
				_leg = Leg.AT_HUT
				_home.clem.at_home = true
				_left = HUT_TIME
		Leg.AT_HUT:
			if guiding:
				# A detour shouldn't cost the player the moment of coming home together.
				return
			if not _welcomed and visited_hut and nearby():
				_welcomed = true
				_clem.head.say("In here! Where did we put that bailer?")
			if _skipped_hut or _player.global_position.distance_to(Den.CENTRE) > 11.0:
				_left = minf(_left, 4.0)
			_left -= delta
			if _left <= HUT_TIME - 7.0 and _left + delta > HUT_TIME - 7.0 \
					and _left > 5.0 and nearby() and visited_hut:
				_clem.face_towards(DayRowing.WEST)
				_clem.head.say("Look down past the bridge. Our boat’s still there!")
			if _left < 4.0 and _home.clem.at_home:
				_home.clem.leave()
				if nearby() and visited_hut:
					_clem.head.say("I’ll take the steps. Bet you know a quicker way down!")
				_walker.walk_to_point(_den.to_global(Vector3(0.88, 0, 0.1)),
						_den.global_basis.z)
			if _left < 2.0 and _left + delta >= 2.0:
				_clem.face_towards(_bailer.global_position)
				_bailer.take(_clem.get_node(^"Model/Character") as CharacterModel)
			if _left <= 0.0:
				_leg = Leg.DOWN_TO_WATER
				var path: PackedVector3Array = _hut_path()
				path.remove_at(path.size() - 1)
				path.reverse()
				path.append_array(_days.village.paths.route_in_world(_fork(), RowingMate.AT_WEST))
				_walker.walk_via(path, DayRowing.WEST - RowingMate.AT_WEST)
		Leg.DOWN_TO_WATER:
			if not _walker.is_walking:
				_leg = Leg.AT_WATER
				if nearby():
					_clem.head.say("Give us a hand, would you?")


# The directed walker doesn't use the village's avoidance. Steer round a player
# standing on the path, even when they are standing exactly on a waypoint.
func _step_around_player() -> void:
	var here: Vector3 = _clem.global_position
	var gap: Vector3 = _player.global_position - here
	if absf(gap.y) > 1.6 or gap.length() > 2.0:
		_rounding = false
		return
	if _rounding:
		return
	var path: PackedVector3Array = _walker.remaining()
	var ahead: Vector3 = (path[0] - here).slide(Vector3.UP).normalized()
	var right: Vector3 = ahead.cross(Vector3.UP)
	var offset: float = right.dot(gap)
	if absf(offset) > 0.65 or ahead.dot(gap) < 0.2 or ahead.dot(gap) > 1.55:
		return
	var around: Vector3 = here + gap.slide(Vector3.UP)
	for side: float in [-1.0, 1.0] if offset > 0.0 else [1.0, -1.0]:
		var step: Vector3 = around + right * side * 0.76
		if _walker.is_way_clear(step):
			while path.size() > 1 and (path[0] - around).dot(ahead) < 0.35:
				path.remove_at(0)
			path.insert(0, step)
			_walker.walk_via(path)
			_rounding = true
			return


func _check_destination() -> void:
	var here: Vector3 = _player.global_position
	# A player at the foot of the crag can be directly below the deck.
	if here.distance_to(Den.CENTRE) < 4.2 and here.y >= Den.ENTRY.y:
		visited_hut = true
	elif here.distance_to(DayRowing.WEST) < 13.0 and here.y < 4.0:
		_skipped_hut = true
	else:
		return
	if _leg == Leg.UP_TO_HUT:
		_guide.finish()
	guidance_ended.emit()


func _on_skipped(_from: float, _to: float) -> void:
	discovered()


func discovered() -> void:
	if not active:
		return
	_guide.finish()
	_leg = Leg.FREE
	if _home.clem.at_home:
		_home.clem.leave()
	_walker.stop()
	_walker.speed = _usual_speed
	_walker.personal_space = _usual_space
	_bailer.drop()
	_bailer.queue_free()
	_days.clock.resume(self)
	_days.village.give_back(RowingMate.WHO, self)


## Keep just the unwalked part, including the spur which isn't in the village network.
func snapshot() -> Dictionary:
	if not active:
		return {}
	var feet: Vector3 = _clem.global_position
	var route: Array = []
	for point: Vector3 in _walker.remaining():
		route.append([point.x, point.y, point.z])
	return {"leg": _leg, "feet": [feet.x, feet.y, feet.z], "yaw": _clem.rotation.y,
			"route": route, "guide": _guide.snapshot(), "left": _left, "visited": visited_hut,
			"bypassed": _skipped_hut, "welcomed": _welcomed}


func restore(data: Dictionary) -> void:
	discovered()
	visited_hut = false
	_skipped_hut = false
	var stage: int = data.get("leg", 0)
	var feet: Array = data.get("feet", [])
	if stage < Leg.UP_TO_HUT or stage > Leg.AT_WATER or feet.size() != 3:
		return
	_borrow()
	_leg = stage as Leg
	_left = data.get("left", HUT_TIME)
	visited_hut = data.get("visited", false)
	_skipped_hut = data.get("bypassed", _leg >= Leg.DOWN_TO_WATER)
	_welcomed = data.get("welcomed", false)
	_clem.global_position = _vector(feet)
	_clem.rotation.y = data.get("yaw", 0.0)
	_clem.reset_physics_interpolation()
	_home.clem.at_home = _leg == Leg.AT_HUT and _left >= 4.0
	if _leg >= Leg.DOWN_TO_WATER or (_leg == Leg.AT_HUT and _left < 2.0):
		_bailer.hold_now(_clem.get_node(^"Model/Character") as CharacterModel)
	var path: PackedVector3Array = PackedVector3Array()
	for point: Array in data.get("route", []):
		path.append(_vector(point))
	if not path.is_empty():
		_walker.walk_via(path)
	if guiding and _leg == Leg.UP_TO_HUT:
		var progress: Dictionary = data.get("guide", {})
		_guide.restore(progress)


func _vector(point: Array) -> Vector3:
	var x: float = point[0]
	var y: float = point[1]
	var z: float = point[2]
	return Vector3(x, y, z)
