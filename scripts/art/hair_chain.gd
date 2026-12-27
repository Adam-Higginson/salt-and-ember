@tool
class_name HairChain
extends Resource
## One lock of a whole character's hair that swings on its own (#710): a
## fringe, a side lock, a braid. [HairRig] gives it a short chain of bones
## from [member from] to [member to], hands the hair points near that line
## over to them, and a spring moves them as the character runs, turns and
## stands in the wind.
##
## Points are in the body model's own rest coordinates, in metres, as the
## model was made (+Z is the face's front, +Y up, +X the character's left),
## the same coordinates [member CharacterParts.whole_loose_hair] uses.

## For something the model was made with bones for (the loose ends of a headscarf, #1146):
## what they are called before their number, root first, as in [code]Scarf_0_[/code] for
## [code]Scarf_0_0[/code], [code]Scarf_0_1[/code]... Only the springs below are used then,
## not the points. Empty for hair, which is given bones along its line.
@export var bones_called: String = ""
## Where the lock grows from: it doesn't move here.
@export var from: Vector3 = Vector3.ZERO
## Where the lock ends: it swings most here.
@export var to: Vector3 = Vector3.ZERO
## How many bones the lock bends at. More bends more smoothly.
@export_range(1, 8) var joints: int = 3
## How far either side of the line from [member from] to [member to] the
## lock's hair reaches, in metres: it fades out over the outer half, so hair
## beyond stays as the model has it.
@export_range(0.005, 0.3, 0.001, "suffix:m") var reach: float = 0.05
## How far the hair must hang from the scalp (the character's
## [member CharacterParts.hair_skull_radius] ball) before it swings fully, in
## metres. Hair closer in swings less, and on the scalp not at all.
@export_range(0.001, 0.2, 0.001, "suffix:m") var hang: float = 0.04
## How much of the lock, from its root, also stays with the head, as a share
## of its length; for a character with no skull ball. Usually none.
@export_range(0.0, 1.0) var grip: float = 0.0
## How hard the lock springs back to its shape. Higher is a stiffer lock.
@export_range(0.0, 4.0) var stiffness: float = 1.0
## How quickly a swing dies away. Higher settles sooner.
@export_range(0.0, 1.0) var drag: float = 0.4
## How much the lock droops when it swings, in metres a second.
@export_range(0.0, 2.0) var gravity: float = 0.0


## Where joint [param index] of [param count] sits on the line, 0 at the root.
func joint_point(index: int, count: int) -> Vector3:
	return from.lerp(to, float(index) / float(maxi(count - 1, 1)))
