class_name GroundFinish
extends RefCounted
## Finishing passes over a grid of ground heights (#316), run by the home
## island's build tool after [HomeIslandShape] has been sampled: the shape is
## a formula for one spot at a time, and some faults only show in how
## neighbouring spots sit together.
##
## A grid is a [PackedFloat32Array] of [param width] by [param height]
## heights, a row at a time. Nothing here knows about the island, so it is
## tested on small made-up grids.


## The grid with every bump narrower than about twice [param radius] cells
## taken off (a morphological opening with a square window: the lowest height
## within reach of each cell, then the highest of those). Flat ground, even
## slopes and the edges of broad steps come through unchanged; a spike or a
## thin fin of ground is cut down to the ground round it. Heights are never
## raised.
static func opened(heights: PackedFloat32Array, width: int, height: int,
		radius: int) -> PackedFloat32Array:
	var lowest: PackedFloat32Array = _window(heights, width, height, radius, true)
	return _window(lowest, width, height, radius, false)


## [param heights] with [method opened] laid over it where [param weights]
## (0 to 1 a cell) say, and never below [param floors] (a height a cell, or
## -INF for none): a cell already under its floor is left alone.
static func cut_down(heights: PackedFloat32Array, cut: PackedFloat32Array,
		weights: PackedFloat32Array, floors: PackedFloat32Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = heights.duplicate()
	for i: int in heights.size():
		var weight: float = weights[i]
		if weight <= 0.0 or heights[i] <= floors[i]:
			continue
		var target: float = maxf(minf(cut[i], heights[i]), floors[i])
		out[i] = lerpf(heights[i], target, weight)
	return out


# The lowest (or highest) height within [param radius] cells of each cell,
# along the rows and then down the columns, each row worked out on its own
# over the processor's cores.
static func _window(heights: PackedFloat32Array, width: int, height: int, radius: int,
		lowest: bool) -> PackedFloat32Array:
	var along: PackedFloat32Array = _pass(heights, width, height, radius, lowest, true)
	return _pass(along, width, height, radius, lowest, false)


static func _pass(heights: PackedFloat32Array, width: int, height: int, radius: int,
		lowest: bool, rows_first: bool) -> PackedFloat32Array:
	var rows: Array[PackedFloat32Array] = []
	rows.resize(height)
	var task: int = WorkerThreadPool.add_group_task(func(j: int) -> void:
		var row: PackedFloat32Array = PackedFloat32Array()
		row.resize(width)
		for i: int in width:
			var best: float = heights[j * width + i]
			for step: int in range(-radius, radius + 1):
				var si: int = clampi(i + step, 0, width - 1) if rows_first else i
				var sj: int = j if rows_first else clampi(j + step, 0, height - 1)
				var value: float = heights[sj * width + si]
				best = minf(best, value) if lowest else maxf(best, value)
			row[i] = best
		rows[j] = row, height)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out: PackedFloat32Array = PackedFloat32Array()
	for row: PackedFloat32Array in rows:
		out.append_array(row)
	return out
