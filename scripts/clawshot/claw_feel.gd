class_name ClawFeel
extends SwingFeel
## Every slider for getting about by claw on the experimental island, and which of the
## three ways of moving is being tried.

enum Model {
	## The winch always hauls you to where it bit, and keeps your speed.
	ASSISTED,
	## A weight on a chain and nothing else: the winch is slow, and swinging is up to you.
	PHYSICAL,
	## Hold the button and the winch hauls; let it go and you swing. The chain takes itself
	## in enough to clear the ground.
	HYBRID,
}

@export var model: Model = Model.HYBRID

@export_group("The winch")
## How hard it hauls, in metres per second per second.
@export_range(10.0, 160.0) var haul: float = 62.0
## The fastest it takes you, and the fastest you can go at all, in metres per second.
@export_range(8.0, 24.0) var winch_speed: float = 17.0
@export_range(12.0, 30.0) var top_speed: float = 21.0
## The same for the slow winch of the physical way.
@export_range(5.0, 80.0) var slow_haul: float = 30.0
@export_range(1.0, 14.0) var slow_winch_speed: float = 6.0

@export_group("Reeling in a swing")
## A short press while you swing takes in some chain, and you go round faster for it. For
## how long before the winch hauls you straight in instead, in seconds.
@export_range(0.0, 1.0, 0.05) var reel_for: float = 0.3
## How fast it takes chain in, in metres per second.
@export_range(1.0, 15.0, 0.5) var reel_speed: float = 6.0
## Swinging slower than this, the winch just hauls, in metres per second.
@export_range(0.0, 15.0, 0.5) var reel_from: float = 5.0

@export_group("Both claws")
## Whether the winch goes on hauling you while the other claw is on its way out.
@export var haul_on: bool = true
## Pressed too soon for a claw, the shot waits this long for one to be free, in seconds.
@export_range(0.0, 1.0, 0.05) var remember_press: float = 0.35
## Aiming, and with the holds at least this far apart as you see them, the second claw
## doesn't let go of the first: you hang between them, in degrees.
@export_range(30.0, 150.0, 5.0) var between_from: float = 60.0
## How hard both winches throw you through the gap, and the fastest you come out of it.
@export_range(10.0, 100.0, 1.0) var sling_haul: float = 26.0
@export_range(8.0, 21.0, 0.5) var sling_speed: float = 18.0
## How fast pulling back lets the chains out, in metres per second.
@export_range(0.0, 12.0, 0.5) var draw_back: float = 5.0

@export_group("In the air")
## How much speed the air takes: speed squared times this, in metres per second per second.
@export_range(0.0, 0.05) var air_drag: float = 0.006
## How hard the stick steers a swing.
@export_range(0.0, 20.0) var steer: float = 7.0
## How far your feet stay off the ground at the bottom of a swing, in metres.
@export_range(0.0, 3.0) var ground_clear: float = 0.9
## How fast the chain takes itself in to do that, in metres per second.
@export_range(0.0, 20.0) var take_in: float = 9.0

@export_group("Arriving")
## Nearer than this to where it bit, you've arrived.
@export_range(1.0, 4.0) var arrive_at: float = 2.1
## Going at least this fast with the stick pushed on, you vault an edge without stopping.
@export_range(0.0, 15.0) var vault_from: float = 4.0
## How much of your speed goes into the run on landing.
@export_range(0.0, 1.0) var run_on: float = 0.85
## The fastest you can come out of a landing running, in metres a second.
@export_range(5.0, 20.0, 0.5) var run_most: float = 15.0
## How fast that wears off holding forward, letting go of the stick, and pulling back, in
## metres a second each second.
@export_range(0.0, 60.0, 0.5) var run_fade: float = 6.0
@export_range(0.0, 60.0, 0.5) var run_stop: float = 20.0
@export_range(0.0, 60.0, 0.5) var run_brake: float = 40.0
## How quickly you can turn it, in radians a second.
@export_range(0.0, 10.0, 0.1) var run_steer: float = 2.6
## How much of your speed carries you up something you run into, from 0 to 1.
@export_range(0.0, 1.0, 0.05) var scramble: float = 0.45
## Slower than this, running into something just stops you, in metres a second.
@export_range(0.0, 20.0, 0.5) var scramble_from: float = 7.0

@export_group("Camera")
## How much further up you can look with the launchers in your hands, in degrees.
@export_range(0.0, 60.0, 1.0) var look_up: float = 50.0
## How much of that the lens does by itself, in degrees. Less puts the camera lower down
## behind you; more puts you lower in the picture.
@export_range(0.0, 45.0, 1.0) var head_tilt: float = 22.0
## How much further back the camera goes while you're off the ground, in metres.
@export_range(0.0, 4.0, 0.1) var stand_back: float = 1.0
## Looking up from the ground, how near the camera the grass parts, in metres.
@export_range(0.0, 5.0, 0.1) var grass_parts: float = 2.4

@export_group("On the chain")
## How fast you go up a chain by hand, and slide down it, in metres per second.
@export_range(0.0, 5.0, 0.1) var shimmy_up: float = 1.4
@export_range(0.0, 8.0, 0.1) var shimmy_down: float = 3.0
## How near the claw your hands can take you, in metres from it to your chest.
@export_range(0.8, 3.0, 0.1) var shimmy_least: float = 1.2
## How hard your feet push you along a wall you hang against, in metres a second each second.
@export_range(0.0, 30.0, 0.5) var wall_push: float = 15.0
## How quickly your feet steady you there once you stop pushing. 0 lets you swing on.
@export_range(0.0, 6.0, 0.1) var wall_steady: float = 1.5

@export_group("Climbing")
## Looking up a face, how far above you the claw goes for a hold, in metres. 0 takes only
## what the middle of the view is on.
@export_range(0.0, 12.0, 0.5) var climb_reach: float = 7.0
