class_name FishTug
extends Node3D
## The tug of war with a big fish on the chain (#873): [FishFight] has the rules, and this
## moves the fish, the player and the hook to match. Nothing on screen explains it: the
## fish, the spray, the chain and the controller do. [Grapple] starts it and hears how it
## ends.

signal landed(item: Item)
signal lost

const CLIPS: Dictionary[StringName, String] = {
	&"Fish_Brace": "res://assets/placeholder/anims/fish/Fish_Brace.glb",
	&"Fish_Lean_Left": "res://assets/placeholder/anims/fish/Fish_Lean_Left.glb",
	&"Fish_Lean_Right": "res://assets/placeholder/anims/fish/Fish_Lean_Right.glb",
	&"Fish_Yank": "res://assets/placeholder/anims/fish/Fish_Yank.glb",
	&"Fish_Catch": "res://assets/placeholder/anims/fish/Fish_Catch.glb",
	&"Fish_Brace_L": "res://assets/placeholder/anims/fish/Fish_Brace_L.glb",
	&"Fish_Lean_Left_L": "res://assets/placeholder/anims/fish/Fish_Lean_Left_L.glb",
	&"Fish_Lean_Right_L": "res://assets/placeholder/anims/fish/Fish_Lean_Right_L.glb",
	&"Fish_Yank_L": "res://assets/placeholder/anims/fish/Fish_Yank_L.glb",
	&"Fish_Catch_L": "res://assets/placeholder/anims/fish/Fish_Catch_L.glb",
}
## How far round it runs, in radians, and how much further out.
const RUNS_ROUND: float = 0.62
const RUNS_OUT: float = 1.0
## How near the last yank but one brings it, in metres.
const NEAREST: float = 3.6
## However far off it bit, the chain soon has it this near, in metres.
const FURTHEST: float = 8.0
## How fast it runs, and comes when it's yanked, in metres a second.
const RUN_PACE: float = 4.0
const YANK_PACE: float = 9.0
## How fast it drags you if you don't lean, in metres a second.
const DRAG: float = 1.3
## How near an edge it can drag you, in metres.
const EDGE: float = 1.0
## How much room a braced foot needs before an edge, and how fast you back up to make it.
const BRACE: float = 0.8
const BACK_UP: float = 0.9
const DEEP: float = 0.42
## How fast it goes down to there from where it was hooked, per second.
const SINK: float = 8.0
const YANK_SECONDS: float = 0.5
## Out of the water and into your arms: how long, and how high over the straight line.
const LEAP_SECONDS: float = 0.85
const LEAP_HIGH: float = 2.2
const CATCH_SECONDS: float = 0.55
## How far to the side the view sits, so you aren't in front of the fish, in radians.
const VIEW_ASIDE: float = 0.30
const VIEW_TILT: float = -0.36
const SPRAY_EVERY: float = 0.16

var fight: FishFight = null
var fish: TugCatch = null

var _player: Player3D = null
var _gun: HookLauncher = null
# Plays one of [constant CLIPS]: func(clip: StringName, mode: StringName) -> void
var _play: Callable
var _start: float = 0.0
# Straight out over the water from where they stood when it bit.
var _out: Vector3 = Vector3.FORWARD
var _lean: float = 0.0
var _clip: StringName = &""
var _yanking: float = 0.0
var _spray: float = 0.0
var _thrash: float = 0.0
# How far above its depth it still is, from before it was hooked.
var _high: float = 0.0
var _leap: float = -1.0
var _leap_from: Vector3 = Vector3.ZERO


## Whether there's a fish on.
func is_on() -> bool:
	return fight != null


## Whether it's tired out and ready for a yank.
func is_ready() -> bool:
	return fight != null and fight.state == FishFight.State.TIRED


func begin(player: Player3D, gun: HookLauncher, caught: TugCatch, play: Callable) -> void:
	_player = player
	_gun = gun
	fish = caught
	_play = play
	fish.hook()
	var line: Vector3 = _flat(fish.global_position - player.global_position)
	_start = minf(line.length(), FURTHEST)
	_out = Vector3(0, 0, 1) if line.is_zero_approx() else line.normalized()
	if not fish.way_out().is_zero_approx():
		# It runs along the shore, never up the beach.
		_out = _out.slerp(fish.way_out(), 0.4).normalized()
	_lean = 0.0
	_yanking = 0.0
	_thrash = 0.0
	_high = fish.sighted().y - _surface(fish.sighted()) + DEEP
	_leap = -1.0
	# First the way it was already going.
	fight = FishFight.new((-fish.global_basis.z).dot(_right()))
	fight.needed = fish.yanks()
	fight.forgiving = fish.is_forgiving()
	fight.changed.connect(_on_changed)
	WaterSplash.make(_player.get_parent(), _top(), 1.0)
	_act(&"Fish_Brace", &"loop")


