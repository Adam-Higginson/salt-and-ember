class_name HookCatch
extends RefCounted
## What the hook would do if it were fired now (#873), found by [HookAim].

enum Kind {
	## Onto the top of something: [member goal] is where you'll stand.
	LAND,
	## To the side of something, to hang where it bit.
	HANG,
	## Up to a [HookLine], to ride it from there.
	LINE,
	## Something light, which comes to you instead.
	FETCH,
	## A big fish, and a fight to bring it in.
	FISH,
	## Something heavy, dragged towards you while you hang by the other hook.
	HEAVE,
	## Something light and stuck, that comes away towards you.
	TUG,
	## Nothing to hold on to: it flies out and comes back.
	MISS,
}

var kind: Kind = Kind.HANG
## Where the hook bites.
var point: Vector3 = Vector3.ZERO
## From there to the iron itself, where it is a ring: you aim at its middle, and the claws
## close on its rim.
var rim: Vector3 = Vector3.ZERO
## Where your feet are taken.
var goal: Vector3 = Vector3.ZERO
## Which way what it bit faces, flat along the ground.
var out: Vector3 = Vector3.ZERO
## Whether it takes you by way of [member over] first, to clear an edge.
var has_over: bool = false
var over: Vector3 = Vector3.ZERO
## Whether there's an edge near enough to climb over from there, and where
## you'd stand.
var has_top: bool = false
var top: Vector3 = Vector3.ZERO
## Whether it's thin enough to swing round, such as a mast, and its middle.
var is_slim: bool = false
var middle: Vector3 = Vector3.ZERO
## Whether you're looking at a [Grip] that a longer chain would reach.
var is_too_far: bool = false
## Whether it flies into the great chain, which rings and doesn't hold.
var is_great_chain: bool = false
## The ring to turn the view to once you land (see [member Grip.shows]).
var shows: Grip = null
## What you'd hang from, where it moves and takes you with it (see [member Grip.hangs]).
var carrier: Grip = null
## Whether it is a [Grip], which can be hung from (#1141).
var is_ring: bool = false
var line: HookLine = null
## How far along [member line], 0 at the top.
var along: float = 0.0
var food: Smell = null
## The heavy thing it bit, whether or not you can drag it from where you are.
var heavy: HeavyBlock = null
var loose: LooseEnd = null
var fish: TugCatch = null
## How much further off the middle of the view it still counts, in degrees: for things
## everybody has to be able to hook.
var help: float = 0.0


## Where the claws close.
func bite() -> Vector3:
	return point + rim
