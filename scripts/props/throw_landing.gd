@tool
class_name ThrowLanding
extends Resource
## How a thing of one kind behaves where it comes down (#1142). See [ThrowFeel].

## Whether it's a ball to the physics, so that it rolls, and not a box.
@export var rolls: bool = false
@export_range(0.0, 1.0, 0.01) var bounce: float = 0.15
@export_range(0.0, 1.0, 0.01) var grip: float = 0.8
## How fast it stops sliding, and turning, while it touches anything.
@export_range(0.0, 20.0, 0.1) var soak: float = 4.0
@export_range(0.0, 20.0, 0.1) var soak_turn: float = 9.0
## How much the air slows it in flight.
@export_range(0.0, 4.0, 0.05) var drag: float = 0.0
