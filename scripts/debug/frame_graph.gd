class_name FrameGraph
extends Control
## A small line of recent frame times for the debug overlay (#688): a stutter
## shows as a spike. Faint lines mark 60 fps and 30 fps; anything slower than
## [constant TOP_MS] runs off the top.

## The frame time at the top of the graph, in milliseconds.
const TOP_MS: float = 50.0
## The frame times the faint lines mark: 60 fps and 30 fps.
const MARKS_MS: Array[float] = [1000.0 / 60.0, 1000.0 / 30.0]
const LINE: Color = Color(0.55, 0.9, 0.6)
const SLOW: Color = Color(1.0, 0.45, 0.35)
const MARK: Color = Color(1.0, 1.0, 1.0, 0.18)

## The frame times drawn, in milliseconds, oldest first.
var frames: PackedFloat32Array = PackedFloat32Array()
## How many frames fill the width.
var capacity: int = 120


func _init() -> void:
	custom_minimum_size = Vector2(300, 36)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param times] (milliseconds, oldest first).
func show_frames(times: PackedFloat32Array) -> void:
	frames = times
	queue_redraw()


func _draw() -> void:
	for mark: float in MARKS_MS:
		var y: float = _y(mark)
		draw_line(Vector2(0, y), Vector2(size.x, y), MARK)
	if frames.size() < 2:
		return
	var step: float = size.x / maxf(capacity - 1, 1)
	# Newest at the right edge, so a part-filled graph grows in from the right.
	var left: float = size.x - step * (frames.size() - 1)
	var points: PackedVector2Array = PackedVector2Array()
	var colours: PackedColorArray = PackedColorArray()
	for index: int in frames.size():
		points.append(Vector2(left + step * index, _y(frames[index])))
		colours.append(SLOW if frames[index] > FrameSampler.HITCH_MS else LINE)
	draw_polyline_colors(points, colours)


func _y(milliseconds: float) -> float:
	return size.y * (1.0 - clampf(milliseconds / TOP_MS, 0.0, 1.0))
