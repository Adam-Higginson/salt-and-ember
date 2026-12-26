class_name DodgeMove
extends Resource
## One way of jumping out of the way, as in Ocarina of Time: the sidehop,
## the backflip and the roll. One .tres file per move under
## res://data/combat/, so each can be tuned in the Inspector.
##
## [Dodge] picks which from the stick and lock-on; [Player3D] carries it
## out; the [CharacterModel] plays its animation. A dodge has no moment of
## being untouchable: it just gets you out of a blow's way. See Combat in
## docs/gdd/combat.md.
##
## Out of any dodge, a held stick carries on at walking pace.

## Stable internal name, e.g. &"sidehop".
@export var id: StringName = &""
## What the action prompt calls it.
@export var display_name: String = ""
## How long it lasts, in seconds. The stick does nothing until it's done, or
## until [member break_from].
@export var seconds: float = 0.35
## How fast it carries the player along the ground, in metres per second.
@export var speed: float = 6.0
## How far through it, from 0 to 1, a jump, a cut or a swing of the stick can
## break it off. From there it also slows to walking pace. 1 sees it through.
@export_range(0.0, 1.0) var break_from: float = 1.0
## How fast it lifts the player off the ground as it starts, in metres per
## second (0 stays on the ground).
@export var hop: float = 0.0
## Whether the body turns head over heels backwards (the backflip).
@export var flips: bool = false
## Whether the player turns the way it goes. Otherwise they go on facing as they were.
@export var turns: bool = true
## The animation it plays, from the character's animation library.
@export var animation: StringName = &""
## Where in the animation it starts, in seconds.
@export var animation_from: float = 0.0
## How much of the animation it plays, in seconds, fitted to [member seconds].
## 0 plays to its end.
@export var animation_length: float = 0.0


## How fast it goes [param progress] (0 to 1) of the way through, for a player
## whose own pace is [param pace]: its [member speed], slowing to that pace once
## it can be broken off. [param hold] (0 to 1) is how much of its speed the
## ground lets it keep. Never faster than that speed.
func speed_at(progress: float, pace: float, hold: float = 1.0) -> float:
	var full: float = speed * hold
	if progress <= break_from or break_from >= 1.0:
		return full
	return lerpf(full, minf(full, pace), (progress - break_from) / (1.0 - break_from))
