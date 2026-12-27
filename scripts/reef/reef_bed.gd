class_name ReefBed
extends RefCounted
## The reef's seabed as a map (#1143): how high the bed is, and how sheltered the water over
## it is, a metre apart. The sea's shader reads the same picture, so the waves the swimmer
## floats on are the waves you see. tools/terrain/lay_reef.gd writes it.

const MAP: String = "res://data/reef/bed.res"
## Where the map's first point is, in the world.
const FROM: Vector2 = Vector2(-128.0, -128.0)
## How much of the waves is left right at the shore.
const SHORE_WAVES: float = 0.22
## Off the map there is only the deep.
const DEEP: float = -170.0

static var _picture: Image
static var _texture: ImageTexture


static func picture() -> Image:
	if _picture == null:
		_picture = load(MAP) as Image
	return _picture


static func texture() -> ImageTexture:
	if _texture == null:
		_texture = ImageTexture.create_from_image(picture())
	return _texture


## The bed's height (x) and the water's shelter (y) at [param spot], x and z in the world.
static func at(spot: Vector2) -> Vector2:
	var map: Image = picture()
	var where: Vector2 = spot - FROM
	var size: Vector2i = map.get_size()
	if where.x < 0.0 or where.y < 0.0 or where.x >= size.x - 1 or where.y >= size.y - 1:
		return Vector2(DEEP, 0.0)
	var cell: Vector2i = Vector2i(where)
	var part: Vector2 = where - Vector2(cell)
	var near: Color = map.get_pixelv(cell).lerp(map.get_pixel(cell.x + 1, cell.y), part.x)
	var far: Color = map.get_pixel(cell.x, cell.y + 1).lerp(
			map.get_pixel(cell.x + 1, cell.y + 1), part.x)
	var got: Color = near.lerp(far, part.y)
	return Vector2(got.r, got.g)


## How much of the open sea's waves is left at [param spot].
static func waves_left(spot: Vector2) -> float:
	return lerpf(1.0, SHORE_WAVES, at(spot).y)
