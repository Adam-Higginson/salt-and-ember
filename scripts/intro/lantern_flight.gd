class_name LanternFlight
extends Path3D
## The lantern's first flight of the evening (#294): from his hook on the
## rowboat's bow pole, up in a loop over the boat, a happy spin, a swoop down
## along the jetty, once round you, and in to his place at your shoulder.
##
## The way is this node's curve: drag its points in the editor (select the
## node, then the points in the 3D view) to change it. Only the points
## matter: their handles are worked out when the flight starts, so the curve
## runs smoothly through every point. The first point is moved to where he
## hangs and the last to where he's going, at that moment, so the flight
## always starts and ends exactly on him and on his spot.
##
## [method place_at] says where he is and which way he faces a share of the
## way along; [BowLantern] follows it while he flies ([method BowLantern.fly]).

## How long the flight takes, in seconds.
@export var seconds: float = 5.5
## How many whole turns of his happy spin, spread over [member spin_between].
@export var spins: float = 1.0
## The share of the way (0 to 1) the spin starts and ends.
@export var spin_between: Vector2 = Vector2(0.28, 0.45)
## How far he leans into a turn, in degrees, at his sharpest.
@export var bank_degrees: float = 25.0


## Fits the curve to this flight: the first point where he is now, the last at
## [param to], and every handle set so the curve runs smoothly through the
## points (each point's handles point from the one before to the one after).
func prepare(from: Vector3, to: Vector3) -> void:
	var count: int = curve.point_count
	if count < 2:
		return
	curve.set_point_position(0, to_local(from))
	curve.set_point_position(count - 1, to_local(to))
	for i: int in count:
		var before: Vector3 = curve.get_point_position(maxi(i - 1, 0))
		var after: Vector3 = curve.get_point_position(mini(i + 1, count - 1))
		var handle: Vector3 = (after - before) / 6.0
		curve.set_point_in(i, -handle if i > 0 else Vector3.ZERO)
		curve.set_point_out(i, handle if i < count - 1 else Vector3.ZERO)


## How far along the way he is after [param share] of the time (0 to 1):
## slow to leave, quick in the middle, gentle to land.
static func eased(share: float) -> float:
	var t: float = clampf(share, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Where he is, in the world, [param share] of the way through the time.
func point_at(share: float) -> Vector3:
	var length: float = curve.get_baked_length()
	return to_global(curve.sample_baked(length * eased(share), true))


## Which way he's travelling, flat, [param share] of the way through the time.
func heading_at(share: float) -> Vector3:
	var a: Vector3 = point_at(maxf(share - 0.01, 0.0))
	var b: Vector3 = point_at(minf(share + 0.01, 1.0))
	var flat: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
	return flat.normalized() if flat.length() > 0.0001 else Vector3.FORWARD


## His turn about the up axis at [param share] of the way: facing where he's
## going, plus the happy spin.
func yaw_at(share: float) -> float:
	var ahead: Vector3 = heading_at(share)
	var spin: float = smoothstep(spin_between.x, spin_between.y, share) * spins * TAU
	return atan2(-ahead.x, -ahead.z) + spin


## How far he leans into the turn at [param share], in radians.
func bank_at(share: float) -> float:
	var before: Vector3 = heading_at(maxf(share - 0.03, 0.0))
	var after: Vector3 = heading_at(minf(share + 0.03, 1.0))
	var turning: float = before.signed_angle_to(after, Vector3.UP)
	return clampf(-turning * 2.0, -1.0, 1.0) * deg_to_rad(bank_degrees)
