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

## The rain's settings ([method eroded]): how far round a drop wears the
## ground (cells), how long it runs (steps), how much it keeps its heading,
## how much ground it can carry (and the least, on the flat), how fast it
## picks ground up and puts it down, how fast it gathers speed downhill and
## how fast it dries up.
const EROSION_RADIUS: int = 2
const EROSION_LIFE: int = 40
const EROSION_INERTIA: float = 0.08
const EROSION_CAPACITY: float = 0.6
const EROSION_LEAST: float = 0.01
const EROSION_WEAR: float = 0.1
const EROSION_DEPOSIT: float = 0.25
const EROSION_GRAVITY: float = 4.0
const EROSION_DRY: float = 0.02
## The most one drop wears away in one step (cells) and the fastest it runs:
## on a cliff, with nothing to hold it back, a drop would dig a pit.
const EROSION_BITE: float = 0.06
const EROSION_FASTEST: float = 4.0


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


## The grid worn by rain (#316): [param drops] drops of water land one at a
## time on the cells [param strength] allows (0 to 1 a cell: how much each
## may be worn or built up; 0 leaves it exactly as it is), run downhill
## picking up ground where they run fast and steep and dropping it where
## they slow, so slopes get gullies and ridges and fans of rubble gather at
## their feet. The classic droplet method. [param cell] is the grid's spacing
## in metres; [param sea] is the height below which a drop is lost. The same
## [param seed] always gives the same grid.
static func eroded(heights: PackedFloat32Array, width: int, height: int, cell: float,
		strength: PackedFloat32Array, drops: int, seed: int, sea: float = 0.0) -> PackedFloat32Array:
	# Heights in cells, so a slope is a plain difference between neighbours.
	var map: PackedFloat32Array = heights.duplicate()
	for i: int in map.size():
		map[i] /= cell
	var sea_level: float = sea / cell
	# The brush a drop wears the ground with: every cell within the radius,
	# weighted towards the middle.
	var brush_x: PackedInt32Array = PackedInt32Array()
	var brush_y: PackedInt32Array = PackedInt32Array()
	var brush_w: PackedFloat32Array = PackedFloat32Array()
	var total: float = 0.0
	for by: int in range(-EROSION_RADIUS, EROSION_RADIUS + 1):
		for bx: int in range(-EROSION_RADIUS, EROSION_RADIUS + 1):
			var reach: float = sqrt(float(bx * bx + by * by))
			if reach <= EROSION_RADIUS:
				brush_x.append(bx)
				brush_y.append(by)
				brush_w.append(1.0 - reach / (EROSION_RADIUS + 1.0))
				total += 1.0 - reach / (EROSION_RADIUS + 1.0)
	for i: int in brush_w.size():
		brush_w[i] /= total
	# Where drops may land: the cells that may be worn at all.
	var starts: PackedInt32Array = PackedInt32Array()
	for i: int in strength.size():
		if strength[i] > 0.5 and map[i] > sea_level:
			starts.append(i)
	if starts.is_empty():
		return heights.duplicate()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	for drop: int in drops:
		var start: int = starts[rng.randi() % starts.size()]
		var x: float = float(start % width) + rng.randf()
		var y: float = float(start / width) + rng.randf()
		var dir_x: float = 0.0
		var dir_y: float = 0.0
		var speed: float = 1.0
		var water: float = 1.0
		var carried: float = 0.0
		for step: int in EROSION_LIFE:
			var cx: int = int(x)
			var cy: int = int(y)
			if cx < 1 or cy < 1 or cx >= width - 2 or cy >= height - 2:
				break
			var fx: float = x - cx
			var fy: float = y - cy
			var at: int = cy * width + cx
			var h00: float = map[at]
			var h10: float = map[at + 1]
			var h01: float = map[at + width]
			var h11: float = map[at + width + 1]
			var here: float = h00 * (1.0 - fx) * (1.0 - fy) + h10 * fx * (1.0 - fy) \
					+ h01 * (1.0 - fx) * fy + h11 * fx * fy
			if here < sea_level:
				break
			var grad_x: float = (h10 - h00) * (1.0 - fy) + (h11 - h01) * fy
			var grad_y: float = (h01 - h00) * (1.0 - fx) + (h11 - h10) * fx
			dir_x = dir_x * EROSION_INERTIA - grad_x * (1.0 - EROSION_INERTIA)
			dir_y = dir_y * EROSION_INERTIA - grad_y * (1.0 - EROSION_INERTIA)
			var length: float = sqrt(dir_x * dir_x + dir_y * dir_y)
			if length < 0.0001:
				break
			dir_x /= length
			dir_y /= length
			x += dir_x
			y += dir_y
			var nx: int = int(x)
			var ny: int = int(y)
			if nx < 1 or ny < 1 or nx >= width - 2 or ny >= height - 2:
				break
			var gx: float = x - nx
			var gy: float = y - ny
			var to: int = ny * width + nx
			var there: float = map[to] * (1.0 - gx) * (1.0 - gy) + map[to + 1] * gx * (1.0 - gy) \
					+ map[to + width] * (1.0 - gx) * gy + map[to + width + 1] * gx * gy
			var fall: float = there - here
			var holds: float = maxf(-fall * speed * water * EROSION_CAPACITY, EROSION_LEAST)
			if carried > holds or fall > 0.0:
				# Slowing, or climbing out of a hollow: drop some of the load on
				# the four cells round where it was (filling the hollow if uphill).
				var drops_now: float = minf(fall, carried) if fall > 0.0 \
						else (carried - holds) * EROSION_DEPOSIT
				carried -= drops_now
				map[at] += drops_now * (1.0 - fx) * (1.0 - fy) * strength[at]
				map[at + 1] += drops_now * fx * (1.0 - fy) * strength[at + 1]
				map[at + width] += drops_now * (1.0 - fx) * fy * strength[at + width]
				map[at + width + 1] += drops_now * fx * fy * strength[at + width + 1]
			else:
				# Room for more: wear the ground round where it was, never
				# deeper than the fall it just made.
				var wears: float = minf(minf((holds - carried) * EROSION_WEAR, -fall), EROSION_BITE)
				for b: int in brush_w.size():
					var cell_at: int = at + brush_y[b] * width + brush_x[b]
					if cell_at < 0 or cell_at >= map.size():
						continue
					var taken: float = wears * brush_w[b] * strength[cell_at]
					map[cell_at] -= taken
					carried += taken
			speed = minf(sqrt(maxf(speed * speed - fall * EROSION_GRAVITY, 0.0)), EROSION_FASTEST)
			water *= 1.0 - EROSION_DRY
	for i: int in map.size():
		map[i] *= cell
	return map


