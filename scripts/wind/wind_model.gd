class_name WindModel
extends RefCounted
## The world's wind (#257): one direction, one strength and slow shared gusts
## that everything reads, so the smoke, clouds, lanterns, grass and rain all
## lean the same way.
##
## It's plain numbers, no scene: the direction and the gusts are worked out
## from time and a seed alone, so they're the same for every reader and a test
## can check them. [member shared] is the instance everything reads;
## [WindDriver] (the [code]Wind[/code] autoload) ticks it and hands it to
## shaders as globals. Weather (#229) sets how hard it blows with
## [method set_target], and the strength eases towards that.
##
## Directions are in the ground plane: a [Vector2] whose x is world x and whose
## y is world z.

## Which way it blows by default, as an angle from +x towards +z, in radians.
const DEFAULT_ANGLE: float = 0.45
## The strength that matches how things looked before there was a shared wind:
## the clouds drift at 9 or so metres a second, the smoke leans a little.
const DEFAULT_STRENGTH: float = 1.0
## The strongest it can be set: a gale.
const MAX_STRENGTH: float = 3.0
## How far the direction veers either way over a long swing, in radians.
const VEER_RADIANS: float = 0.3
## Seconds for one slow veer of the direction there and back.
const VEER_SECONDS: float = 97.0
## Seconds for the two gust waves that are added to make the gusts, a long
## one and a shorter one, so they never repeat quite the same.
const GUST_SECONDS_LONG: float = 41.0
const GUST_SECONDS_SHORT: float = 17.0
## How much a gust changes how hard it blows: at its quietest it blows this
## share less than the strength, at its strongest this share more.
const GUST_DEPTH: float = 0.15

## The wind everything reads. Tests swap it with [method reset_shared].
static var shared: WindModel = WindModel.new()

## Changes the gusts' timing and the direction's veer. The same seed always
## gives the same wind.
var seed_value: int = 0:
	set(value):
		seed_value = value
		_roll_phases()
## Where the direction is centred, as an angle from +x towards +z.
var base_angle: float = DEFAULT_ANGLE
## Seconds the wind has been blowing for.
var time: float = 0.0
## How hard it's blowing now: 0 calm, 1 the usual breeze, 3 a gale.
var strength: float = DEFAULT_STRENGTH
## The strength it's easing towards.
var target_strength: float = DEFAULT_STRENGTH
## Seconds the strength takes to get most of the way to a new target.
var ease_seconds: float = 4.0
## How far the wind has carried something riding on it, in strength-seconds,
## along its direction: clouds sit this far along so a change of strength
## speeds them up rather than jumping them.
var travel: Vector2 = Vector2.ZERO

var _veer_phase: float = 0.0
var _long_phase: float = 0.0
var _short_phase: float = 0.0


func _init() -> void:
	_roll_phases()


## Makes [member shared] a fresh default wind, for tests.
static func reset_shared() -> void:
	shared = WindModel.new()


## Moves the wind on [param delta] seconds: the time, the strength easing
## towards its target and the travel.
func advance(delta: float) -> void:
	time += delta
	if ease_seconds <= 0.0:
		strength = target_strength
	else:
		strength = lerpf(strength, target_strength, 1.0 - exp(-delta / ease_seconds))
	travel += direction() * push() * delta


## Sets the strength it should blow at, easing there over [param over] seconds
## (or [member ease_seconds] when it's left out). Weather uses this.
func set_target(value: float, over: float = -1.0) -> void:
	target_strength = clampf(value, 0.0, MAX_STRENGTH)
	if over >= 0.0:
		ease_seconds = over


## Which way it blows at [param at] seconds, as a unit vector (x, z).
func direction_at(at: float) -> Vector2:
	var angle: float = base_angle + VEER_RADIANS * sin(TAU * at / VEER_SECONDS + _veer_phase)
	return Vector2.from_angle(angle)


## Which way it's blowing now.
func direction() -> Vector2:
	return direction_at(time)


## The same, as a world direction along the ground.
func direction3() -> Vector3:
	var flat: Vector2 = direction()
	return Vector3(flat.x, 0.0, flat.y)


## The gust at [param at] seconds, from 0 (a lull) to 1 (the peak of a gust).
## Slow, and the same for everything that reads it.
func gust_at(at: float) -> float:
	var wave: float = 0.35 * sin(TAU * at / GUST_SECONDS_LONG + _long_phase) \
			+ 0.15 * sin(TAU * at / GUST_SECONDS_SHORT + _short_phase)
	return clampf(0.5 + wave, 0.0, 1.0)


## The gust now.
func gust() -> float:
	return gust_at(time)


## How hard it's blowing right now once the gust is in: the strength, a little
## less in a lull and a little more at a peak. Averages out as the strength.
func push() -> float:
	return strength * (1.0 + GUST_DEPTH * (gust() * 2.0 - 1.0))


## The wind as a velocity along the ground (x, z), in strength units per
## second: direction times [method push]. Readers scale it to their own world,
## a smoke puff or a cloud.
func velocity() -> Vector2:
	return velocity_at(time)


## The wind at [param at] seconds by its clock, at the strength it has now.
func velocity_at(at: float) -> Vector2:
	return direction_at(at) * strength * (1.0 + GUST_DEPTH * (gust_at(at) * 2.0 - 1.0))


func _roll_phases() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	_veer_phase = rng.randf() * TAU
	_long_phase = rng.randf() * TAU
	_short_phase = rng.randf() * TAU
