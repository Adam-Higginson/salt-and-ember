class_name GroundPrints
extends Node3D
## The prints feet have left in soft ground (#1210), for everybody in a world: one pool of
## [Decal]s, each a shape pressed into whatever is under it. The oldest is used again when it
## runs out, each fades away in the end, and a wave that reaches one washes it out.
##
## Nobody makes one of these: [Treads] asks [method in_world] for it. They are scenery, so
## nothing about them is saved.

enum Shape { SOLE, PAW, BOUNDS, PRICKS, WEB, STUMP, SCRAPE, BOOT }

## The surfaces ([StepSurface]'s names) soft enough to take a print. Add one here to have
## prints on it everywhere.
const SOFT: Array[StringName] = [&"sand"]
const GROUP: StringName = &"ground_prints"
const ART: String = "res://assets/placeholder/footprints/%s_%s.png"
const NAMES: Dictionary[Shape, String] = {
	Shape.SOLE: "sole", Shape.PAW: "paw", Shape.BOUNDS: "bounds", Shape.PRICKS: "pricks",
	Shape.WEB: "web", Shape.STUMP: "stump", Shape.SCRAPE: "scrape",
	Shape.BOOT: "boot",
}
## How many prints people may leave, and creatures: a crab can't wipe out your trail.
const PEOPLE: int = 130
const CREATURES: int = 50
## How long a print stays as it was made, and then how long it takes to go, in seconds.
const STAYS: float = 150.0
const FADES: float = 45.0
## How long a wave takes to wash one out.
const WASHES: float = 0.7
## How far off prints are drawn, in metres.
const SEEN: float = 32.0
## How tall the box is that a print is projected through: low, so it stays off ankles.
const TALL: float = 0.14
## How far above the sea the sand is still dark and firm, in metres.
const DAMP: float = 0.3
## The colour of the sand pushed up round a print, dry and damp. The picture darkens the hollow.
const DRY_SHADE: Color = Color(0.86, 0.56, 0.34)
const DAMP_SHADE: Color = Color(0.5, 0.33, 0.25)
## How many prints are looked at each frame, to fade them and see whether the sea has reached
## them. They take minutes to go, so they needn't all be gone through every time.
const LOOKS: int = 3


## One print, as it was made.
class Print extends RefCounted:
	var decal: Decal
	## When it was made, by [member _now].
	var made_at: float = -INF
	var strength: float = 0.0
	## Above 0 once a wave has reached it: how much is washed out.
	var washed: float = 0.0


static var _pictures: Dictionary[String, Texture2D] = {}

var _rings: Array[Array] = [[], []]
var _next: PackedInt32Array = [0, 0]
var _looked: int = 0
## Seconds gone by here.
var _now: float = 0.0
## The ones a wave is on, gone through every frame.
var _washing: Array[Print] = []
var _sea: Sea


## The prints in the same world as [param node], made the first time they're wanted.
static func in_world(node: Node3D) -> GroundPrints:
	var world: World3D = node.get_world_3d()
	for found: Node in node.get_tree().get_nodes_in_group(GROUP):
		var prints: GroundPrints = found as GroundPrints
		if prints != null and not prints.is_queued_for_deletion() and prints.get_world_3d() == world:
			return prints
	# Beside whatever scene they're in, so they go when it does.
	var home: Node = node
	while home.get_parent() != null and not (home.get_parent() is Viewport):
		home = home.get_parent()
	var made: GroundPrints = GroundPrints.new()
	made.name = "GroundPrints"
	home.add_child(made)
	return made


## Whether [param surface] takes prints.
static func takes(surface: StringName) -> bool:
	return surface in SOFT


## How much of a print is left at [param age] seconds.
static func left_at(age: float) -> float:
	return 1.0 - smoothstep(STAYS, STAYS + FADES, age)


func _init() -> void:
	add_to_group(GROUP)
	top_level = true


