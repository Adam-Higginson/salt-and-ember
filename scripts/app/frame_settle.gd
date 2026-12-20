class_name FrameSettle
extends RefCounted
## Waits, under a cover, until a new scene's frames come quickly (#675).
##
## A scene's first frames are its start-up: the grass grows round the camera,
## the renderer builds what it needs to draw, deferred set-up runs. On the
## home island some of those frames take a quarter of a second, so a fade that
## started straight away would stutter. Under the cover nobody sees them.
##
## The scene's first frame is its own start-up, whatever it costs (on the home
## island, seconds). After that a slow machine may never have quick frames, so
## it never waits longer than [member most_seconds] more.

## How many frames in a row must come quickly.
const QUICK_FRAMES: int = 4
## How long a quick frame may take, in milliseconds.
const QUICK_MS: float = 50.0

## The longest it waits after the scene's first frame, in seconds. Tests set
## it to 0: one frame, so a flow takes the same number of frames however busy
## the machine is.
static var most_seconds: float = 3.0

var _quick: int = 0
var _waited: float = 0.0


## Waits on [param tree]'s frames until the scene has settled: its first
## frame, then until frames come quickly. With [Seeding] on every frame counts
## as quick, so the wait is the same length every run.
static func wait(tree: SceneTree) -> void:
	await tree.process_frame
	if most_seconds <= 0.0:
		return
	var watch: FrameSettle = FrameSettle.new()
	var last: int = Time.get_ticks_usec()
	while true:
		await tree.process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = 0.0 if Seeding.is_on() else (now - last) / 1000.0
		last = now
		if watch.frame(ms):
			return


## Counts a frame that took [param ms] milliseconds, and says whether the
## scene has now settled (or the wait has gone on long enough).
func frame(ms: float) -> bool:
	_waited += ms / 1000.0
	_quick = _quick + 1 if ms < QUICK_MS else 0
	return _quick >= QUICK_FRAMES or _waited >= most_seconds
