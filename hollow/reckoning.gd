class_name Reckoning
extends Node
## The Hollow's fight in its own place, in three stages. First the duel as it
## was at the door. Then it puts out most of the lamps and goes, and comes back
## from whichever door knocks. Last there is one lamp, and it strikes twice.
##
## Losing begins the stage again and costs nothing: [method begin] takes over
## what a defeat does until it's over, and [GameOver] goes on from here.

signal stage_reached(stage: Act)
## The mask has fallen.
signal won
## You were beaten, and are about to begin this stage again.
signal fell

enum Act { DUEL, DOORS, LAST }

const Hollow = preload("res://hollow/hollow.gd")
const NightFlask = preload("res://scripts/night/night_flask.gd")
const REACH: HollowMove = preload("res://hollow/moves/reach.tres")
const SWEEP: HollowMove = preload("res://hollow/moves/sweep.tres")
const SLAM: HollowMove = preload("res://hollow/moves/slam.tres")
const POUNCE: HollowMove = preload("res://hollow/moves/pounce.tres")
## What it does in each stage, over and over: a run of blows, then it tires. Each stage brings
## in what's new by itself first.
const RUNS: Array[Array] = [
	[[REACH], [SWEEP], [SLAM], [REACH], [SLAM], [SWEEP]],
	[[POUNCE], [SWEEP], [SLAM], [POUNCE], [REACH]],
	[[REACH, SWEEP], [SLAM], [POUNCE], [SWEEP, REACH], [POUNCE], [REACH, SLAM]],
]
const TREAD_LEFT: AudioStream = preload("res://assets/audio/combat/footstep02.ogg")
const TREAD_RIGHT: AudioStream = preload("res://assets/audio/combat/footstep04.ogg")
## How long it is gone before a door knocks, the first time and after, and from the knock to
## its coming.
const GONE: float = 2.2
const GONE_AGAIN: float = 1.0
const KNOCK: float = 1.7
## How far behind you the other footsteps are.
const BEHIND: float = 2.6

## The damage that ends each stage but the last.
@export var ends: Array[int] = [120, 240]
## The most one opening can do in each stage, and after a perfect parry.
@export var opening_limits: Array[int] = [35, 24, 24]
@export var flipped_limits: Array[int] = [60, 40, 40]
## Where the player stands, and it, when a stage begins again.
@export var player_start: Vector3 = Vector3(0.0, 0.1, 5.0)
@export var foe_start: Vector3 = Vector3(0.0, 0.0, -2.5)

var stage: Act = Act.DUEL
## The door that last knocked, or -1.
var door: int = -1

var _player: Player3D
var _foe: Hollow
var _place: DrownedPlace
var _fighter: Duellist
var _running: bool = false
## Seconds until the next thing happens while it's away, or less than nothing.
var _wait: float = -1.0
var _knocked: bool = false
## Whether it has struck at you since it came to a door, and is done with it.
var _struck: bool = false
var _spent: bool = false
## Whether you were locked on to it when it last went.
var _was_locked: bool = false
# What you carried as this stage began: a try that's lost costs you nothing you drank.
var _carried: Dictionary = {}
# Whether the flask was still waiting for room in the bag then.
var _flask_was: int = 0
# How many times it has come in through a door, and the runs of blows since it last did.
var _visits: int = 0
var _tired: int = 0
var _stride: float = 0.0
var _left: bool = false
var _tread: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


func _ready() -> void:
	add_child(_tread)
	_tread.unit_size = 5.0
	_tread.volume_db = -5.0
	if AudioServer.get_bus_index(&"SFX") >= 0:
		_tread.bus = &"SFX"
	set_physics_process(false)


## Starts the fight between [param player] and [param foe] in [param place],
## which has already been entered.
func begin(player: Player3D, foe: Hollow, place: DrownedPlace) -> void:
	_player = player
	_foe = foe
	_place = place
	_fighter = player.get_node(^"Duellist") as Duellist
	_fighter.reset_woodland_duel(null, _start_again)
	_fighter.keeps_place = true
	_foe.cycle.state_changed.connect(_on_state_changed)
	_foe.died.connect(_on_died)
	_foe.ground = place.global_position
	_foe.ground_radius = DrownedPlace.EDGE
	_running = true
	set_physics_process(true)
	_reach(Act.DUEL)


func _physics_process(delta: float) -> void:
	if not _running:
		return
	# Going down lets go of the lock, which isn't the player letting go.
	if _foe.present and not _fighter.is_down:
		_was_locked = _player.lock_target == _foe
	if stage != Act.LAST and _foe.cycle.damage_taken >= ends[stage]:
		# You go on as fresh as you began.
		_fighter.hearts.refill()
		_reach(Act.DOORS if stage == Act.DUEL else Act.LAST)
	if _spent:
		# Not inside the blow that did it: the cycle is still changing state.
		_spent = false
		_send_away()
		_wait = GONE if _visits <= 1 else GONE_AGAIN
		_knocked = false
	if _foe.present:
		return
	_follow_behind(delta)
	_wait -= delta
	if _wait > 0.0:
		return
	if stage == Act.DOORS and not _knocked:
		_knocked = true
		door = _next_door()
		_place.knock(door)
		_wait = KNOCK
		return
	_visits += 1
	_tired = 0
	_come(_place.doorstep(door) if stage == Act.DOORS else _far_side())


