class_name SeaStack
extends KeepClear
## One rock standing in the sea off the home island (#275), like the stacks
## at the foot of the island in the painting. It is drawn by its parent
## [SeaStacks] from the island's own cliff pieces, in the island's rock
## palette, so it reads as a broken-off piece of the island.
##
## It is also a [KeepClear]: the boat can't come nearer than
## [member KeepClear.radius] to its middle, so it can't row through it. Set
## the radius past the rock's widest point (a test checks it is).

## How wide the rock is at the waterline, in metres.
@export var width: float = 6.0
## How tall it stands above the sea, in metres.
@export var height: float = 8.0
## Picks its pieces' turns and sizes: change it for a differently broken rock.
@export var seed_value: int = 275


## Its middle, flat across the water (x, z).
func centre() -> Vector2:
	return Vector2(global_position.x, global_position.z)
