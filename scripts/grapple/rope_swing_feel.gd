class_name RopeSwingFeel
extends Resource
## Every slider of a [RopeSwing] (#1204). The one in use is
## [code]data/grapple/rope_swing_feel.tres[/code]: open it in the Inspector and change it,
## even while the game runs.

@export_group("The rope")
## From the pivot down to your hands, in metres.
@export_range(1.0, 6.0, 0.05) var handhold: float = 2.6
## From your hands down to your feet as you hang, in metres.
@export_range(1.0, 2.2, 0.05) var hang_height: float = 1.65
## How heavy the rope feels, in metres per second per second. More swings quicker.
@export_range(9.8, 40.0, 0.5) var gravity: float = 19.0
## How much of the swing dies away each second.
@export_range(0.0, 1.0, 0.01) var damping: float = 0.04
## The furthest the rope can ever go from hanging straight, in degrees.
@export_range(20.0, 80.0, 1.0) var max_angle: float = 52.0

@export_group("The stick")
## Pushing the way you are swinging, in metres per second per second.
@export_range(0.0, 5.0, 0.05) var pump: float = 1.7
## Pushing against the way you are swinging.
@export_range(0.0, 8.0, 0.05) var brake: float = 2.6
## Pushing across it, which curves the swing.
@export_range(0.0, 5.0, 0.05) var steer: float = 1.4

@export_group("Catching")
## How near the bottom of the rope your hands must come, in metres.
@export_range(0.2, 2.0, 0.05) var catch_radius: float = 0.9
## How much of the rope above the handhold can also be caught, in metres.
@export_range(0.0, 2.0, 0.05) var catch_above: float = 0.9
## How much of your flat speed goes into the swing as you catch it.
@export_range(0.0, 1.5, 0.05) var catch_keep: float = 1.0
## How long your body takes to settle onto the rope from where you caught it, in seconds.
@export_range(0.05, 0.6, 0.01) var catch_ease_seconds: float = 0.3
## How long after letting go before the rope can be caught again, unless you land first.
@export_range(0.0, 2.0, 0.05) var regrab_seconds: float = 0.6

@export_group("Leaping off")
## The upward kick added to your speed, in metres per second.
@export_range(0.0, 5.0, 0.1) var kick: float = 1.2
## Just after catching you cannot leap yet, for this long.
@export_range(0.0, 0.5, 0.01) var settle_seconds: float = 0.12
## A jump pressed this long before the catch is remembered.
@export_range(0.0, 0.5, 0.01) var early_jump_seconds: float = 0.15
## A leap that would fall this little short of a landing is helped onto it, in metres.
## 0 turns the help off.
@export_range(0.0, 1.5, 0.05) var nudge_reach: float = 0.5

@export_group("Sneak")
## Let go of sneak sooner than this and you drop. Hold it longer and it steadies the rope.
@export_range(0.05, 0.6, 0.01) var tap_seconds: float = 0.22
## How quickly holding sneak kills the swing.
@export_range(0.0, 6.0, 0.1) var steady_damping: float = 1.8
## How fast you turn on the rope while steadying, in degrees per second.
@export_range(30.0, 540.0, 10.0) var turn_speed: float = 220.0

@export_group("The body")
## How freely the body swings from the hands on its own: 0 is stiff along the rope.
## Only for show: it never changes the swing or the leap.
@export_range(0.0, 2.0, 0.05) var body_looseness: float = 1.0
## How far the legs are thrown the way the stick is held: 0 leaves them hanging.
@export_range(0.0, 1.5, 0.05) var leg_throw: float = 0.8
## How far the arms stretch as the rope takes your weight, in metres.
@export_range(0.0, 0.2, 0.01) var arm_give: float = 0.06
## How far the rope bows as you catch it, in metres.
@export_range(0.0, 0.5, 0.01) var rope_whip: float = 0.14

@export_group("The camera")
## How much the camera stays over the foot of the rope instead of following you: 0 follows.
@export_range(0.0, 1.0, 0.05) var camera_hold: float = 0.75
## How much further back it sits while you're on the rope, in metres.
@export_range(0.0, 3.0, 0.1) var camera_back: float = 2.5

@export_group("Hanging empty")
## How far the rope sways by itself, in degrees.
@export_range(0.0, 15.0, 0.5) var sway_angle: float = 3.0
