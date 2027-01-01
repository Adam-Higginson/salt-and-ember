class_name GroundBlocker
extends OccluderInstance3D
## Tells the renderer what the lie of the land hides, so the far side of a hill isn't drawn
## (#1215). From the beach, most of what was drawn looking inland was behind the hill.
##
## It is a plain copy of the ground for the renderer to look behind, never seen itself. Each
## square of it lies under the lowest of the ground it stands for, so it never hides anything
## the real ground doesn't. It is made again whenever the ground is reshaped. Only the player's
## own view uses it, and shadows are still cast by what is hidden.

## How many of the terrain's own squares one of these is across.
const ACROSS: int = 8
## How far under the lowest ground it lies, in metres. The renderer looks behind it in a coarse
## picture, several of the screen's pixels to one of its own, so with less than this small things
## just showing over a far ridge were lost.
const UNDER: float = 1.5
## Ground lower than this hides next to nothing, and is left out.
const LOW: float = 0.5

# How many there are. The first turns the renderer's checking on, and the last turns it off.
static var _standing: int = 0

var _terrain: Terrain3D
var _stale: bool = true
var _seen_by: Viewport


## One standing in for [param terrain], added to it.
static func under(terrain: Terrain3D) -> GroundBlocker:
	var blocker: GroundBlocker = GroundBlocker.new()
	blocker.name = "GroundBlocker"
	blocker._terrain = terrain
	# The terrain's heights are the world's, wherever its node is.
	blocker.top_level = true
	terrain.data.height_maps_changed.connect(blocker._on_reshaped)
	terrain.data.maps_edited.connect(blocker._on_reshaped.unbind(1))
	terrain.add_child(blocker)
	return blocker


func _enter_tree() -> void:
	_standing += 1
	_seen_by = get_viewport()
	_seen_by.use_occlusion_culling = true


func _exit_tree() -> void:
	_standing -= 1
	if _standing == 0 and is_instance_valid(_seen_by):
		_seen_by.use_occlusion_culling = false


func _process(_delta: float) -> void:
	# Once the frame's reshaping is over, as the bay does a good deal of it.
	set_process(false)
	if _stale:
		rebuild()


## Makes it again from the ground as it is now.
func rebuild() -> void:
	_stale = false
	var lows: Dictionary[Vector2i, float] = {}
	var size: int = _terrain.region_size
	for region: Vector2i in _terrain.data.get_region_locations():
		for x: int in size / ACROSS:
			for z: int in size / ACROSS:
				var square: Vector2i = region * (size / ACROSS) + Vector2i(x, z)
				var low: float = _lowest(square)
				if is_finite(low):
					lows[square] = low - UNDER
	var across: float = _terrain.vertex_spacing * ACROSS
	var corners: Dictionary[Vector2i, int] = {}
	var points: PackedVector3Array = []
	var order: PackedInt32Array = []
	for square: Vector2i in lows:
		var round_it: PackedInt32Array = []
		for step: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			var corner: Vector2i = square + step
			if not corners.has(corner):
				# Under every square that meets here, so each square is under its own ground.
				var height: float = INF
				for back: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
					if lows.has(corner - back):
						height = minf(height, lows[corner - back])
				corners[corner] = points.size()
				points.append(Vector3(corner.x * across, height, corner.y * across))
			round_it.append(corners[corner])
		order.append_array([round_it[0], round_it[1], round_it[2],
				round_it[1], round_it[3], round_it[2]])
	var made: ArrayOccluder3D = ArrayOccluder3D.new()
	if not order.is_empty():
		made.set_arrays(points, order)
	occluder = made


# The lowest ground in a square, or INF if it is low-lying or has a hole to see through.
func _lowest(square: Vector2i) -> float:
	var grid: float = _terrain.vertex_spacing
	var from: Vector2i = square * ACROSS
	var middle: Vector2i = from + Vector2i.ONE * (ACROSS / 2)
	# Most of the map is sea, which one look settles.
	if not _terrain.data.get_height(Vector3(middle.x * grid, 0.0, middle.y * grid)) > LOW:
		return INF
	var low: float = INF
	for x: int in range(from.x, from.x + ACROSS + 1):
		for z: int in range(from.y, from.y + ACROSS + 1):
			var height: float = _terrain.data.get_height(Vector3(x * grid, 0.0, z * grid))
			if not height > LOW:
				return INF
			low = minf(low, height)
	return low


func _on_reshaped() -> void:
	_stale = true
	set_process(true)
