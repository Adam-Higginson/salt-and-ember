@tool
class_name GrassPlot
extends RefCounted
## One square of island grass being worked out ([IslandGrass]), with its own
## copy of everything that decides what grows there: the ground's heights,
## paint and slopes, the paths, the clearings and the trees' shade.
##
## The copy is what lets a square grow on a background thread: nodes and the
## terrain may only be asked from the main thread, so [method take_ground] asks
## them all first, and [method grow] never touches one. Whatever changes on
## the island after that leaves the copy alone (the grass throws it away).

## Which square this is.
var cell: Vector2i = Vector2i.ZERO
## What grew, once [method grow] is done.
var grown: IslandGrass.Growth = null

## The grass's own settings (see [IslandGrass]).
var spacing: float = 0.2
var centre: Vector2 = Vector2.ZERO
var flower_chance: Vector2 = Vector2.ZERO
var flower_colors: PackedColorArray = PackedColorArray()
var shade_thins: float = 0.0
var shade_shortens: float = 0.0
var shade_darkens: float = 0.0
## See [member IslandGrass.overhang].
var overhang: float = INF

## What can change the grass here: the lamps, cottages and so on (x, z, how
## far is kept clear and the fade), the bare fields, the pressed paths, the
## footprints, the trees' shade and the built paths.
var clearers: PackedVector4Array = PackedVector4Array()
var fields: Array[Rect2] = []
var ribbons: Array[GrassPath.Ribbon] = []
var footprints: Array[GrassClearing.Footprint] = []
var shades: Array[CanopyShade] = []
var paths: IslandPaths.Pieces = null

## The terrain's own points, a row of [member _across] at a time from
## [member _low]: the height at each point, and the texture and tint of the
## ground between it and the next.
var _grid: float = 0.5
var _low: Vector2i = Vector2i.ZERO
var _across: int = 0
var _heights: PackedFloat32Array = PackedFloat32Array()
var _ids: PackedInt32Array = PackedInt32Array()
var _tints: PackedColorArray = PackedColorArray()


## Copies the ground of [param terrain] under [param rect] (world x and z).
## Main thread only.
func take_ground(terrain: Terrain3D, rect: Rect2) -> void:
	_grid = terrain.vertex_spacing
	_low = Vector2i((rect.position / _grid).floor())
	var high: Vector2i = Vector2i((rect.end / _grid).floor())
	# Two points more each way: a height is worked out between four of them,
	# and a slope from the drop to the next ones.
	_across = high.x - _low.x + 3
	var down: int = high.y - _low.y + 3
	var data: Terrain3DData = terrain.data
	var count: int = _across * down
	_heights.resize(count)
	_ids.resize(count)
	_tints.resize(count)
	for j: int in down:
		for i: int in _across:
			var index: int = j * _across + i
			var corner: Vector3 = Vector3(_low.x + i, 0.0, _low.y + j) * _grid
			var middle: Vector3 = corner + Vector3(0.5, 0.0, 0.5) * _grid
			_heights[index] = data.get_height(corner)
			_ids[index] = data.get_control_base_id(middle)
			if _ids[index] == IslandGrass.GRASS or _ids[index] == IslandGrass.MEADOW:
				_tints[index] = data.get_pixel(Terrain3DRegion.TYPE_COLOR, middle)


## Grows the whole square into [member grown], lowest rank first. Safe on any
## thread: it only reads this plot's own copy.
func grow() -> void:
	var made: IslandGrass.Growth = IslandGrass.Growth.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(cell.x, cell.y, IslandGrass.SEED))
	var per_side: int = roundi(IslandGrass.CHUNK / spacing)
	for j: int in per_side:
		_grow_row(made, rng, j, per_side)
	made.sort()
	grown = made


