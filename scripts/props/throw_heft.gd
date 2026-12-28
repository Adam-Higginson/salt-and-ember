@tool
class_name ThrowHeft
extends Resource
## How a thing of one weight is thrown (#1142). See [ThrowFeel].

## How long the hold takes to reach full power, in seconds.
@export_range(0.1, 3.0, 0.05) var wind_up: float = 1.0
## How fast it leaves the hand at full power, in metres a second.
@export_range(1.0, 20.0, 0.1) var speed: float = 10.8
## Multiplies the upward angle: less than 1 keeps a heavy thing low.
@export_range(0.3, 1.2, 0.01) var arc: float = 1.0
## How much the air slows it, on top of its [ThrowLanding]'s.
@export_range(0.0, 4.0, 0.05) var drag: float = 0.0
## Multiplies how fast it tumbles.
@export_range(0.0, 3.0, 0.05) var spin: float = 1.0
## Its weight in the physics, in kilograms.
@export_range(0.05, 10.0, 0.05) var mass: float = 0.3