## Stops, whatever was happening. A fish still on the hook gets away.
func stop() -> void:
	if fight == null:
		return
	fight = null
	fish.get_away()
	fish = null


## Heaves on the chain.
func yank() -> void:
	if fight == null or _yanking > 0.0 or _leap >= 0.0 or not fight.yank() or fight == null:
		return
	if fight.state == FishFight.State.LOST:
		return
	_yanking = YANK_SECONDS
	_act(&"Fish_Yank", &"hold")
	HookLauncher.rumble(0.6, 1.0, 0.22)
	_player.camera_rig.shake(0.09, -_flat(fish.global_position - _player.global_position)
			.normalized())
	WaterSplash.make(_player.get_parent(), _top(), 1.1)


## Moves everything on a tick. The fight may be over by the end of it.
func step(delta: float) -> void:
	if fight == null:
		return
	if _leap >= 0.0:
		_fly(delta)
		return
	_yanking = maxf(0.0, _yanking - delta)
	var stick: Vector3 = _player.stick_direction()
	# Against the way it's running, or straight back, which is worth less.
	var pull: float = clampf(-stick.dot(_right()) * fight.side - stick.dot(_line()) * 0.6, -1.0, 1.0)
	_lean = move_toward(_lean, pull, delta * 6.0)
	if _yanking <= 0.0:
		fight.step(delta, _lean)
		if fight == null:
			return
	_swim(delta)
	_stand(delta)
	_look(delta)
	_gun.tip = fish.mouth()
	var strain: float = 1.0 if fight.state == FishFight.State.RUNNING else 0.45
	_gun.strain(strain * (0.6 + 0.4 * absf(_lean)))


func _swim(delta: float) -> void:
	var tired: bool = is_ready()
	var far: float = lerpf(_start, NEAREST, fight.pulls / float(maxi(fight.needed - 1, 1)))
	var way: Vector3 = _out
	if not tired and _yanking <= 0.0:
		way = _out.rotated(Vector3.UP, -fight.side * RUNS_ROUND)
		far += RUNS_OUT
	elif tired:
		way = _line()
	var goal: Vector3 = _keep(_player.global_position + way * far)
	var pace: float = YANK_PACE if _yanking > 0.0 else 0.5 if tired else RUN_PACE
	var before: Vector3 = fish.global_position
	var at: Vector3 = _flat(before).move_toward(_flat(goal), pace * delta)
	_thrash = move_toward(_thrash, 1.0 if tired or _yanking > 0.0 else 0.0, delta * 5.0)
	var time: float = Time.get_ticks_msec() * 0.001
	at.y = _surface(at) - lerpf(DEEP, -0.05 - absf(sin(time * 7.0)) * 0.28, _thrash)
	_high *= exp(-SINK * delta)
	at.y += _high
	var going: Vector3 = _flat(at - before)
	if tired or going.length() < 0.2 * delta:
		going = -_line()
	# It turns to its new way rather than snapping round to it.
	var facing: Vector3 = (-fish.global_basis.z).lerp(going.normalized(),
			1.0 - exp(-9.0 * delta))
	if facing.length() < 0.05:
		facing = _right()
	fish.lie(at, facing, sin(time * 17.0) * 0.9 * _thrash)
	_spray -= delta
	if _spray <= 0.0:
		_spray = SPRAY_EVERY * (1.6 if tired else 1.0)
		WaterSplash.make(_player.get_parent(), _top(), 1.25 if tired else 0.7, true)