## Presses [param shape] into the ground at [param at], which faces [param normal], pointing
## [param way]. [param size] is the foot's own width and length in metres, [param depth] how hard it was
## pressed (1 is a walk). [param mirrored] makes a left foot a right one.
func press(shape: Shape, at: Vector3, normal: Vector3, way: Vector3, size: Vector2,
		depth: float, mirrored: bool, creature: bool) -> void:
	var along: Vector3 = way.slide(normal)
	if along.length_squared() < 0.0001:
		return
	var made: Print = _free(1 if creature else 0)
	var decal: Decal = made.decal
	# A decal's picture has its top towards -Z and is thrown down along -Y.
	var back: Vector3 = -along.normalized()
	var right: Vector3 = normal.cross(back).normalized()
	decal.global_transform = Transform3D(Basis(right, normal, back), at)
	decal.texture_albedo = _picture(shape, "press", mirrored)
	var laid: Vector2 = FootSize.picture_for(size, decal.texture_albedo)
	decal.size = Vector3(laid.x, TALL, laid.y)
	decal.texture_normal = _picture(shape, "normal", mirrored)
	var level: float = _sea_at(at)
	var damp: float = 1.0 - smoothstep(0.05, DAMP, at.y - level)
	decal.modulate = DRY_SHADE.lerp(DAMP_SHADE, damp)
	decal.albedo_mix = clampf(lerpf(0.85, 1.0, damp) * depth, 0.0, 1.0)
	made.strength = clampf(lerpf(0.95, 1.0, damp) * depth, 0.0, 1.0)
	made.made_at = _now
	made.washed = 0.0
	decal.modulate.a = made.strength
	decal.show()


## How many prints there are to be seen.
func count() -> int:
	var shown: int = 0
	for ring: Array in _rings:
		for one: Print in ring:
			shown += int(one.decal.visible)
	return shown


func _process(delta: float) -> void:
	_now += delta
	for i: int in range(_washing.size() - 1, -1, -1):
		var going: Print = _washing[i]
		# Made afresh somewhere else, or gone.
		if going.washed <= 0.0 or not going.decal.visible:
			_washing.remove_at(i)
			continue
		going.washed += delta / WASHES
		_fade(going)
	var all: int = _rings[0].size() + _rings[1].size()
	for i: int in mini(LOOKS, all):
		_looked = (_looked + 1) % all
		var first: int = _rings[0].size()
		var one: Print = _rings[0][_looked] if _looked < first else _rings[1][_looked - first]
		if not one.decal.visible or one.washed > 0.0:
			continue
		var at: Vector3 = one.decal.global_position
		if _sea_at(at) > at.y + 0.01:
			one.washed = 0.001
			if one not in _washing:
				_washing.append(one)
		elif _now - one.made_at > STAYS:
			_fade(one)


func _fade(one: Print) -> void:
	var left: float = left_at(_now - one.made_at) * (1.0 - clampf(one.washed, 0.0, 1.0))
	one.decal.modulate.a = one.strength * left
	if left <= 0.0:
		one.decal.hide()


# The next print in the ring: a new one until it's full, then the oldest.
func _free(ring: int) -> Print:
	var most: int = CREATURES if ring == 1 else PEOPLE
	var at: int = _next[ring]
	_next[ring] = (at + 1) % most
	if at < _rings[ring].size():
		return _rings[ring][at]
	var made: Print = Print.new()
	made.decal = Decal.new()
	made.decal.upper_fade = 0.6
	made.decal.lower_fade = 0.6
	made.decal.normal_fade = 0.5
	made.decal.distance_fade_enabled = true
	made.decal.distance_fade_begin = SEEN * 0.7
	made.decal.distance_fade_length = SEEN * 0.3
	add_child(made.decal)
	_rings[ring].append(made)
	return made


func _sea_at(at: Vector3) -> float:
	if not is_instance_valid(_sea):
		_sea = get_tree().get_first_node_in_group(&"sea") as Sea
	return FloatOnSea.surface_height(_sea, at) if _sea != null else -INF


# A right foot is the left one's picture turned over, and its relief leans the other way too.
static func _picture(shape: Shape, kind: String, mirrored: bool) -> Texture2D:
	var key: String = "%s_%s_%s" % [NAMES[shape], kind, mirrored]
	if not _pictures.has(key):
		var drawn: Texture2D = load(ART % [NAMES[shape], kind]) as Texture2D
		if mirrored:
			var image: Image = drawn.get_image()
			if image.is_compressed():
				image.decompress()
			image.clear_mipmaps()
			image.flip_x()
			if kind == "normal":
				for y: int in image.get_height():
					for x: int in image.get_width():
						var lean: Color = image.get_pixel(x, y)
						lean.r = 1.0 - lean.r
						image.set_pixel(x, y, lean)
			image.generate_mipmaps()
			drawn = ImageTexture.create_from_image(image)
		_pictures[key] = drawn
	return _pictures[key]
