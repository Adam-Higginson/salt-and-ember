class_name DayRowing
extends Node3D
## Daylight launch for First Voyage. The island handles repair, prompts and saving.

signal aboard_changed(value: bool)

# West of the stream, with the stern in wading depth. The channel only cuts
# through Island/Wall here. All the other clearance circles still apply.
const BERTH: Vector3 = Vector3(-16.7, 0.0, 3.7)
const BEACH: Vector3 = Vector3(-16.7, 0.0, 8.3)
const ISLAND: Vector3 = Vector3(-48.0, 0.0, -52.0)
const ISLAND_BERTH: Vector3 = Vector3(-48.0, 0.0, -39.0)
const JETTY: Vector3 = Vector3(-48.0, 1.15, -42.0)
const WEST: Vector3 = Vector3(-72.1,0,72.15)
const WEST_PIER: Vector3 = Vector3(-68.43, 1.39, 70.16)
const WEST_LAUNCH: float = 0.91
const VILLAGE := Vector3(35.36,0,6.68)
const PIER := Vector3(37.8,1.16,6.2)
const RANGE: float = 215.0

## Standalone rowing practice still starts in the fishing cove.
var island_landing: Vector3 = JETTY
var west_enabled: bool = false
var west_berth_heading: float = WEST_LAUNCH
var west_launch_heading: float = WEST_LAUNCH
var aboard: bool = false
var _player: Player3D
var _wall: KeepClear
var _rocks: Array[KeepClear] = []
var _chalk: Array[KeepClear] = []
var _sea: Sea
var _wake: BoatWake
var _sky: VoyageSky
var _terrain: Terrain3D
var _walking_camera: Camera3D
var _walking_mode: Node.ProcessMode
var _last: Vector3
var _island_mooring: bool = false
var village_enabled := false
var _village_mooring := false
var _west_mooring: bool = false

@onready var boat: Rowboat = $Rowboat
@onready var _rower: RowerFigure = $Rowboat/Rower
@onready var _clem: Node3D = $Rowboat/Clem
@onready var _camera: FollowCamera = $Camera
@onready var _pole: Node3D = $Rowboat/BowPole


func _ready() -> void:
	process_physics_priority = 10
	_pole.hide()
	for twin: Node3D in [_rower, _clem]:
		twin.visibility_changed.connect(_rest_if_hidden.bind(twin))
	_rower.hide()
	_clem.hide()
	_moor(false, west_enabled)


func _physics_process(delta: float) -> void:
	if not aboard:
		if not is_equal_approx(boat.heading, _departure_heading()):
			boat.heading = _departure_heading()
			boat.ride()
		return
	if _wake != null:
		_light_wake()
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
	# The outer tide builds gradually. The hard limit still guards bad saves.
	if near_limit():
		var inland: Vector2 = _inland()
		var strength: float = smoothstep(RANGE - 24.0, RANGE, inland.length())
		boat.velocity += inland.normalized() * strength * 6.0 * delta
	_last = boat.global_position
	RowingGreybox.centre_sea_under(_sea, boat)


func setup(world: Node3D) -> void:
	_player = world.get_node("Player") as Player3D
	_wall = world.get_node("Island/Wall") as KeepClear
	_sea = world.get_node("SeaSurface") as Sea
	_terrain = world.get_node("Island/Terrain") as Terrain3D
	# Leave room for a broadside hull along the rock and the end of the jetty.
	var island_wall: KeepClear = KeepClear.new()
	island_wall.radius = 12.0
	add_child(island_wall)
	island_wall.global_position = ISLAND
	_rocks.append(island_wall)
	for child: Node in world.get_node("SeaStacks").get_children():
		if child is KeepClear:
			_rocks.append(child as KeepClear)
	for path: String in ["Buoy/Wall", "ChainFoot", "Promenade/BoatClearance",
			"SideJobs/PotRock/Wall"]:
		var rock: KeepClear = world.get_node_or_null(path) as KeepClear
		if rock != null:
			_rocks.append(rock)


