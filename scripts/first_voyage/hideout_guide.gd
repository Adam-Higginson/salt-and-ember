extends RefCounted
## The walk to the den belongs to both twins. The village route stays intact
## when they stop to look at something or the player cuts across a bend.

const HomeShelf = preload("res://scripts/first_voyage/home_shelf/home_shelf.gd")
const FIRST_TURN: Vector3 = Vector3(-12.8, 39.2, 67)
const MILL: Vector3 = Vector3(-10.8, 26.4, 42.3)
const CROSSING: Vector3 = Vector3(-14.3, 26.5, 47.9)
const GATE: Vector3 = Vector3(-21.8, 26.4, 59.5)
const WOOD: Vector3 = Vector3(-37.9, 21.5, 73)
const FORK: Vector3 = Vector3(-49, 13.6, 105.2)
const LEAD: float = 5.8
const GIVE_ROOM: float = 8.5
const LINGER: float = 10.0

var _player: Player3D
var _clem: Crewmate
var _walker: GroundWalker
var _home: HomeShelf
var _seen: Dictionary = {}
var _quiet: float = 0.0
var _waiting: float = 0.0
var _parted: bool = false
var _behind: bool = false
var _steers: bool = false


func setup(player: Player3D, clem: Crewmate, walker: GroundWalker, home: HomeShelf) -> void:
	_player = player
	_clem = clem
	_walker = walker
	_home = home


func tick(delta: float) -> void:
	_quiet = maxf(0.0, _quiet - delta)
	var here: Vector3 = _clem.global_position
	var gap: Vector3 = _player.global_position - here
	var distance: float = gap.length()
	# As on the original walk to Nell's, the first manual orbit takes over.
	# No steering back towards Clem if the player turns off the path.
	var rig: CameraRig = _player.camera_rig
	_steers = _steers or rig.is_steered()
	if not _steers and distance > 2.2 and distance < GIVE_ROOM \
			and _player.travel.normalized().dot(-gap.normalized()) > 0.28:
		# Follow the same arc per metre on the switchback above the mill.
		var stride: float = clampf(_player.travel.length() / _player.speed, 1.0,
				_player.sprint_factor)
		rig.follow_heading(-gap, delta * stride)
	# Give the player time to turn the camera before the first blind corner.
	if here.distance_to(FIRST_TURN) < 1.8 and not _seen.has("turn"):
		_seen["turn"] = true
		if distance > 4.0:
			_waiting = LINGER

	var ahead: bool = _took_shortcut(here, distance)
	# At the narrow bridge, taking the diagonal catches the player on the
	# near post. Pause on the bank so the turn is visible before crossing.
	if not _parted and not ahead and here.distance_to(CROSSING) < 0.5 \
			and distance > 2.0 and not _seen.has("crossing"):
		_seen["crossing"] = true
		_walker.pause_for(1.15, GATE)
	if _parted and distance < LEAD:
		_parted = false
	if ahead or distance < 4.5:
		_waiting = 0.0
	elif not _parted and _waiting <= 0.0 and distance > GIVE_ROOM:
		_waiting = LINGER
	if _waiting > 0.0:
		_waiting -= delta
		if _waiting <= 0.0:
			# If the player chose a different adventure, meet again at the hut.
			_parted = true
		else:
			_walker.pause_for(delta, _player.global_position)
			return

	var pace: float = _walker.lead_run_speed
	if ahead:
		pace = _player.speed * _player.sprint_factor
	elif not _parted:
		var walking: float = _player.velocity.slide(Vector3.UP).length()
		pace = clampf(walking + (LEAD - distance) * 1.2, 1.35,
				_player.speed * _player.sprint_factor)
	_walker.speed = move_toward(_walker.speed, pace, 7.0 * delta)
	if distance <= GIVE_ROOM and absf(gap.y) < 4.5:
		_landmarks(here, distance)
		_overtake(here, gap)


# The long loop by the mill passes almost under the lookout. Look ahead on
# the remaining trail, including height, before deciding who's in front.
func _took_shortcut(here: Vector3, distance: float) -> bool:
	if distance < 4.5:
		return false
	var previous: Vector3 = here
	for point: Vector3 in _walker.remaining():
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(
				_player.global_position, previous, point)
		if closest.distance_to(_player.global_position) < 3.5:
			return true
		previous = point
	return false


func _landmarks(here: Vector3, distance: float) -> void:
	if _quiet > 0.0 or _clem.head.is_busy():
		return
	var stone: HomeShelf.Finds.Source = _home.finds.source("amber")
	if here.distance_to(MILL) < 2.1:
		_notice("mill", "There’s the mill. Our gate’s across the water.", GATE)
	elif here.distance_to(stone.at) < 2.2 and _home.finds.is_there(stone):
		_notice("amber", "Hang on. What’s that shining by the gate?", stone.at)
	elif here.distance_to(GATE) < 2.0:
		_notice("gate", "Through here, past the garden.", WOOD)
	elif here.distance_to(WOOD) < 2.2:
		_notice("wood", "I can hear the falls from here.", FORK, 0.0)
	elif here.distance_to(FORK) < 2.4 and distance > 1.0:
		_notice("fork", "Up here! There’s our roof.", _home.shelf.points.global_position)


func _notice(id: String, words: String, look_at: Vector3, seconds: float = 1.35) -> void:
	if _seen.has(id):
		return
	_seen[id] = true
	_quiet = 4.5
	_clem.head.say(words)
	if seconds > 0.0:
		_walker.pause_for(seconds, look_at)


func _overtake(here: Vector3, gap: Vector3) -> void:
	if _seen.has("pass") or gap.length() > 5.0 or absf(gap.y) > 1.8:
		return
	var heading: Vector3 = (_walker.remaining()[0] - here).slide(Vector3.UP).normalized()
	var along: float = heading.dot(gap)
	if along < -0.75:
		_behind = gap.length() < 2.4
	elif along > 0.0 and gap.length() > 3.0:
		_behind = false
	elif _behind and along > 1.2:
		_seen["pass"] = true
		if _quiet <= 0.0 and not _clem.head.is_busy():
			_clem.head.say("Oi! I was going to show you that!")
			_quiet = 4.5


func finish() -> void:
	_walker.speed = _walker.lead_run_speed


func snapshot() -> Dictionary:
	return {"seen": _seen.duplicate(), "quiet": _quiet, "waiting": _waiting,
			"parted": _parted, "behind": _behind, "steers": _steers}


func restore(data: Dictionary) -> void:
	_seen = data.get("seen", {})
	_quiet = data.get("quiet", 0.0)
	_waiting = data.get("waiting", 0.0)
	_parted = data.get("parted", false)
	_behind = data.get("behind", false)
	_steers = data.get("steers", false)
