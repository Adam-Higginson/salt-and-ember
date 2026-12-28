class_name ReefSurf
extends RefCounted
## The waves that come in to the reef's shore (#1143): when each gets where, how tall it stands
## and where it breaks. The same sums as shaders/reef/reef_surf.gdshaderinc, so the swimmer
## floats on the wave you see: change both together. The map is baked from the seabed by
## tools/terrain/reef/surf_map.py, and laid by tools/terrain/lay_reef.gd.

const MAP: String = "res://data/reef/surf.res"
## Seconds from one wave to the next.
const EVERY: float = 6.5
## How quickly a swimmer comes up to the speed of a wave that has hold of them.
const HOLD: float = 9.0

static var _picture: Image
static var _texture: ImageTexture

## How far the water is lifted here, in metres.
var level: float = 0.0
## 0 while it only rolls, 1 when it is about to fall.
var steep: float = 0.0
## 0 while it is whole, 1 when it is white water.
var broken: float = 0.0
## Metres since the crest went by, and less than 0 while it is still to come.
var behind: float = 99.0
var tall: float = 0.0
## How fast the wave goes, and which way (x and z).
var pace: float = 0.0
var way: Vector2 = Vector2(0.0, 1.0)
## Which wave this is, counting from the start.
var number: int = 0


static func picture() -> Image:
	if _picture == null:
		_picture = load(MAP) as Image
	return _picture


static func texture() -> ImageTexture:
	if _texture == null:
		_texture = ImageTexture.create_from_image(picture())
	return _texture


## The wave at [param spot] (x and z), [param time] seconds in, when the biggest of a set is
## [param height] metres tall out at sea.
static func at(spot: Vector2, time: float, height: float) -> ReefSurf:
	var here: ReefSurf = ReefSurf.new()
	var where: Vector2 = spot - ReefBed.FROM
	var uv: Vector2 = (where + Vector2(0.5, 0.5)) / Vector2(256.0, 384.0)
	if height <= 0.0 or uv.x < 0.0 or uv.y < 0.0 or uv.x > 1.0 or uv.y > 1.0:
		return here
	var map: Color = _read(where)
	var open: float = map.b * smoothstep(0.0, 0.12, uv.x) * (1.0 - smoothstep(0.88, 1.0, uv.x)) \
			* smoothstep(0.14, 0.2, uv.y)
	if open < 0.01:
		return here
	var bed: float = -ReefBed.at(spot).x
	var deep: float = maxf(bed, 0.0)
	here.way = Vector2(map.a, sqrt(maxf(1.0 - map.a * map.a, 0.0)))
	here.pace = clampf(1.5 + 1.8 * sqrt(deep), 1.6, 4.4)
	var wander: float = 0.45 * sin(spot.x * 0.11 + 1.0) + 0.3 * sin(spot.x * 0.27 - spot.y * 0.13)
	var turn: float = (time - map.r - wander) / EVERY
	here.number = floori(turn)
	here.behind = (turn - here.number - 0.5) * EVERY * here.pace
	var grown: float = height * _size(here.number, spot) * open \
			* clampf(pow(1.6 / maxf(deep, 0.2), 0.3), 0.7, 1.6)
	var most: float = 0.78 * deep + 0.09
	here.steep = smoothstep(0.28, 0.85, grown / most)
	here.broken = smoothstep(0.66, 1.1, grown / most)
	here.tall = minf(grown, most)
	var front: float = lerpf(3.2, 0.7, here.steep)
	var along: float = here.behind / (front if here.behind < 0.0 else lerpf(4.2, 2.8, here.steep))
	var dip: float = (here.behind + front * 2.1) / (front * 1.2)
	here.level = here.tall * (exp(-along * along) - 0.16 * exp(-dip * dip))
	here.level += height * 0.8 * _run_up(spot, time - map.g - wander) * open \
			* (1.0 - smoothstep(0.1, 0.9, bed))
	return here


## Which way and how hard the wave carries a swimmer, in metres a second.
func carries() -> Vector2:
	var face: float = exp(-pow((behind + 0.4) / 1.5, 2.0))
	return way * face * pace * (0.35 * steep + 0.55 * broken) * clampf(tall / 0.4, 0.0, 1.0)


## Whether the wave has hold of a swimmer who would move by [param swims] in still water: they
## swim its way, and it is tall enough and just reaching them.
func catches(swims: Vector2) -> bool:
	return swims.length() > 0.7 and swims.normalized().dot(way) > 0.6 and tall > 0.18 \
			and behind > -2.6 and behind < 2.0


## Whether the crest has gone by here since [param before], which was [member behind] then.
## A jump of more than a few metres is the next wave coming into view, not this one passing.
func passed_since(before: float) -> bool:
	return before < 0.0 and behind >= 0.0 and behind - before < 2.0


## How a swimmer moves on the wave, who would move by [param swims] in still water. It pushes
## anyone along; whoever swims its way as it reaches them stays on its face, all the way in.
func ride(swims: Vector2) -> Vector2:
	if not catches(swims):
		return swims + carries()
	# A little ahead of the crest is where it holds you, and it draws you back there.
	var holds: float = pace + clampf((behind + 0.5) * 1.6, -1.5, 0.7)
	return swims + way * maxf(holds - swims.dot(way), 0.0)


static func _run_up(spot: Vector2, seconds: float) -> float:
	var up: float = seconds / EVERY - 0.5
	var which: int = floori(up)
	var ran: float = (up - which) * EVERY
	var climbs: float = sin(PI * 0.5 * ran / 1.5) if ran < 1.5 else 1.0 - smoothstep(1.5, 5.6, ran)
	return _size(which, spot) * climbs


static func _size(which: int, spot: Vector2) -> float:
	var in_set: float = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(which * 0.8976), 1.4)
	return in_set * (0.8 + 0.2 * sin(spot.x * 0.17 + which * 2.3)
			+ 0.14 * sin(spot.x * 0.41 - spot.y * 0.13 + which * 4.1))


static func _read(where: Vector2) -> Color:
	var map: Image = picture()
	var spot: Vector2 = where.clamp(Vector2.ZERO, Vector2(map.get_size()) - Vector2(1.001, 1.001))
	var cell: Vector2i = Vector2i(spot)
	var part: Vector2 = spot - Vector2(cell)
	var near: Color = map.get_pixelv(cell).lerp(map.get_pixel(cell.x + 1, cell.y), part.x)
	var far: Color = map.get_pixel(cell.x, cell.y + 1).lerp(
			map.get_pixel(cell.x + 1, cell.y + 1), part.x)
	return near.lerp(far, part.y)