func _grow_row(made: IslandGrass.Growth, rng: RandomNumberGenerator, j: int,
		per_side: int) -> void:
	var corner: Vector2 = Vector2(cell) * IslandGrass.CHUNK
	for i: int in per_side:
		# Every draw is made whether the tuft is kept or not, so a square's
		# grass never depends on anything but its own seed.
		var jitter: Vector2 = Vector2(rng.randf(), rng.randf())
		var keep: float = rng.randf()
		var rank: float = rng.randf()
		var turn: float = rng.randf() * TAU
		var size: float = rng.randf()
		var pick: float = rng.randf()
		var hue: int = rng.randi()
		var at: Vector2 = corner + (Vector2(i, j) + jitter) * spacing
		# Each factor below can only thin the grass, so a spot the draw has
		# already left bare is left before the slower questions (#669).
		var here: Vector2 = cover(at.x, at.y, keep)
		if keep >= here.x:
			continue
		# Pressed-grass paths (#643): less, shorter, paler grass, and its flowers.
		var worn: Vector4 = pressed(at, float(hue & 1023) / 1024.0)
		# Under a tree's crown (#655): thinner, shorter and cooler.
		var shaded: float = shade(at)
		var thick: float = here.x * worn.x * (1.0 - shaded * shade_thins)
		if keep >= thick:
			continue
		var ground: float = height(at.x, at.y)
		if is_nan(ground):
			continue
		var tall: float = lerpf(0.7, 1.3, size) * lerpf(0.75, 1.0, thick) * _lushness(at)
		# Leave variation between tufts, even across a well-used verge.
		tall *= here.y * worn.y * (1.0 - shaded * shade_shortens)
		var tuft_basis: Basis = Basis(Vector3.UP, turn).scaled(
				Vector3(lerpf(0.85, 1.2, size), tall,
				lerpf(0.85, 1.2, size)))
		var place: Transform3D = Transform3D(tuft_basis, Vector3(at.x, ground - 0.02, at.y))
		var slope: Vector2 = _slope(at)
		if overhang < INF and _hangs(at, ground, slope):
			continue
		if pick < _flower_odds(at) * worn.z:
			made.flowers.append(place)
			made.flower_ranks.append(rank)
			made.flower_tints.append(flower_colors[hue % flower_colors.size()])
			made.flower_slopes.append(slope)
		else:
			made.blades.append(place)
			made.blade_ranks.append(rank)
			made.blade_tints.append(_tint(at).lerp(IslandGrass.PALE_TIP, worn.w).lerp(
					IslandGrass.SHADE_TIP, shaded * shade_darkens))
			made.blade_greens.append(_greenness(at))
			made.blade_slopes.append(slope)


## How thick the grass is at (x, z), 0 to 1 (x), and its share of its natural
## height (y). Density and height share the path lookup and the walk over the
## clearings. A spot whose thickness falls to [param keep] or below is bare:
## once it does, the rest is skipped (every later step only thins it).
func cover(x: float, z: float, keep: float = -1.0) -> Vector2:
	var index: int = _index(x, z)
	var id: int = _ids[index]
	if id != IslandGrass.GRASS and id != IslandGrass.MEADOW:
		return Vector2.ZERO
	var ground: float = height(x, z)
	if is_nan(ground):
		return Vector2.ZERO
	var thick: float = smoothstep(IslandGrass.SEA_CLEAR.x, IslandGrass.SEA_CLEAR.y, ground)
	var normal: Vector3 = normal_at(x, z)
	if not is_nan(normal.x):
		thick *= 1.0 - smoothstep(IslandGrass.SLOPE.x, IslandGrass.SLOPE.y,
				rad_to_deg(acos(clampf(normal.y, -1.0, 1.0))))
	if thick <= 0.0 or thick <= keep:
		return Vector2.ZERO
	var verge: float = 1.0
	if paths != null:
		var path: float = paths.capped_distance(x, z, IslandGrass.FULL_VERGE)
		thick *= smoothstep(IslandGrass.PATH_CLEAR.x, IslandGrass.PATH_CLEAR.y, path)
		if thick <= 0.0 or thick <= keep:
			return Vector2.ZERO
		verge = IslandGrass.verge_height(path)
	var edge: float = INF
	var at: Vector2 = Vector2(x, z)
	for spot: Vector4 in clearers:
		var distance: float = Vector2(spot.x, spot.y).distance_to(at)
		thick *= smoothstep(spot.z, spot.z + spot.w, distance)
		edge = minf(edge, distance - spot.z - spot.w)
	for field: Rect2 in fields:
		if field.has_point(at):
			return Vector2.ZERO
	var cleared: float = 0.0
	for footprint: GrassClearing.Footprint in footprints:
		cleared = maxf(cleared, footprint.weight_at(at))
	thick *= 1.0 - cleared
	if thick <= 0.0 or thick <= keep:
		return Vector2.ZERO
	# A yard still has flowers and soft grass. Overlapping verges take
	# the shorter height once so the junction never becomes a bald patch.
	var yard: float = lerpf(0.42, 1.0, smoothstep(0.38, IslandGrass.YARD_REACH, edge))
	return Vector2(clampf(thick, 0.0, 1.0), minf(verge, yard))


## What the pressed-grass paths do to a tuft at [param at]: x the share of the
## usual density, y of the height, z the flower multiplier, w how pale (the
## tint is moved that far towards [constant IslandGrass.PALE_TIP]).
## [param luck] is the tuft's own 0 to 1 draw.
func pressed(at: Vector2, luck: float) -> Vector4:
	var kept: Vector4 = Vector4(1.0, 1.0, 1.0, 0.0)
	for ribbon: GrassPath.Ribbon in ribbons:
		var change: Vector4 = ribbon.change_at(at, luck)
		# A path that doesn't reach here changes nothing (z is 1), so flower
		# boosts and cuts from different paths multiply.
		kept = Vector4(minf(kept.x, change.x), minf(kept.y, change.y), kept.z * change.z,
				maxf(kept.w, change.w))
	return kept


