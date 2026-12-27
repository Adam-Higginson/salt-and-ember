class_name DayRowing
extends Node3D
## Daylight launch for First Voyage. The island handles repair, prompts and saving.

signal aboard_changed(value: bool)

# West of the stream, with the stern in wading depth. The channel only cuts
# through Island/Wall here. All the other clearance circles still apply.
const BERTH: Vector3 = Vector3(-16.7, 0.0, 3.7)
const BEACH: Vector3 = Vector3(-16.7, 0.0, 8.3)
const RANGE: float = 215.0

var aboard: bool = false
var _player: Player3D
var _wall: KeepClear
var _rocks: Array[KeepClear] = []
var _sea: Sea
var _terrain: Terrain3D
var _walking_camera: Camera3D
var _walking_mode: Node.ProcessMode
var _last: Vector3

@onready var boat: Rowboat = $Rowboat
@onready var _rower: RowerFigure = $Rowboat/Rower
@onready var _clem: Node3D = $Rowboat/Clem
@onready var _camera: FollowCamera = $Camera
@onready var _pole: Node3D = $Rowboat/BowPole


func _ready() -> void:
	process_physics_priority = 10
	_pole.hide()
	_rower.hide()
	_clem.hide()
	_moor()


func _physics_process(_delta: float) -> void:
	if not aboard:
		if not is_zero_approx(boat.heading):
			boat.heading = 0.0
			boat.ride()
		return
	# The boat is not a physics body. Reject only the blocked component,
	# letting a glancing stroke slide along the shore.
	for rock: KeepClear in _rocks:
		rock.hold_off(boat)
	var here: Vector3 = boat.global_position
	if not _safe(here):
		if _safe(Vector3(_last.x, here.y, here.z)):
			here.x = _last.x
			boat.velocity.x = 0.0
		elif _safe(Vector3(here.x, here.y, _last.z)):
			here.z = _last.z
			boat.velocity.y = 0.0
		else:
			here = _last
			boat.velocity = Vector2.ZERO
		boat.global_position = here
		boat.ride()
	_last = boat.global_position
	RowingGreybox.centre_sea_under(_sea, boat)


func setup(world: Node3D) -> void:
	_player = world.get_node("Player") as Player3D
	_wall = world.get_node("Island/Wall") as KeepClear
	_sea = world.get_node("SeaSurface") as Sea
	_terrain = world.get_node("Island/Terrain") as Terrain3D
	for child: Node in world.get_node("SeaStacks").get_children():
		if child is KeepClear:
			_rocks.append(child as KeepClear)
	for path: String in ["Buoy/Wall", "ChainFoot", "Promenade/BoatClearance",
			"SideJobs/PotRock/Wall"]:
		var rock: KeepClear = world.get_node_or_null(path) as KeepClear
		if rock != null:
			_rocks.append(rock)


func can_board() -> bool:
	return not aboard and _player.global_position.distance_to(BERTH) <= 3.1


func board() -> bool:
	if not can_board():
		return false
	_embark()
	boat.velocity = Vector2(0.0, -1.8)
	return true


func can_land() -> bool:
	return aboard and boat.global_position.distance_to(BERTH) <= 3.0


func land() -> bool:
	if not can_land():
		return false
	recover()
	return true


func recover() -> void:
	if not aboard:
		return
	_moor()
	RowingGreybox.centre_sea_under(_sea, boat)
	_player.global_position = BEACH + Vector3.UP * (
			GroundSnap.height_at(_terrain, BEACH.x, BEACH.z) + 0.08)
	_player.reset_physics_interpolation()
	_player.velocity = Vector3.ZERO
	_player.process_mode = _walking_mode
	_player.controls_enabled = true
	_player.show()
	_camera.current = false
	_camera.process_mode = Node.PROCESS_MODE_DISABLED
	if is_instance_valid(_walking_camera):
		_walking_camera.make_current()
	_set_aboard(false)


func snapshot() -> Dictionary:
	var here: Vector3 = boat.global_position
	return {"aboard": aboard, "x": here.x, "z": here.z, "heading": boat.heading}


func restore(data: Dictionary) -> void:
	if not data.get("aboard", false):
		recover()
		return
	var x: float = data.get("x", BERTH.x)
	var z: float = data.get("z", BERTH.z)
	var here: Vector3 = Vector3(x, 0.0, z)
	var yaw: float = data.get("heading", 0.0)
	boat.global_position = here if _safe(here) else BERTH
	boat.heading = yaw if is_finite(yaw) else 0.0
	boat.velocity = Vector2.ZERO
	boat.ride()
	boat.reset_physics_interpolation()
	if not aboard:
		_embark()
	_last = boat.global_position


func _embark() -> void:
	_last = boat.global_position
	_walking_mode = _player.process_mode
	_walking_camera = get_viewport().get_camera_3d()
	_player.controls_enabled = false
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.hide()
	_camera.process_mode = Node.PROCESS_MODE_INHERIT
	_camera.make_current()
	_set_aboard(true)


func _set_aboard(value: bool) -> void:
	aboard = value
	boat.controls_enabled = value
	_rower.visible = value
	_clem.visible = value
	aboard_changed.emit(value)


func _moor() -> void:
	boat.global_position = BERTH
	boat.heading = 0.0
	boat.velocity = Vector2.ZERO
	boat.ride()
	boat.reset_physics_interpolation()


func _safe(here: Vector3) -> bool:
	if not here.is_finite():
		return false
	var point: Vector2 = Vector2(here.x, here.z)
	var centre: Vector3 = _wall.global_position
	var radius: float = point.distance_to(Vector2(centre.x, centre.z))
	if radius > RANGE:
		return false
	# Check all around the hull, including the headlands outside the circle.
	if radius < _wall.radius + 20.0:
		for side: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var sample: Vector2 = point + side * boat.half_size.y
			if GroundSnap.height_at(_terrain, sample.x, sample.y) > -0.08:
				return false
	if radius < _wall.radius:
		if here.z > BERTH.z or absf(here.x - BERTH.x) > 1.4:
			return false
	for rock: KeepClear in _rocks:
		var at: Vector3 = rock.global_position
		if point.distance_to(Vector2(at.x, at.z)) < rock.radius - 0.001:
			return false
	return true
