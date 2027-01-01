class_name Swinging
extends Node3D
## Something hanging that swings gently, like a lantern on a hook: it rocks
## about its own origin (put the origin where it hangs from), side to side
## and a little fore and aft, as if the sea were rolling the ship.
##
## The ship itself stays still, so this is where the sea's motion shows
## aboard. Swings are small and slow so nothing on screen lurches.

## How often one that is out of sight looks whether it still is, in seconds: by the time the
## camera has swung round to it, it's swinging.
const LOOKS: float = 0.1

## The widest swing to each side, in degrees.
@export var swing_degrees: float = 4.0
## Seconds for one full swing, out and back.
@export var period: float = 3.6
## Where in its swing this one starts, 0 to 1, so neighbours don't swing in
## step.
@export_range(0.0, 1.0) var phase: float = 0.0

## Whether the shared wind (#257) leans it too: a lamp out in the open hangs
## downwind and sways with the gusts. Off aboard, where the roof keeps it out.
@export var wind_exposed: bool = false
## How far the usual breeze leans it, in degrees, and how much further a gust
## swings it.
@export var wind_lean_degrees: float = 4.0
@export var wind_gust_degrees: float = 2.0
## How far a gale (wind strength 3) shakes it on top of that, quicker than its
## own swing. There's next to none in the usual breeze.
@export var gale_shake_degrees: float = 0.0
## The most the wind ever tips it to its own left or right, in degrees: less
## where there's a post beside it.
@export var most_sideways_degrees: float = 90.0

var _time: float = 0.0
# How long since it was last moved, and until it looks again whether it's in sight, in seconds.
var _still_for: float = 0.0
var _look_in: float = 0.0
var _rest: Basis = Basis.IDENTITY
## Extra swing from a knock (a bell rung, say), dying away, in radians.
var _kick: float = 0.0


func _ready() -> void:
	# How it hangs at rest (turned to face along a wall, say). The swing is
	# added to this rather than replacing it, so it keeps facing the same way.
	_rest = basis
	_swing_to(0.0)


# On physics ticks, so it moves smoothly with physics interpolation like the
# rest of the ship.
func _physics_process(delta: float) -> void:
	_time += delta
	_kick = move_toward(_kick, 0.0, _kick * 0.6 * delta + 0.002 * delta)
	# Out of sight it hangs still, and far off it moves fewer times a second (#1215).
	_still_for += delta
	_look_in -= delta
	if _look_in > 0.0:
		return
	var seen: float = InSight.share(self, global_position, across())
	if seen <= 0.0:
		_look_in = LOOKS
		return
	if _still_for < InSight.gap(seen):
		return
	_still_for = 0.0
	_swing_to(_time)


## How much room its swinging shows in, in metres: itself, and any light it throws.
func across() -> float:
	return 2.0


## Knocks it into a bigger swing, [param degrees] wide, that dies away over a
## few seconds: a bell being rung.
func kick(degrees: float) -> void:
	_kick = maxf(_kick, deg_to_rad(degrees))


func _swing_to(time: float) -> void:
	var knock: Vector3 = Vector3(_kick * sin(time * TAU * 1.1), 0.0, 0.0)
	var lean: Vector3 = Vector3.ZERO
	if wind_exposed:
		lean = wind_angle(WindModel.shared, _parent_basis())
	basis = _rest * Basis.from_euler(angle_at(time) + knock + lean)


## How the shared wind tips it, as a rotation in radians in its parent's
## space: it hangs downwind, further as the wind strengthens, and swings a
## little more in a gust. [param parent] is the parent's orientation, so
## "downwind" is the same way in the world however the lamp is turned.
func wind_angle(wind: WindModel, parent: Basis) -> Vector3:
	var local: Vector3 = parent.inverse() * wind.direction3()
	var tip: float = deg_to_rad(wind_lean_degrees) * wind.strength \
			+ deg_to_rad(wind_gust_degrees) * wind.strength * (wind.gust() * 2.0 - 1.0)
	var shake: float = deg_to_rad(gale_shake_degrees) \
			* pow(wind.strength / WindModel.MAX_STRENGTH, 2.0)
	var beat: float = TAU * (wind.time * 0.85 + phase)
	var most: float = deg_to_rad(most_sideways_degrees)
	return Vector3(-local.z * tip + shake * sin(beat), 0.0,
			clampf(local.x * tip + shake * 0.6 * sin(beat * 1.37 + 1.0), -most, most))


func _parent_basis() -> Basis:
	var parent: Node3D = get_parent() as Node3D
	return parent.global_basis.orthonormalized() if parent != null else Basis.IDENTITY


## The swing's rotation at [param time] seconds, in radians: a side-to-side
## sway (z) and a smaller, slower fore-and-aft sway (x), so the path traces a
## lazy oval rather than a stiff pendulum.
func angle_at(time: float) -> Vector3:
	if period <= 0.0:
		return Vector3.ZERO
	var turn: float = TAU * (time / period + phase)
	var widest: float = deg_to_rad(swing_degrees)
	return Vector3(widest * 0.35 * sin(turn * 0.71 + 1.3), 0.0, widest * sin(turn))