## A separate foam material keeps the storm boat's colour and spray intact.
func add_wake(sky: VoyageSky) -> void:
	_sky = sky
	_wake = (preload("res://scenes/prototype/weather/boat_wake.tscn")
			as PackedScene).instantiate() as BoatWake
	_wake.half_width = 0.86
	_wake.stern_distance = 1.04
	_wake.spread = 0.34
	_wake.spacing = 0.16
	var foam := _wake.material.duplicate() as ShaderMaterial
	foam.render_priority = 5
	foam.set_shader_parameter(&"opacity", 0.97)
	foam.set_shader_parameter(&"lift", 0.065)
	foam.set_shader_parameter(&"churn", 1.0)
	_wake.material = foam
	_wake.set_process(false)
	boat.add_child(_wake)


func _light_wake() -> void:
	var foam: ShaderMaterial = _wake.material
	foam.set_shader_parameter(&"sun_direction", _sky.towards_light())
	foam.set_shader_parameter(&"foam_color", Color(0.97, 0.99, 1).lerp(Color("626882"), _sky.dark))
	foam.set_shader_parameter(&"warm_color", Color(1, 0.95, 0.86).lerp(Color("787397"), _sky.dark))


## The two chalk arms project beyond the old island circle. Keep the channel
## between them open all the way to the berth, including on the return trip.
func protect_chalk_shore() -> void:
	if not _chalk.is_empty():
		return
	for bank: Vector3 in [Vector3(-9.6, 3.9, 5.9), Vector3(-7.3, 4.3, 8.95),
			Vector3(3.65, 2.97, 13.1), Vector3(5.9, 4.0, 12.28), Vector3(10.25, 4.1, 10.2)]:
		var wall := KeepClear.new()
		add_child(wall)
		wall.global_position = ISLAND + Vector3(bank.x, 0.0, bank.z)
		wall.radius = bank.y
		_chalk.append(wall)
		_rocks.append(wall)


func can_board() -> bool:
	if _village_mooring:
		return not aboard and _player.global_position.distance_to(PIER) < 2.8
	return not aboard and _in_reach(_island_mooring, _west_mooring)


func _in_reach(island: bool, west: bool = false) -> bool:
	if west:
		return _player.global_position.distance_to(WEST) <= 4.8
	if island:
		return _player.global_position.distance_to(ISLAND_BERTH) <= 4.2
	return _player.global_position.distance_to(BERTH) <= 3.1


## A swimmer who crossed without the boat can call it to this shore.
func can_recall() -> bool:
	if aboard or can_board():
		return false
	if not _island_mooring and _by_jetty():
		return true
	if not _west_mooring and west_enabled and _in_reach(false,true):
		return true
	return (_island_mooring or _west_mooring or _village_mooring) and (_in_reach(false) or
			_player.global_position.distance_to(BEACH) <= 4.5)


func _by_jetty() -> bool:
	return _in_reach(true) or _player.global_position.distance_to(island_landing) <= 4.5


func recall() -> void:
	if can_recall():
		_moor(_by_jetty(), west_enabled and _in_reach(false,true))


func board() -> bool:
	if not can_board():
		return false
	# Keep the broadside facing the beach through the last repair. Turn
	# into the safe channel on the cut to the rowing camera.
	if _village_mooring or (_island_mooring and village_enabled):
		boat.heading = 0.16 if _village_mooring else -2.88
		boat.ride()
		boat.reset_physics_interpolation()
	if _west_mooring:
		boat.heading = west_launch_heading
		boat.ride()
		boat.reset_physics_interpolation()
	_embark()
	boat.velocity = Rowboat.forward_of(boat.heading) * 1.8
	return true


func near_limit() -> bool:
	return aboard and _inland().length() >= RANGE - 24.0