## How shaded the ground at [param at] is by the trees' crowns, 0 to 1: the
## deepest of the shade maps.
func shade(at: Vector2) -> float:
	var deepest: float = 0.0
	for map: CanopyShade in shades:
		deepest = maxf(deepest, map.shade_at(at))
	return deepest


## The ground's height at (x, z), worked out between the terrain's points as
## [method GroundSnap.height_at] does, or NAN where there is none.
func height(x: float, z: float) -> float:
	var index: int = _index(x, z)
	var tx: float = x / _grid - floorf(x / _grid)
	var tz: float = z / _grid - floorf(z / _grid)
	var a: float = _heights[index]
	var b: float = _heights[index + 1]
	var c: float = _heights[index + _across]
	var d: float = _heights[index + _across + 1]
	if is_nan(a) or is_nan(b) or is_nan(c) or is_nan(d):
		return a
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


## The way the ground faces at (x, z), blended between the terrain's points as
## [method Terrain3DData.get_normal] does, or NAN where there is no ground.
func normal_at(x: float, z: float) -> Vector3:
	var index: int = _index(x, z)
	var tx: float = x / _grid - floorf(x / _grid)
	var tz: float = z / _grid - floorf(z / _grid)
	var near: Vector2 = _drop(index).lerp(_drop(index + 1), tx)
	var far: Vector2 = _drop(index + _across).lerp(_drop(index + _across + 1), tx)
	var drop: Vector2 = near.lerp(far, tz)
	return Vector3(drop.x, _grid, drop.y).normalized()


# How far the ground falls from the point at [param index] to the next along x
# and along z.
func _drop(index: int) -> Vector2:
	return Vector2(_heights[index] - _heights[index + 1],
			_heights[index] - _heights[index + _across])


func _index(x: float, z: float) -> int:
	return (floori(z / _grid) - _low.y) * _across + floori(x / _grid) - _low.x


## The ground's rise per metre along x and z at [param at], from its normal, so
## blades scattered across a tuft's patch sit on a bank. Ground steeper than
## 60 degrees (no grass grows there) counts as flat.
func _slope(at: Vector2) -> Vector2:
	var normal: Vector3 = normal_at(at.x, at.y)
	if is_nan(normal.x) or normal.y < 0.5:
		return Vector2.ZERO
	return Vector2(-normal.x / normal.y, -normal.z / normal.y)


# Whether the ground falls away from under a tuft, which would leave its outer blades in the air.
func _hangs(at: Vector2, ground: float, slope: Vector2) -> bool:
	var reach: float = maxf(spacing * 1.3, 0.42)
	for i: int in 8:
		var way: Vector2 = Vector2.from_angle(i * TAU / 8.0) * reach
		var under: float = height(at.x + way.x, at.y + way.y)
		if under < ground + slope.dot(way) - overhang:
			return true
	return false


## The ground's own tint at [param at] (the terrain's colour map), so the
## blades take on the warm and cool patches the ground is painted with.
func _tint(at: Vector2) -> Color:
	var tint: Color = _tints[_index(at.x, at.y)]
	if is_nan(tint.r):
		return Color.WHITE
	return Color(tint.r, tint.g, tint.b, 1.0)


## How likely a cell is to grow flowers rather than grass: in patches, from
## a slow noise over the island.
func _flower_odds(at: Vector2) -> float:
	var patch: float = smoothstep(0.55, 0.85, IslandGrass.noise_at(at * 0.22))
	return lerpf(flower_chance.x, flower_chance.y, patch)


## How green a tuft's tips are, 0 (dry gold) to 1: in broad patches, greener
## higher up the island, where the headlands' salt wind doesn't reach.
func _greenness(at: Vector2) -> float:
	var patch: float = smoothstep(0.25, 0.75,
			IslandGrass.noise_at(at * 0.07 + Vector2(-13.0, 52.0)))
	var away: float = smoothstep(45.0, 25.0, at.distance_to(centre))
	return clampf(patch * 0.7 + away * 0.3, 0.0, 1.0)


## Some stretches grow longer grass than others, in broad patches.
func _lushness(at: Vector2) -> float:
	return lerpf(0.8, 1.35, smoothstep(0.3, 0.8,
			IslandGrass.noise_at(at * 0.09 + Vector2(31.0, 17.0))))
