class_name ReefCut
extends Node3D
## The Dark Cut (#1143): a slot off the deep end of the ravine that you choose to swim into. The reef
## goes quiet, then dark, and at the end of it something very big is asleep: [ReefSleeper].
##
## tools/terrain/reef/places.json digs it, and tools/reef/compose_reef.py wedges the boulders in it.

## Once, when somebody has come right in to where she is.
signal reached

## The dark comes on along this line, from none at the first end to all of it at the second, and
## reaches this far from it, in metres.
const MOUTH: Vector3 = Vector3(3.0, -18.1, -56.2)
const DARKEST: Vector3 = Vector3(13.0, -22.0, -59.2)
const HALL: Vector2 = Vector2(2.6, 5.2)
## The room: its middle and how far it goes each way, x and z.
const ROOM: Rect2 = Rect2(12.0, -67.5, 24.0, 15.0)
## Above the first of these there is daylight in the room; below the second there's none.
const ROOF: Vector2 = Vector2(-13.0, -19.0)
## The quiet reaches this far out of the mouth: you hear it before you see it.
const HUSH: float = 6.0
## From further off than this there's no telling it is there, in metres.
const SEEN_FROM: float = 60.0
## Where she lies, along the far wall with her head by the lantern.
const BED: Vector3 = Vector3(24.4, -24.6, -63.6)
const HEADING: float = -PI / 2.0
## One breath of hers, in and out, in seconds. The sound is this long too.
const BREATH: float = 11.0

@export var swimmer: ReefSwimmer
@export var optics: ReefOptics
## The lantern by her head.
@export var lantern: ReefLantern
## The one that goes by at sea, who can't be in two places.
@export var passing: Starback

## How dark it is where the swimmer is, 0 to 1.
var dark: float = 0.0
## How far the reef's own noise has gone, 0 to 1.
var hush: float = 0.0
## Whether anybody has been in to her yet.
var found: bool = false
## Who counts how long they have kept still.
var watcher: ReefWatcher
var sleeper: ReefSleeper


func _ready() -> void:
	sleeper = ReefSleeper.new()
	sleeper.name = "Sleeper"
	sleeper.lantern = lantern
	add_child(sleeper)


func _physics_process(delta: float) -> void:
	var swims: bool = swimmer.is_swimming()
	var here: Vector3 = swimmer.middle() if swims else Vector3.UP * 100.0
	sleeper.feel(delta, here, swimmer.kicking,
			watcher.still_for if watcher != null else 0.0, dark_at(here) > 0.5)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var away: float = camera.global_position.distance_to(DARKEST)
	optics.set_cut(1.0 - smoothstep(SEEN_FROM * 0.8, SEEN_FROM, away))
	var here: Vector3 = swimmer.middle() if swimmer.is_swimming() else Vector3.UP * 100.0
	dark = dark_at(here)
	hush = maxf(dark, 1.0 - smoothstep(1.0, HUSH, here.distance_to(MOUTH)))
	if not found and dark > 0.95 and ROOM.has_point(Vector2(here.x, here.z)):
		found = true
		reached.emit()
	sleeper.show_her(hush > 0.0)
	# Without her model she never goes by, and mustn't be set going.
	if passing != null and ResourceLoader.exists(ReefSleeper.WHALE):
		# A passage already begun is let finish: she is out of sight of anybody in here.
		passing.set_physics_process(away > SEEN_FROM or not sleeper.is_here()
				or passing.get_child_count() > _routes())


## How dark the water is at [param spot], 0 to 1. The lens has the same sum (shut_in, in
## reef_optics.gdshaderinc): change both together.
static func dark_at(spot: Vector3) -> float:
	var way: Vector3 = DARKEST - MOUTH
	var along: float = clampf((spot - MOUTH).dot(way) / way.length_squared(), 0.0, 1.0)
	var hall: float = (1.0 - smoothstep(HALL.x, HALL.y, spot.distance_to(MOUTH + way * along))) \
			* smoothstep(0.0, 0.8, along)
	var out: Vector2 = (Vector2(spot.x, spot.z) - ROOM.get_center()).abs() - ROOM.size * 0.5
	var room: float = (1.0 - smoothstep(0.0, 1.5, out.max(Vector2.ZERO).length())) \
			* (1.0 - smoothstep(ROOF.y, ROOF.x, spot.y))
	return maxf(hall, room)


## How full of breath she is, [param seconds] into one: slowly in, held, slowly out, and a rest.
static func breath_at(seconds: float) -> float:
	var share: float = fposmod(seconds, BREATH) / BREATH
	return smoothstep(0.0, 0.36, share) * (1.0 - smoothstep(0.46, 0.88, share))


func _routes() -> int:
	return passing.find_children("*", "Marker3D", false, false).size()