# Locked on when it went: found again, the moment it shows itself.
func _come(spot: Vector3) -> void:
	_foe.come_from(spot)
	if _was_locked:
		(_player.get_node(^"LockOn") as LockOn).focus(_foe)


func _reach(next: Act) -> void:
	stage = next
	_carried = _player.toolbar.to_dict()
	_flask_was = Game.dialogue.value(NightFlask.POURED)
	_spent = false
	_struck = false
	_knocked = false
	_visits = 0
	_foe.cycle.hold_at = ends[stage] if stage != Act.LAST else 0
	var runs: Array[Array] = []
	runs.assign(RUNS[stage])
	_foe.take_up(runs)
	_foe.opening_limit = opening_limits[stage]
	_foe.cycle.flipped_limit = flipped_limits[stage]
	_foe.cycle.opening_limit = _foe.opening_limit
	_foe.scuttle_speed = [4.4, 7.5, 6.0][stage]
	_place.beat(stage == Act.LAST)
	_place.gather_doors(stage == Act.DOORS)
	match stage:
		Act.DUEL:
			_place.leave_lit(DrownedPlace.LAMP_COUNT)
		Act.DOORS:
			_send_away()
			_place.leave_lit(4, 2.4)
			_place.rise(0.8)
			_wait = 5.0
		Act.LAST:
			_send_away()
			_place.leave_lit(1, 2.4)
			_place.rise(0.4)
			_wait = 3.6
	stage_reached.emit(stage)


func _send_away() -> void:
	_foe.vanish()


# Beaten: the same stage from its beginning, with nothing lost.
func _start_again() -> void:
	fell.emit()
	_fighter.reset_woodland_duel(null, _start_again)
	_foe.cycle.reset(0 if stage == Act.DUEL else ends[stage - 1])
	_player.global_position = _place.to_global(player_start)
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_player.toolbar.restore(_carried)
	if Game.dialogue.value(NightFlask.POURED) != _flask_was:
		Game.dialogue.set_flag(NightFlask.POURED, _flask_was)
	_player.give_missing_tools()
	_player.toolbar.select_knife()
	var toward: Vector3 = _place.to_global(foe_start)
	_player.face_towards(toward)
	_player.camera_rig.look_along(toward - _player.global_position)
	_reach(stage)
	if stage == Act.DUEL:
		_come(toward)
		_foe.unfolding = Hollow.REVEAL - 1.0
	else:
		_wait = 2.4


# It comes to a door for one run of blows the first time, and two after that.
func _on_state_changed(state: CrabCycle.State) -> void:
	if stage != Act.DOORS or not _foe.present:
		return
	if state == CrabCycle.State.ATTACK:
		_struck = true
	elif state in [CrabCycle.State.WINDUP, CrabCycle.State.IDLE] and _struck:
		_struck = false
		_tired += 1
		_spent = _tired >= mini(_visits, 2)


func _on_died() -> void:
	_running = false
	set_physics_process(false)
	_fighter.reset_woodland_duel(null)
	_fighter.keeps_place = false
	_place.beat(false)
	_place.leave_lit(DrownedPlace.LAMP_COUNT, 6.0)
	_place.gather_doors(false)
	_place.shatter()
	won.emit()


# Never one you're looking at, nor the same one twice.
func _next_door() -> int:
	var looking: Vector3 = -_player.camera_rig.camera.global_basis.z
	var least: float = INF
	var found: int = 0
	for i: int in _place.door_count():
		var way: Vector3 = Duellist.flat_direction(_player.global_position, _place.doorstep(i))
		if i != door and way.dot(looking) < least:
			least = way.dot(looking)
			found = i
	return found


# From the lamp left burning, across the dark.
func _far_side() -> Vector3:
	var away: Vector3 = _player.global_position - _place.global_position
	away.y = 0.0
	var way: Vector3 = -away.normalized() if away.length() > 1.0 else Vector3.BACK
	return _place.global_position + way * (DrownedPlace.EDGE - 1.0)


# While it is out there, something heavier walks when you walk.
func _follow_behind(delta: float) -> void:
	if Vector2(_player.velocity.x, _player.velocity.z).length() < 0.6:
		_stride = maxf(_stride, 0.3)
		return
	_stride -= delta
	if _stride > 0.0:
		return
	_left = not _left
	_stride = 0.44 if _left else 0.58
	_tread.stream = TREAD_LEFT if _left else TREAD_RIGHT
	_tread.pitch_scale = 0.62 if _left else 0.55
	_tread.global_position = _player.global_position - _player.facing * BEHIND
	_tread.play()
