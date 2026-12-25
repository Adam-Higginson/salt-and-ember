class_name Resolution
extends RefCounted
## The sizes the Resolution setting offers (#1010), and the sums behind them.
## [GameSettings] keeps the choice and puts it in force.
##
## Godot covers the screen in fullscreen and never changes the monitor's own
## mode, so there a resolution is how finely the 3D world is drawn before it is
## fitted to the screen. Menus and words are always drawn at the screen's size.
## In a window it is the size of the window.

## The heights offered below a screen's own, tallest first.
const HEIGHTS: PackedInt32Array = [2160, 1440, 1080, 900, 720]
## The windows offered, biggest first.
const WINDOWS: Array[Vector2i] = [Vector2i(3840, 2160), Vector2i(2560, 1440),
		Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720)]
## The height that stands for the screen's own, whichever screen that is.
const NATIVE: int = 0

## Stands in for a screen the game covers, in the tests, which have none.
static var stand_in: Vector2i = Vector2i.ZERO


## The heights to offer on a [param screen]: its own first, then the smaller ones.
static func heights_for(screen: Vector2i) -> PackedInt32Array:
	var heights: PackedInt32Array = [NATIVE]
	for height: int in HEIGHTS:
		if height < screen.y:
			heights.append(height)
	return heights


## The height after [param height] on [param screen], round to its own after the last.
## A height kept from a bigger screen counts as this one's own, which it shows as.
static func next_height(height: int, screen: Vector2i) -> int:
	var heights: PackedInt32Array = heights_for(screen)
	return heights[(maxi(heights.find(height), 0) + 1) % heights.size()]


## The size [param height] comes to in the shape of [param screen].
static func size_for(height: int, screen: Vector2i) -> Vector2i:
	if height == NATIVE or height >= screen.y:
		return screen
	return Vector2i(roundi(float(screen.x) * height / screen.y), height)


## How much of [param screen]'s height [param height] is, never over 1.
static func share(height: int, screen: Vector2i) -> float:
	if height == NATIVE or height >= screen.y:
		return 1.0
	return float(height) / screen.y


## The next window smaller than [param now] that fits in [param room], round to
## the biggest that fits. The same size again if none does.
static func next_window(now: Vector2i, room: Vector2i) -> Vector2i:
	var biggest: Vector2i = now
	var found: bool = false
	for size: Vector2i in WINDOWS:
		if size.x > room.x or size.y > room.y:
			continue
		if size.y < now.y:
			return size
		if not found:
			biggest = size
			found = true
	return biggest


## "1920x1080".
static func words(size: Vector2i) -> String:
	return "%dx%d" % [size.x, size.y]
