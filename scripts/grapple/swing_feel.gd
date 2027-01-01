class_name SwingFeel
extends Resource
## How it feels to be a weight on a chain (#1141): every slider for hanging from a ring
## and riding under a cargo line. Give one to a [Grapple] or a [HookLine] and it swings;
## leave it empty and it moves as it did before.

@export_group("The swing")
## Metres per second per second. More than the real 9.8, or a swing takes three seconds.
@export_range(9.8, 40.0) var gravity: float = 22.0
## How much of the swing dies away each second.
@export_range(0.0, 4.0) var damping: float = 0.8
## How hard the stick pumps the swing.
@export_range(0.0, 15.0) var pump: float = 5.0
## From the ring down to your feet, in metres.
@export_range(2.0, 5.0) var length: float = 2.8
## How fast the winch takes in what is left of the chain, in metres per second.
@export_range(1.0, 15.0) var winding: float = 5.0

@export_group("Flying to a ring")
## How fast you are still going as you swing in under it.
@export_range(3.0, 14.0) var arrive_speed: float = 6.5
## How gently the winch eases you down to that, in metres per second per second.
@export_range(10.0, 120.0) var easing: float = 38.0
## How quickly the chain bends your old way of going round to its own. Lower keeps more
## of the swing in the next flight.
@export_range(1.0, 12.0) var straighten: float = 4.5

## How much further off the middle of the view a ring or line can be hooked while you are
## swinging or riding, in degrees.
@export_range(0.0, 10.0) var moving_help: float = 4.0

@export_group("Leaving")
## The hop as you swing in to land, and as you jump off.
@export_range(0.0, 6.0) var land_rise: float = 1.6
@export_range(0.0, 8.0) var jump_rise: float = 4.0
## The longest you wait for the swing to come round once you push for the ledge.
@export_range(0.0, 1.0) var longest_wait: float = 0.4

@export_group("On a cargo line")
## From the line down to your feet when a launcher's chain holds you, in metres.
@export_range(2.0, 4.0) var line_length: float = 2.75
@export_range(0.0, 6.0) var line_damping: float = 1.5
## How fast you are going at the bottom.
@export_range(3.0, 12.0) var line_end_speed: float = 7.0