func _inland() -> Vector2:
	var offset: Vector3 = _wall.global_position - boat.global_position
	return Vector2(offset.x, offset.z)


func near_island() -> bool:
	return aboard and boat.global_position.distance_to(ISLAND) <= 18.0


func at_island() -> bool:
	return not aboard and _island_mooring


func near_west() -> bool:
	return west_enabled and aboard and boat.global_position.distance_to(WEST) < 8.5


func at_west() -> bool:
	return not aboard and _west_mooring


func near_village() -> bool:
	var here := boat.global_position
	return village_enabled and aboard and here.x < 36.1 and here.z <= VILLAGE.z + 1.0 \
			and here.distance_to(VILLAGE) < 8.5


func at_village() -> bool:
	return not aboard and _village_mooring


func can_land() -> bool:
	return near_village() or near_west() or near_island() or (aboard and boat.global_position.distance_to(BERTH) <= 7.0)


func land() -> bool:
	if not can_land():
		return false
	_disembark(near_island(), near_west(), near_village())
	return true


func recover() -> void:
	if aboard:
		_disembark(false, west_enabled)


func _disembark(island: bool, west: bool, village: bool = false) -> void:
	_moor(island,west,village)
	RowingGreybox.centre_sea_under(_sea, boat)
	if village:
		_player.global_position = PIER
		_player.face_towards(PIER + Vector3.BACK)
	elif island:
		_player.global_position = island_landing
		_player.face_towards(ISLAND)
	elif west:
		_player.global_position = WEST_PIER
		_player.face_towards(WEST_PIER + Vector3.RIGHT)
	else:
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
	return {
		"village_mooring": at_village(), "aboard": aboard, "island_mooring": at_island(), "west_mooring": at_west(),
		"x": here.x, "z": here.z, "heading": boat.heading,
	}


func restore(data: Dictionary) -> void:
	if not data.get("aboard", false):
		var island: bool = data.get("island_mooring", false)
		var west: bool = west_enabled and not island and data.get("west_mooring", true)
		var village: bool = data.get("village_mooring", false)
		if aboard:
			_disembark(island,west,village)
		else:
			_moor(island,west,village)
		return
	if _wake != null:
		_wake.clear_trail()
	var x: float = data.get("x", BERTH.x)
	var z: float = data.get("z", BERTH.z)
	var here: Vector3 = Vector3(x, 0.0, z)
	# An older voyage may have stopped in the footprint of a new rock.
	# Stay aboard at this island instead of sending the twins back home.
	for bank: KeepClear in _chalk:
		if here.distance_to(bank.global_position) < bank.radius - 0.001:
			here = ISLAND_BERTH
			break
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


# The twins are only in the boat for a crossing. Out of sight they needn't breathe or hold the oars.
func _rest_if_hidden(twin: Node3D) -> void:
	twin.process_mode = Node.PROCESS_MODE_INHERIT if twin.is_visible_in_tree() \
			else Node.PROCESS_MODE_DISABLED


func _set_aboard(value: bool) -> void:
	if _wake != null:
		_wake.set_process(value)
		if value:
			_wake.material.set_shader_parameter(&"calm_pools", _sea._calm_pools())
		else:
			_wake.clear_trail()
	aboard = value
	boat.controls_enabled = value
	_rower.visible = value
	_clem.visible = value
	aboard_changed.emit(value)


func _departure_heading() -> float:
	if _village_mooring:
		return PI
	# Aim for the water between the two western stacks on the way home.
	if _island_mooring:
		return 2.69 if west_enabled else -2.2
	return west_berth_heading if _west_mooring else 0.0


func _moor(island: bool = false, west: bool = false, village: bool = false) -> void:
	_village_mooring = village
	_island_mooring = island
	_west_mooring = west
	boat.global_position = VILLAGE if village else (WEST if west else (ISLAND_BERTH if island else BERTH))
	boat.heading = _departure_heading()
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
