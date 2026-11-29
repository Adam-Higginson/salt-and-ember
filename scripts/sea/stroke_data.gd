class_name StrokeData
extends Resource
## One rowing stroke's timing (#291), measured off its clip: when the blades
## go in and come out, how far the hands reach, and how deep the blades are,
## frame by frame. [Rowboat] times its stroke by it and swings its oars from
## it, and [RowerFigure] plays the clip at the same moment, so the boat, the
## oars and the body can never drift apart.
##
## It's made from the clip's JSON by tools/anim/stroke_data.py and committed,
## so the boat rows the same with or without the (gitignored) art.
##
## Times are in seconds from the catch (blades about to go in, body forward,
## arms long), which is where the clip starts and ends: it loops.

## The clip this was measured from, as the characters' library names it.
@export var clip: StringName = &"R2_stroke"
## Seconds per stroke, catch to catch.
@export var length: float = 2.7
## The finish: the end of the drive, hands at the ribs.
@export var finish: float = 0.9
## When the blades drop into the water, and when they lift out.
@export var blade_in: float = 0.0667
@export var blade_out: float = 0.8333
## Where the rower rests between strokes: in the recovery, oars square,
## body upright. A stroke starts from here and stops here.
@export var rest: float = 1.9
## Frames a second of the curves below.
@export var fps: float = 30.0
## How far the hands reach, each frame: 0 at the finish (nearest the body),
## 1 at the catch (furthest).
@export var reach: PackedFloat32Array = PackedFloat32Array()
## How deep the blades are, each frame: 0 out of the water, 1 in.
@export var blade: PackedFloat32Array = PackedFloat32Array()
## How far the hands rise as the blades go in, as a share of how far they
## travel fore and aft: the handles lift as the blades drop.
@export var hand_lift_share: float = 0.126
## How far the body leans at the catch (forward) and the finish (negative:
## back past upright), in degrees: for the greybox rower, which has no clip.
@export var catch_lean_degrees: float = 22.0
@export var finish_lean_degrees: float = -8.0


## [param seconds] brought into the stroke, 0 to [member length].
func wrap_time(seconds: float) -> float:
	return fposmod(seconds, length) if length > 0.0 else 0.0


## How far the hands reach at [param seconds] (see [member reach]).
func reach_at(seconds: float) -> float:
	return sample(reach, wrap_time(seconds) * fps)


## How deep the blades are at [param seconds] (see [member blade]).
func blade_at(seconds: float) -> float:
	return sample(blade, wrap_time(seconds) * fps)


## The oar's swing from square at [param seconds], in radians, for oars
## that sweep [param sweep] either side: positive towards the catch. The
## handles turn about the oarlocks, so the hands' reach is a sine of it.
func oar_angle(seconds: float, sweep: float) -> float:
	var across: float = (2.0 * reach_at(seconds) - 1.0) * sin(sweep)
	return asin(clampf(across, -1.0, 1.0))


## How far the blade dips below its recovery height at [param seconds], in
## radians, for oars that sweep [param sweep]: the handle rises
## [member hand_lift_share] of its fore-and-aft travel as the blade goes in.
func oar_dip(seconds: float, sweep: float) -> float:
	var most: float = asin(clampf(hand_lift_share * 2.0 * sin(sweep), -1.0, 1.0))
	return most * blade_at(seconds)


## Whether the blades are in the water at [param seconds].
func is_driving(seconds: float) -> bool:
	var at: float = wrap_time(seconds)
	return at >= blade_in and at < blade_out


## How hard the stroke pushes at [param seconds], 0 to 1: a smooth surge
## while the blades are in, nothing while they're out.
func push_at(seconds: float) -> float:
	if not is_driving(seconds) or blade_out <= blade_in:
		return 0.0
	return sin(PI * (wrap_time(seconds) - blade_in) / (blade_out - blade_in))


## Whether going from [param from] to [param to] seconds (moving on, by less
## than a stroke) passes [param mark], wrapping at [param stroke_length].
## Arriving on it counts; leaving from it doesn't.
static func passes(from: float, to: float, mark: float, stroke_length: float) -> bool:
	if is_equal_approx(from, to):
		return false
	if to >= from:
		return mark > from and mark <= to
	# Wrapped round past the end.
	return (mark > from and mark <= stroke_length) or (mark >= 0.0 and mark <= to)


## [param curve] at [param frame], between its frames, holding its ends.
static func sample(curve: PackedFloat32Array, frame: float) -> float:
	if curve.is_empty():
		return 0.0
	var last: int = curve.size() - 1
	var at: float = clampf(frame, 0.0, float(last))
	var below: int = floori(at)
	var above: int = mini(below + 1, last)
	return lerpf(curve[below], curve[above], at - float(below))
