extends "res://scripts/cleaning/cleaning_surface.gd"
## Two trails lead away from the mat, one turning towards the stairs.
const SIZE := Vector2i(320, 224)
const PRINTS: Array[Vector3] = [
	Vector3(173,28,.23), Vector3(180,78,.39), Vector3(127,115,.82),
	Vector3(101,164,1.14), Vector3(41,161,1.41),
	Vector3(215,32,-.39), Vector3(260,74,-.16),
	Vector3(233,128,.07), Vector3(269,181,-.2)]
var damp: Image = Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_R8)


func _init() -> void:
	super(SIZE, 23.)
	mask.fill(Color.BLACK)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 696
	for i: int in PRINTS.size():
		_stamp(PRINTS[i], i % 2 == 0, i < 5, rng)
	# A brush load depends on how much mud is present, not bare timber area.
	var soil: float = 0.
	for y: int in SIZE.y:
		for x: int in SIZE.x:
			soil += mask.get_pixel(x,y).r
	soil_limit = soil / SIZE.x / SIZE.y * .09
	moisture_limit = .058
	soil_load = soil * 1.2
	# Most mud sticks between the bristles until the brush is rinsed.
	smear_fraction = .16


func _stamp(mark: Vector3, left: bool, small: bool, rng: RandomNumberGenerator) -> void:
	var centre: Vector2 = Vector2(mark.x,mark.y)
	for y: int in range(-34,35):
		for x: int in range(-34,35):
			var coord: Vector2i = Vector2i(centre) + Vector2i(x,y)
			if not Rect2i(Vector2i.ZERO,SIZE).has_point(coord):
				continue
			var p: Vector2 = Vector2(x,y).rotated(-mark.z)
			p.x *= -1. if left else 1.
			if small:
				p *= 1.13
			var toe: float = ((p - Vector2(1.,10.))/Vector2(12.,16.)).length()
			var heel: float = ((p + Vector2(1.,17.))/Vector2(9.7,9.)).length()
			var arch: float = ((p + Vector2(5.,6.))/Vector2(4.,12.)).length()
			var edge: float = minf(toe,minf(heel,arch))
			var strength: float = 1. - smoothstep(.82,1.13,edge + rng.randf_range(-.12,.12))
			if strength == 0.:
				continue
			var tread: float = p.y - absf(p.x)*(.52 if small else .18)
			if fposmod(tread,6.) < 1.8 and edge < .83:
				strength *= .28
			_mud(coord, strength*rng.randf_range(.62,1.))
	for i: int in 31:
		var r: float = rng.randf_range(.6,2.6)
		var pos: Vector2i = Vector2i(centre + Vector2(rng.randf_range(-17.,17.),rng.randf_range(-26.,26.)).rotated(mark.z))
		for y: int in range(-2,3):
			for x: int in range(-2,3):
				if Vector2(x,y).length() < r:
					_mud(pos+Vector2i(x,y),rng.randf_range(.25,.81))


func _mud(coord: Vector2i, strength: float) -> void:
	if Rect2i(Vector2i.ZERO,SIZE).has_point(coord):
		mask.set_pixelv(coord,Color(maxf(mask.get_pixelv(coord).r,strength),0,0))


func _scrub(before: Color, amount: float) -> Color:
	# The first pass wets the crust. Return strokes break it up.
	var result: Color = before
	result.g += amount*.52
	result.r = maxf(0.,before.r - amount*(.016 + .23*before.g))
	result.b += amount*(.045 + before.r*.28)
	result.a = minf(1.,before.a + before.r - result.r)
	return result


func _dab(point: Vector2, held: Kit.Tool, pressure: float) -> void:
	super(point,held,pressure)
	if held != Kit.Tool.CLOTH:
		return
	var extent: Vector2i = Vector2i.ONE*ceili(radius)
	for y: int in range(maxi(0,int(point.y)-extent.y),mini(SIZE.y,int(point.y)+extent.y)):
		for x: int in range(maxi(0,int(point.x)-extent.x),mini(SIZE.x,int(point.x)+extent.x)):
			var strength: float = 1.-smoothstep(.55,1.,Vector2(x,y).distance_to(point)/radius)
			if strength > damp.get_pixel(x,y).r:
				damp.set_pixel(x,y,Color(strength,0,0))
