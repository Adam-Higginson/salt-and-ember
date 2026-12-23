class_name HookCatch
extends RefCounted
## What the hook would do if it were fired now (#873), found by [HookAim].

enum Kind {
	## Up onto something: [member goal] is where you'll stand.
	LAND,
	## Past something thin, such as a mast, and flung on beyond it.
	FLING,
	## To the side of something too tall to get on top of.
	REACH,
	## Up to a [HookLine], to ride it from there.
	LINE,
	## Something light, which comes to you instead.
	FETCH,
}

var kind: Kind = Kind.REACH
## Where the hook bites.
var point: Vector3 = Vector3.ZERO
## Where your feet are taken.
var goal: Vector3 = Vector3.ZERO
var line: HookLine = null
## How far along [member line], 0 at the top.
var along: float = 0.0
var food: Smell = null