## [param heights] with its sharpest creases eased: each cell moved
## [param amount] of the way (times its [param strength], 0 to 1) towards the
## average of itself and its eight neighbours, [param passes] times over.
static func softened(heights: PackedFloat32Array, width: int, height: int,
		strength: PackedFloat32Array, amount: float, passes: int) -> PackedFloat32Array:
	var current: PackedFloat32Array = heights
	for pass_index: int in passes:
		var source: PackedFloat32Array = current
		var rows: Array[PackedFloat32Array] = []
		rows.resize(height)
		var task: int = WorkerThreadPool.add_group_task(func(j: int) -> void:
			var row: PackedFloat32Array = PackedFloat32Array()
			row.resize(width)
			for i: int in width:
				var index: int = j * width + i
				var share: float = strength[index] * amount
				if share <= 0.0 or i == 0 or j == 0 or i == width - 1 or j == height - 1:
					row[i] = source[index]
					continue
				var sum: float = 0.0
				for dj: int in range(-1, 2):
					for di: int in range(-1, 2):
						sum += source[index + dj * width + di]
				row[i] = lerpf(source[index], sum / 9.0, share)
			rows[j] = row, height)
		WorkerThreadPool.wait_for_group_task_completion(task)
		var out: PackedFloat32Array = PackedFloat32Array()
		for row: PackedFloat32Array in rows:
			out.append_array(row)
		current = out
	return current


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
