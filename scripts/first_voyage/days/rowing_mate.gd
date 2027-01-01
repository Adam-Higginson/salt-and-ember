class_name RowingMate
extends Node
## Clem and the boat. Clem comes rowing if they're by the boat when you take the oars, and
## goes back to their own day once you're both ashore at home. Otherwise you row alone: nobody
## is woken, waited for or fetched, and the boat is never shut to you.
##
## The timetable has Clem unless [member along] is set, when the boat has.

const WHO: StringName = &"Clem"
## Clem hears you take the oars from this far off, in metres.
const IN_CALL: float = 9.0
## Near enough for a word, in metres.
const NEAR: float = 12.0
## Left on Gull's Rest, Clem rows home once you're ashore and this far from the way there.
const LEFT_BEHIND: float = 45.0
const OUT_OF_THE_WAY: float = 25.0
const AT_WEST: Vector3 = Vector3(-65.5, 0.7, 72.0)
const AT_THE_COVE: Vector3 = DayRowing.BEACH + Vector3(1.23, 0.0, -3.1)
const ON_THE_JETTY: Vector3 = DayRowing.JETTY + Vector3(1.1, 0.0, -0.8)

## Whether Clem has come with the boat.
var along: bool = false
var bow_speaker := Speaker.new()

var _village: VillageDay
var _rowing: DayRowing
var _player: Player3D
var _clem: Crewmate
## Who sits in the bow, in the boat's own scene.
var _in_the_bow: Node3D
var _terrain: Terrain3D


func setup(world: Node3D, village: VillageDay, rowing: DayRowing) -> void:
	_village = village
	_rowing = rowing
	_player = world.get_node(^"Player") as Player3D
	_clem = world.get_node(^"Islanders/Twin") as Crewmate
	_in_the_bow = rowing.get_node(^"Rowboat/Clem") as Node3D
	bow_speaker.who = _clem.head.who
	bow_speaker.position.y = 1.15
	bow_speaker.listener = _in_the_bow
	_in_the_bow.add_child(bow_speaker)
	_terrain = world.get_node(^"Island/Terrain") as Terrain3D


func _physics_process(_delta: float) -> void:
	if along and _rowing.at_island() and _player.is_on_floor() \
			and _player.global_position.distance_to(DayRowing.ISLAND) > LEFT_BEHIND \
			and _is_unseen(DayRowing.BERTH) and _is_unseen(DayRowing.ISLAND_BERTH):
		bring_home()


## Called as you take the oars: Clem comes if they're here.
func ask_along() -> void:
	if not along and _rowing.can_board():
		along = would_come()


## Whether Clem would come if you took the oars now.
func would_come() -> bool:
	return along or (_village.is_about(WHO)
			and _clem.global_position.distance_to(_player.global_position) < IN_CALL)


## Puts Clem where [member along] and the boat say, whatever was so before: in the bow, on Gull's
## Rest, or back in their own day at home. Call it whenever either may have changed.
func place() -> void:
	_in_the_bow.visible = along and _rowing.aboard
	if not _in_the_bow.visible:
		bow_speaker.hush(true)
	if not along:
		_village.give_back(WHO, self)
		return
	_village.lend(WHO, self)
	if _rowing.aboard:
		_clem.head.hush(true)
		_clem.set_present(false)
		return
	var there: bool = _rowing.at_island()
	# A story that has Clem too has stood them where it wants them.
	if not _village.is_lent_to_others(WHO, self):
		_clem.set_present(true)
		var west: bool = _rowing.at_west()
		_clem.global_position = (_rowing.island_landing + (ON_THE_JETTY - DayRowing.JETTY)) if there else _on_the_ground(
				AT_WEST if west else AT_THE_COVE)
		_clem.face_towards(DayRowing.ISLAND if there else (
				DayRowing.WEST if west else DayRowing.BEACH))
		_clem.snap_turn()
		_clem.reset_physics_interpolation()
	if not there:
		along = false
		_village.give_back(WHO, self)


## Clem rows the boat back to the cove by themselves, out of your sight.
func bring_home() -> void:
	if not along or _rowing.aboard:
		return
	_rowing.restore({"aboard": false, "island_mooring": false})
	place()


## Hours went by with you at home and Clem on Gull's Rest: they rowed back in that time.
func come_home_overnight() -> void:
	if _rowing.at_island() \
			and _player.global_position.distance_to(DayRowing.ISLAND) > LEFT_BEHIND:
		bring_home()


## Whether Clem is by you, to talk to or to hear.
func is_here() -> bool:
	if along:
		return _rowing.aboard or _clem.global_position.distance_to(_player.global_position) < NEAR
	return _village.is_about(WHO) \
			and _clem.global_position.distance_to(_player.global_position) < NEAR


## Whether Clem is standing by you, not on their way past.
func is_standing_by(metres: float) -> bool:
	return is_here() and _clem.is_present() and not _village.is_walking(WHO) \
			and _clem.global_position.distance_to(_player.global_position) < metres


func _is_unseen(spot: Vector3) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return _player.global_position.distance_to(spot) > OUT_OF_THE_WAY \
			and (camera == null or not camera.is_position_in_frustum(spot))


func _on_the_ground(point: Vector3) -> Vector3:
	point.y = GroundSnap.height_at(_terrain, point.x, point.z) + 0.06
	return point
