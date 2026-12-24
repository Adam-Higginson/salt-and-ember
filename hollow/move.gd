class_name HollowMove
extends Resource
## One of the Hollow's attacks: its clip, made in Blender (tools/anim/hollow), and what the
## blow does. The clip is stretched over the times here, so a move can be quickened without
## animating it again: the tell runs up to the frame the blow lands, and the time it lies
## open runs from there to the end.

## An arc wider than this, in degrees, has no side to step to.
const WIDE: float = 100.0

## The clip in hollow_moves.glb.
@export var clip: StringName = &""
## The frames of the clip, at 30 a second, where the blow lands, where it's spent, and the last.
@export var strike_frame: int = 36
@export var open_frame: int = 44
@export var end_frame: int = 84

@export_group("Timing")
## How long you have to read it, and the same when it follows another blow, in seconds.
@export var tell_seconds: float = 1.22
@export var follow_seconds: float = 0.8
## How long before the blow it stops turning after you, in seconds.
@export var commit_seconds: float = 0.32
@export var attack_seconds: float = 0.27
## How long you may cut it afterwards, in seconds.
@export var opening_seconds: float = 1.3

@export_group("Reach")
## How near you it must be to begin.
@export var from_distance: float = 1.75
## The least distance it's any use at.
@export var least_distance: float = 0.0
@export var reach: float = 2.1
@export var arc_degrees: float = 80.0
## How far it springs as it strikes, in metres: the blow lands on what it passes over.
@export var leap: float = 0.0
## Whether a pan is any answer to it. If not, get out of the way.
@export var can_parry: bool = true


## Whether [param with_pan] in hand you can knock it aside, or have to get out of its way.
func must_be_dodged(with_pan: bool) -> bool:
	return not can_parry or not with_pan


## Whether it reaches you however you step aside, so the only way out of it is back.
func catches_a_sidestep() -> bool:
	return leap <= 0.0 and arc_degrees > WIDE


## Where in the clip, in seconds, it is [param through] a state of the fight, from 0 to 1.
func clip_time(state: CrabCycle.State, through: float) -> float:
	match state:
		CrabCycle.State.WINDUP:
			return lerpf(0.0, strike_frame, through) / 30.0
		CrabCycle.State.ATTACK:
			return lerpf(strike_frame, open_frame, through) / 30.0
	return lerpf(open_frame, end_frame, through) / 30.0
