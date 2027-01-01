class_name ReefFeel
extends Resource
## How swimming feels (#1143): every number a person might want to turn, in one place. It
## belongs to the reef alone; nothing on land reads it.

enum Breath {
	ENDLESS, ## You can stay down for ever.
	GENEROUS, ## You have one ring of it, and the sea brings you up when it's gone.
	DROWNS, ## The same, but going up is left to you, and it costs hearts if you don't (#1207).
}

@export_group("On the surface")
@export_range(0.5, 6.0, 0.1) var paddle_speed: float = 1.6
@export_range(0.5, 8.0, 0.1) var crawl_speed: float = 2.6
@export_range(0.5, 12.0, 0.1) var surface_grip: float = 3.4
## How high the body rides, from its feet to the water: the chin is clear at 1.15.
@export_range(0.8, 1.4, 0.01) var float_line: float = 1.13
## How much of the swell the camera leaves out, so the horizon stays easy to look at.
@export_range(0.0, 1.0, 0.05) var steady_view: float = 0.7

@export_group("Under the water")
@export_range(0.5, 6.0, 0.1) var swim_speed: float = 2.0
@export_range(0.5, 9.0, 0.1) var kick_speed: float = 3.2
@export_range(0.5, 5.0, 0.1) var rise_speed: float = 1.8
## How fast you turn, in degrees a second, stroking and kicking.
@export_range(60.0, 540.0, 10.0) var turn_rate: float = 270.0
## How long a stroke carries you: the drag while gliding, and while asking for nothing.
@export_range(0.1, 4.0, 0.05) var glide_drag: float = 0.55
@export_range(0.1, 6.0, 0.05) var stop_drag: float = 1.9
## How much of the way you're going turns with you, each second: high is crisp, low drifts.
@export_range(1.0, 20.0, 0.5) var carve: float = 7.0
@export_range(2.0, 12.0, 0.1) var push_off_speed: float = 4.2

@export_group("The view")
## How far over your back the view rides while you swim level, in degrees.
@export_range(0.0, 25.0, 1.0) var over_the_back: float = 11.0
## How much a hard kick opens it, as a part of the clawshot's rush.
@export_range(0.0, 1.0, 0.05) var kick_view: float = 0.5
## Look this far down and swim forward, and you dive, in degrees.
@export_range(20.0, 70.0, 1.0) var dive_look: float = 36.0

@export_group("In and out")
## How much of a fall or a flight is kept as you go in.
@export_range(0.0, 1.0, 0.05) var plunge_keeps: float = 0.72
@export_range(2.0, 7.0, 0.1) var leap_speed: float = 5.0
## The fastest a kick from below can throw you out of the water.
@export_range(2.0, 9.0, 0.1) var breach_speed: float = 7.0
## And the slowest that still clears it.
@export_range(2.0, 9.0, 0.1) var breach_least: float = 5.8
@export_range(0.5, 2.5, 0.05) var climb_height: float = 1.85

@export_group("Breath")
## The player's own ring of it ([Stamina]), the same one that sprinting spends.
@export var breath: Breath = Breath.DROWNS
## How long a full ring lasts under the water, swimming or hanging still.
@export_range(10.0, 180.0, 1.0) var breath_seconds: float = 40.0
## And kicking hard under it, and crawling on top.
@export_range(3.0, 60.0, 1.0) var kick_seconds: float = 16.0
@export_range(3.0, 60.0, 1.0) var crawl_seconds: float = 15.0
## The last of it, in seconds: the edges close in and your heart is loud.
@export_range(3.0, 40.0, 1.0) var warning_seconds: float = 10.0
## Paddling, it comes back this much as fast as it does floating.
@export_range(0.0, 1.0, 0.05) var paddle_rest: float = 0.35
## Drowning: how long out of breath before the first half a heart goes, in seconds, and how long
## between that and each one after.
@export_range(0.0, 10.0, 0.1) var drown_after: float = 1.5
@export_range(0.5, 10.0, 0.1) var drown_every: float = 2.0
## How much of the ring one gasp of air gives back.
@export_range(0.05, 1.0, 0.05) var gasp: float = 0.25
## How much lower they ride on top while they are drowning, in metres.
@export_range(0.0, 0.5, 0.01) var goes_under: float = 0.16

@export_group("Diving gear")
## Whether they have it: the sea lets them down into the deep and out past the lip (see
## [ReefCurrents]), and a breath under the water lasts longer.
@export var diving_gear: bool = false
@export_range(1.0, 5.0, 0.1) var gear_breath: float = 2.5