# Leaning holds your ground. Not leaning, it has you sliding down the sand.
func _stand(delta: float) -> void:
	var dragging: bool = fight.state == FishFight.State.RUNNING and _yanking <= 0.0 \
			and _lean < 0.35 and _flat(fish.global_position - _player.global_position).length() > 2.5
	# Off a jetty there's nothing to slide down, so you stop at the edge.
	dragging = dragging and _has_ground(_line(), EDGE)
	var pace: Vector3 = _line() * DRAG if dragging else Vector3.ZERO
	if not _has_ground(_line(), BRACE):
		# Room for the front foot, braced.
		pace = -_line() * BACK_UP
	_player.velocity = Vector3(pace.x, _player.velocity.y - ThrownFood.gravity() * delta, pace.z)
	_player.move_and_slide()
	var cove: FishingCove = FishingCove.at(_player.get_tree(), _player.global_position)
	if cove != null:
		cove.hold_back(_player)
	_player.face_towards(fish.global_position)
	if _yanking > 0.0:
		return
	var clip: StringName = &"Fish_Brace"
	if absf(_lean) > 0.35 and fight.state == FishFight.State.RUNNING:
		clip = &"Fish_Lean_Left" if _lean * fight.side > 0.0 else &"Fish_Lean_Right"
	_act(clip, &"loop")


func _look(delta: float) -> void:
	var rig: CameraRig = _player.camera_rig
	var ease: float = 1.0 - exp(-3.5 * delta)
	rig.yaw = lerp_angle(rig.yaw, CameraRig.yaw_along(_line()) + VIEW_ASIDE, ease)
	rig.pitch = lerpf(rig.pitch, VIEW_TILT, ease)


# The last yank: out of the water in an arc, into their arms.
func _fly(delta: float) -> void:
	_leap += delta
	var t: float = minf(_leap / LEAP_SECONDS, 1.0)
	var to: Vector3 = _player.global_position + Vector3.UP * 1.0 + _line() * 0.42
	var at: Vector3 = _leap_from.lerp(to, t) + Vector3.UP * LEAP_HIGH * 4.0 * t * (1.0 - t)
	_player.velocity = Vector3.DOWN
	_player.move_and_slide()
	if t < 1.0:
		# Its nose comes up as it leaves the water.
		var climb: float = (1.0 - 2.0 * t) * smoothstep(0.0, 0.15, t)
		fish.lie(at, (-_line()).lerp(_right(), smoothstep(0.6, 1.0, t)) + Vector3.UP * climb,
				_leap * 9.0 * (1.0 - t))
		_gun.tip = fish.mouth()
		return
	if _clip != &"Fish_Catch":
		_act(&"Fish_Catch", &"hold")
		HookLauncher.rumble(0.4, 0.9, 0.18)
		_player.camera_rig.shake(0.08, -_line())
		_gun.reel()
	var time: float = _leap - LEAP_SECONDS
	# It comes in nose down, and flops level across their arms.
	fish.lie(to, _right() + Vector3.DOWN * exp(-12.0 * time), sin(time * 26.0) * 0.5 * maxf(0.0, 1.0 - time * 2.0))
	if time > CATCH_SECONDS:
		var item: Item = fish.item
		fish.land()
		fight = null
		fish = null
		landed.emit(item)


func _on_changed(state: FishFight.State) -> void:
	match state:
		FishFight.State.TIRED:
			HookLauncher.rumble(0.7, 0.2, 0.12)
			WaterSplash.make(_player.get_parent(), _top(), 1.0)
		FishFight.State.LANDED:
			_leap = 0.0
			_leap_from = fish.global_position
			WaterSplash.make(_player.get_parent(), _top(), 2.0)
		FishFight.State.LOST:
			WaterSplash.make(_player.get_parent(), _top(), 1.2)
			stop()
			lost.emit()


func _act(clip: StringName, mode: StringName) -> void:
	if clip == _clip and mode == &"loop":
		return
	_clip = clip
	_play.call(clip, mode)


# Whether there's something to stand on [param ahead] metres along [param way].
func _has_ground(way: Vector3, ahead: float) -> bool:
	var from: Vector3 = _player.global_position + way * ahead + Vector3.UP * 0.5
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from, from + Vector3.DOWN * 1.3, _player.collision_mask, [_player.get_rid()])
	return not _player.get_world_3d().direct_space_state.intersect_ray(look).is_empty()


# From the player to the fish, along the ground.
func _line() -> Vector3:
	var line: Vector3 = _flat(fish.global_position - _player.global_position)
	return _out if line.length() < 0.1 else line.normalized()


func _right() -> Vector3:
	return _line().cross(Vector3.UP)


func _keep(at: Vector3) -> Vector3:
	return fish.keep_in(at)


func _surface(at: Vector3) -> float:
	return fish.surface_at(at)


func _top() -> Vector3:
	var at: Vector3 = fish.global_position
	return Vector3(at.x, _surface(at), at.z)


static func _flat(way: Vector3) -> Vector3:
	return way.slide(Vector3.UP)
