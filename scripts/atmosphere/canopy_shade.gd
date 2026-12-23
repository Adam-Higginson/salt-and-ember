@tool
class_name CanopyShade
extends RefCounted
## A wood's canopy shade map (#655): how much of the ground under a set of
## tree crowns is in shade, as a small picture over the wood's world rectangle.
## Each crown paints a soft disc, stronger under big old trees, and where
## crowns overlap the shade is the stronger of them (never more than 1).
##
## [TreePlanter] builds one and offers it by [method shade_at] to anything in
## the [constant GROUP] (the near grass reads it; so can the understory).

## The group of nodes that have a [code]shade_at(ground: Vector2) -> float[/code],
## a [code]shade_rect() -> Rect2[/code] (world x and z) and a
## [code]shade_map() -> CanopyShade[/code]. A map is never changed once built, so
## the grass can ask it from a background thread.
const GROUP: StringName = &"canopy_shade"
## How far inside a crown's edge the shade is already full, and how far past it
## the shade lasts, as shares of the crown's radius.
const FULL_INSIDE: float = 0.55
const FADE_PAST: float = 1.1

## The world rectangle (x, z) the map covers.
var rect: Rect2 = Rect2()
## Metres a pixel covers.
var cell: float = 0.5
var _image: Image = null


## Builds the map from [param crowns]: each a [Dictionary] with [code]at[/code]
## (a [Vector2], world x and z), [code]radius[/code] and [code]strength[/code]
## (0 to 1), over [param cell_size]-metre pixels. No crowns: an empty map, shade 0.
static func build(crowns: Array[Dictionary], cell_size: float) -> CanopyShade:
	var made: CanopyShade = CanopyShade.new()
	made.cell = maxf(cell_size, 0.1)
	if crowns.is_empty():
		return made
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for crown: Dictionary in crowns:
		var at: Vector2 = crown["at"]
		var radius: float = crown["radius"]
		var reach: float = radius * FADE_PAST
		low = low.min(at - Vector2(reach, reach))
		high = high.max(at + Vector2(reach, reach))
	made.rect = Rect2(low, high - low)
	var size: Vector2i = Vector2i(
			clampi(ceili(made.rect.size.x / made.cell), 1, 2048),
			clampi(ceili(made.rect.size.y / made.cell), 1, 2048))
	# A very wide wood gets coarser pixels rather than a huge picture.
	made.cell = maxf(made.cell, maxf(made.rect.size.x / size.x, made.rect.size.y / size.y))
	# The rectangle is whole pixels, so the picture and the world agree.
	made.rect.size = Vector2(size) * made.cell
	made._image = Image.create(size.x, size.y, false, Image.FORMAT_R8)
	for crown: Dictionary in crowns:
		var at: Vector2 = crown["at"]
		var radius: float = crown["radius"]
		var strength: float = crown["strength"]
		made._paint(at, radius, strength)
	return made


## How shaded the ground at world ([param ground].x, [param ground].y) is, 0 to 1.
func shade_at(ground: Vector2) -> float:
	if _image == null or not rect.has_point(ground):
		return 0.0
	var spot: Vector2 = (ground - rect.position) / cell - Vector2(0.5, 0.5)
	var x0: int = floori(spot.x)
	var y0: int = floori(spot.y)
	var fx: float = spot.x - float(x0)
	var fy: float = spot.y - float(y0)
	var top: float = lerpf(_pixel(x0, y0), _pixel(x0 + 1, y0), fx)
	var bottom: float = lerpf(_pixel(x0, y0 + 1), _pixel(x0 + 1, y0 + 1), fx)
	return lerpf(top, bottom, fy)


## Whether there is any shade at all (a wood with crowns).
func is_empty() -> bool:
	return _image == null


## The map as a picture, for a ground tint: one channel, shade 0 to 1.
func image() -> Image:
	return _image


func _pixel(x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= _image.get_width() or y >= _image.get_height():
		return 0.0
	return _image.get_pixel(x, y).r


func _paint(at: Vector2, radius: float, strength: float) -> void:
	var reach: float = radius * FADE_PAST
	var from: Vector2i = Vector2i(((at - Vector2(reach, reach) - rect.position) / cell).floor())
	var to: Vector2i = Vector2i(((at + Vector2(reach, reach) - rect.position) / cell).ceil())
	for y: int in range(maxi(from.y, 0), mini(to.y, _image.get_height() - 1) + 1):
		for x: int in range(maxi(from.x, 0), mini(to.x, _image.get_width() - 1) + 1):
			var here: Vector2 = rect.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * cell
			var out: float = here.distance_to(at) / maxf(radius, 0.01)
			var weight: float = 1.0 - smoothstep(FULL_INSIDE, FADE_PAST, out)
			if weight <= 0.0:
				continue
			var shade: float = weight * strength
			var old: float = _image.get_pixel(x, y).r
			if shade > old:
				_image.set_pixel(x, y, Color(shade, 0.0, 0.0, 1.0))
