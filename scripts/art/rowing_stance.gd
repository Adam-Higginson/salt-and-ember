class_name RowingStance
extends RefCounted
## How the body sits at the oars this moment (#278): how far it leans, where
## the legs are, the twist into a turn and the head's nod. [RowerFigure]
## works it out from the oars' stroke; [RowingPose] bends the bones to it.
## All zero is the sitting animation as it is.

## How far the body leans forward from the hips, in radians: positive
## forward, over the knees; negative back, past upright.
var lean: float = 0.0
## Where the legs are: -1 knees drawn up (the catch), 0 as the animation has
## them, 1 pushed long (the end of the drive).
var legs: float = 0.0
## How far the shoulders turn towards the character's right, in radians
## (into a turn, pulling that oar harder); negative turns left.
var twist: float = 0.0
## How far the head nods forward on its neck, in radians, on top of keeping
## it steady as the body leans.
var nod: float = 0.0
## How far the shoulders roll forward, in radians: hunched to the catch,
## drawn back at the finish.
var shoulders: float = 0.0


## Moves this towards [param to] by [param weight] (0 stays, 1 arrives).
func blend_towards(to: RowingStance, weight: float) -> void:
	lean = lerpf(lean, to.lean, weight)
	legs = lerpf(legs, to.legs, weight)
	twist = lerpf(twist, to.twist, weight)
	nod = lerpf(nod, to.nod, weight)
	shoulders = lerpf(shoulders, to.shoulders, weight)
