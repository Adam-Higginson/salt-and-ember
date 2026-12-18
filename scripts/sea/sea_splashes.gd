class_name SeaSplashes
extends Node3D
## Splashes you can see the shape of (#259): now and then a sharp crest near
## [member follow] (the rowboat) throws up a sheet or a curling lip of water,
## and the water rising round a post (a jetty pile) throws up a crown round
## it. Each splash is one shaped piece that rises and wears away through a
## noise (shaders/splash_piece.gdshader), a soft puff of mist at its foot
## and a few big drops (shaders/splash_sprite.gdshader).
##
## Where they happen is worked out here, on the CPU, a few times a second,
## with the same wave maths as the water ([Waves]): it's only a handful of
## spots, and it keeps the rule testable. The pieces are drawn as five
## [MultiMeshInstance3D]s (crowns, sheets, lips, mists, drops), one draw each.
## The finer spray is still [SeaSpray]'s particles; this node sits under it in
## sea_spray.tscn and is handed its posts and wind.

## Emitted when a splash is thrown up at [param at] (world space), as a
## [param shape] (a [enum Shape]).
signal splashed(at: Vector3, shape: int)

## The shapes a splash can take.
enum Shape { CROWN, SHEET, LIP }

## How many of each shape can be up at once.
const MAX_PIECES: int = 8
## How many puffs of mist and big drops can be up at once.
const MAX_MISTS: int = 24
const MAX_DROPS: int = 96
## A gentle breeze, until the shared wind (#257) drives [member wind].
const DEFAULT_WIND: Vector3 = Vector3(0.7, 0.0, -0.3)

## The sea whose waves throw the splashes. Empty finds the scene's [Sea].
@export var sea: Sea
## Where crest splashes happen round (the rowboat). Empty: round this node.
@export var follow: Node3D
## How far from [member follow] crests throw splashes, in metres.
@export var radius: float = 9.0
## Posts standing in the water, as world x and z, and how thick they are.
@export var posts: PackedVector2Array = PackedVector2Array()
@export var post_radius: float = 0.3
## Rocks standing in the water (the sea stacks, #275), as world x, z and
## their radius at the waterline: water climbing the side the waves come
## from throws up a sheet against it. [SeaStacks] hands them on.
@export var rocks: PackedVector3Array = PackedVector3Array()
## The wind, in metres a second: mist drifts with it, drops and pieces a
## little. [SeaSpray] hands its own on.
@export var wind: Vector3 = DEFAULT_WIND

@export_group("Where")
## How pointed a crest must be before it throws a splash (the same scale as
## the water's foam caps and [SeaSpray]'s crest_from, but higher: only the
## sharpest crests). Above this plus [member lip_above], it's a curling lip.
@export_range(0.0, 1.0) var crest_from: float = 0.5
@export_range(0.0, 0.5) var lip_above: float = 0.1
## How high the water must rise round a post (metres above still) while
## climbing it before it throws up a crown.
@export var post_from: float = 0.12
## How often a few spots are tried, in seconds, and how many each time.
@export var try_seconds: float = 0.25
@export var crest_tries: int = 2
@export var post_tries: int = 1
## How long a post rests after throwing a crown, in seconds.
@export var post_rest: float = 1.6
## How many rocks are tried each time, how long a rock rests after a splash,
## and how much bigger a splash against a rock is than one off a crest (a
## stack is seen from further away).
@export var rock_tries: int = 1
@export var rock_rest: float = 1.4
@export var rock_size: float = 2.2

@export_group("Pieces")
## How long a shaped piece lasts, and how big it is (metres), from a crest
## just over [member crest_from] to a very sharp one.
@export var piece_seconds: float = 1.0
@export var piece_sizes: Vector2 = Vector2(0.45, 0.85)
## How long a puff of mist lasts, and how wide it is.
@export var mist_seconds: float = 1.8
@export var mist_sizes: Vector2 = Vector2(1.0, 1.8)
## How many big drops each splash throws (4 to 6 reads best), how long they
## last and how big they are.
@export_range(0, 8) var drops_per_splash: int = 5
@export var drop_seconds: float = 1.1
@export var drop_sizes: Vector2 = Vector2(0.03, 0.055)
## How hard the drops fall, in metres a second a second.
@export var gravity: float = 7.0

@export_group("Materials")
@export var piece_material: Material
@export var mist_material: Material
@export var drop_material: Material

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The waves the pieces ride, as they were this frame (null: no sea, so the
## pieces stay where they were thrown up).
var _waves: WaveSettings = null
var _wave_time: float = 0.0
var _level: float = 0.0
var _wait: float = 0.0
## Per post, seconds until it can splash again.
var _resting: PackedFloat32Array = PackedFloat32Array()
## The same per rock.
var _rock_resting: PackedFloat32Array = PackedFloat32Array()
## The pieces up now, one list per shape (see [method _shape_list]).
var _crowns: Array[SplashBit] = []
var _sheets: Array[SplashBit] = []
var _lips: Array[SplashBit] = []
var _mists: Array[SplashBit] = []
var _drops: Array[SplashBit] = []
var _piece_layers: Array[MultiMesh] = []
var _mist_layer: MultiMesh = null
var _drop_layer: MultiMesh = null


## One piece of a splash: a shape, a puff of mist or a drop.
class SplashBit:
	extends RefCounted
	var position: Vector3 = Vector3.ZERO
	var velocity: Vector3 = Vector3.ZERO
	## 0 when thrown up, 1 when gone.
	var age: float = 0.0
	var seconds: float = 1.0
	var size: float = 1.0
	## A random number for the shader's noise, so no two look the same.
	@warning_ignore("shadowed_global_identifier")
	var seed: float = 0.0
	var facing: Basis = Basis.IDENTITY
	## A shaped piece rides the water it was thrown up from: the still-water
	## point it came from, carried by the waves (see [method Waves.offset]),
	## so a crest lifting under it doesn't swallow it. [member position] is
	## then how far it has risen and drifted from there.
	var rides: bool = false
	var still: Vector2 = Vector2.ZERO
	## A crown stays round its post: it only rises and falls with the water,
	## at [member anchor]'s x and z.
	var stays_put: bool = false
	var anchor: Vector3 = Vector3.ZERO
	## The water's height where it was thrown up: drops end there.
	var floor_y: float = 0.0


func _ready() -> void:
	# Found by what throws up its own splashes (the rowboat's blades, #291).
	add_to_group(&"sea_splashes")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Seeding.apply(_rng, self, &"sea_splashes")
	var shapes: Array[Mesh] = [SplashMeshes.crown(), SplashMeshes.sheet(), SplashMeshes.lip()]
	var names: Array[String] = ["Crowns", "Sheets", "Lips"]
	for i: int in shapes.size():
		_piece_layers.append(_layer(names[i], shapes[i], piece_material, MAX_PIECES))
	var quad: QuadMesh = QuadMesh.new()
	_mist_layer = _layer("Mists", quad, mist_material, MAX_MISTS)
	_drop_layer = _layer("Drops", quad, drop_material, MAX_DROPS)


func _process(delta: float) -> void:
	if not is_instance_valid(sea):
		sea = get_tree().get_first_node_in_group(&"sea") as Sea
	_waves = sea.settings if sea != null else null
	if _waves != null:
		_wave_time = sea.time
		_level = sea.global_position.y
		_wait -= delta
		if _wait <= 0.0:
			_wait += try_seconds
			try_splashes(sea.settings, sea.time)
	_rest_posts(delta)
	advance(delta)
	_draw_pieces()


## How pointed a crest must be over the still-water point [param still] at
## [param time] to throw a splash: whether it's at least [param from].
static func crest_splashes(settings: WaveSettings, still: Vector2, time: float,
		from: float) -> bool:
	return Waves.crest_at(settings, still, time) >= from


## Whether the water beside the post at [param post] (radius
## [param thick]) is high enough ([param from] metres above still) and still
## climbing at [param time] to throw a crown. The spot beside the post is
## fixed in the world, so the water there is searched back for
## ([method Waves.height_at]), as the spray shader does.
static func post_splashes(settings: WaveSettings, post: Vector2, thick: float,
		time: float, from: float) -> bool:
	return climbing(settings, post + Vector2(thick + 0.05, 0.0), time, from)


## Whether the water at [param spot] (fixed in the world) is at least
## [param from] metres above still and rising at [param time].
static func climbing(settings: WaveSettings, spot: Vector2, time: float, from: float) -> bool:
	var now: float = Waves.height_at(settings, spot, time)
	var before: float = Waves.height_at(settings, spot, time - 0.1)
	return now >= from and now > before


## Where on a rock's waterline (centre [param centre], radius
## [param rock_radius]) the waves rolling along [param rolling] break: on the side
## they come from, [param spread] (from -1 to 1) turning it up to about 70
## degrees either way round.
static func rock_spot(centre: Vector2, rock_radius: float, rolling: Vector2,
		spread: float) -> Vector2:
	var into: Vector2 = -rolling.normalized() if rolling.length() > 0.001 else Vector2(0.0, 1.0)
	return centre + into.rotated(clampf(spread, -1.0, 1.0) * 1.2) * rock_radius


## The way the most peaked wave layer rolls, as x and z: splashes are thrown
## that way.
static func rolling_direction(settings: WaveSettings) -> Vector2:
	var dir: Vector2 = Vector2(0.0, -1.0)
	var most: float = -1.0
	for layer: WaveLayer in settings.used_layers():
		if layer.sharpness() > most:
			most = layer.sharpness()
			dir = layer.direction()
	return dir


## Throws up a splash at [param at] (world space): a [param shape] thrown
## towards [param toward] (x and z), a puff of mist and a few big drops.
## [param power] from 0 to 1 sizes it, and [param grow] scales the piece and
## its mist (a splash against a rock is bigger). Nothing happens if that
## shape is already up as many times as it can be.
func splash(at: Vector3, shape: Shape, toward: Vector2, power: float = 0.5, grow: float = 1.0) -> void:
	var up_now: Array[SplashBit] = _shape_list(shape)
	if up_now.size() >= MAX_PIECES:
		return
	var size: float = lerpf(piece_sizes.x, piece_sizes.y, clampf(power, 0.0, 1.0)) * grow
	size *= _rng.randf_range(0.85, 1.15)
	var piece: SplashBit = _bit(at, piece_seconds, size)
	if _waves != null:
		piece.rides = true
		piece.still = Waves.still_point(_waves, Vector2(at.x, at.z), _wave_time)
		piece.stays_put = shape == Shape.CROWN
		piece.anchor = at
		piece.position = Vector3.ZERO
	var flat: Vector2 = toward.normalized() if toward.length() > 0.001 else Vector2(0.0, -1.0)
	flat = flat.rotated(_rng.randf_range(-0.35, 0.35))
	piece.facing = _facing(flat) if shape != Shape.CROWN else Basis(Vector3.UP, _rng.randf() * TAU)
	piece.velocity = Vector3(flat.x * 0.4, 0.5, flat.y * 0.4) if shape != Shape.CROWN \
			else Vector3(0.0, 0.35, 0.0)
	up_now.append(piece)
	splashed.emit(at, shape)

	if _mists.size() < MAX_MISTS:
		var mist: SplashBit = _bit(at + Vector3(0.0, 0.35, 0.0), mist_seconds,
				lerpf(mist_sizes.x, mist_sizes.y, _rng.randf()) * (0.7 + 0.6 * power) * grow)
		mist.velocity = Vector3(flat.x * 0.3, 0.35, flat.y * 0.3)
		_mists.append(mist)

	for i: int in drops_per_splash:
		if _drops.size() >= MAX_DROPS:
			break
		var drop: SplashBit = _bit(at + Vector3(0.0, 0.2, 0.0), drop_seconds,
				lerpf(drop_sizes.x, drop_sizes.y, _rng.randf()))
		var out: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.5, 1.4)
		if shape != Shape.CROWN:
			out += flat * _rng.randf_range(0.6, 1.6)
		drop.velocity = Vector3(out.x, _rng.randf_range(1.8, 3.2) * (0.8 + 0.4 * power), out.y)
		_drops.append(drop)


## Moves every piece on by [param delta] seconds, and lets go of those that
## are done.
func advance(delta: float) -> void:
	for shape: int in Shape.size():
		var up_now: Array[SplashBit] = _shape_list(shape)
		for piece: SplashBit in up_now:
			piece.age += delta / piece.seconds
			piece.velocity.y -= gravity * 0.15 * delta
			piece.velocity += (wind - piece.velocity) * Vector3(0.15, 0.0, 0.15) * delta
			piece.position += piece.velocity * delta
		_let_go(up_now)
	for mist: SplashBit in _mists:
		mist.age += delta / mist.seconds
		mist.velocity += (wind + Vector3(0.0, 0.3, 0.0) - mist.velocity) * 0.8 * delta
		mist.position += mist.velocity * delta
	_let_go(_mists)
	for drop: SplashBit in _drops:
		drop.age += delta / drop.seconds
		drop.velocity.y -= gravity * delta
		drop.velocity += (wind - drop.velocity) * Vector3(0.4, 0.0, 0.4) * delta
		drop.position += drop.velocity * delta
		if drop.velocity.y < 0.0 and drop.position.y < drop.floor_y - 0.2:
			drop.age = 1.0
	_let_go(_drops)


## How many shaped pieces (of every shape), puffs of mist and drops are up.
func pieces_up() -> int:
	return _crowns.size() + _sheets.size() + _lips.size()


func mists_up() -> int:
	return _mists.size()


func drops_up() -> int:
	return _drops.size()


## How many pieces of [param shape] are up.
func shapes_up(shape: Shape) -> int:
	return _shape_list(shape).size()


## Tries a few spots now, with the waves as they are at [param time]: a few
## crests round [member follow], and a post or two. Each that passes
## ([method crest_splashes], [method post_splashes]) throws up a splash.
func try_splashes(settings: WaveSettings, time: float) -> void:
	var level: float = sea.global_position.y if is_instance_valid(sea) else 0.0
	var centre: Vector3 = follow.global_position if is_instance_valid(follow) else global_position
	var toward: Vector2 = rolling_direction(settings)
	for i: int in crest_tries:
		var out: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * radius
		var still: Vector2 = Vector2(centre.x, centre.z) + out
		if not crest_splashes(settings, still, time, crest_from):
			continue
		var crest: float = Waves.crest_at(settings, still, time)
		var moved: Vector3 = Waves.offset(settings, still, time)
		var at: Vector3 = Vector3(still.x + moved.x, level + moved.y, still.y + moved.z)
		var shape: Shape = Shape.LIP if crest >= crest_from + lip_above else Shape.SHEET
		splash(at, shape, toward, (crest - crest_from) / 0.3)
	_try_rocks(settings, time, level, toward)
	if posts.is_empty():
		return
	if _resting.size() != posts.size():
		_resting.resize(posts.size())
		_resting.fill(0.0)
	for i: int in post_tries:
		var which: int = _rng.randi() % posts.size()
		if _resting[which] > 0.0:
			continue
		var post: Vector2 = posts[which]
		if not post_splashes(settings, post, post_radius, time, post_from):
			continue
		var height: float = Waves.height_at(settings, post, time)
		_resting[which] = post_rest
		splash(Vector3(post.x, level + height, post.y), Shape.CROWN, toward,
				clampf((height - post_from) / 0.4, 0.0, 1.0))


## Seeds the random choices, so a test sees the same splashes every time.
func reseed(value: int) -> void:
	_rng.seed = value


func _rest_posts(seconds: float) -> void:
	for i: int in _resting.size():
		_resting[i] = maxf(_resting[i] - seconds, 0.0)
	for i: int in _rock_resting.size():
		_rock_resting[i] = maxf(_rock_resting[i] - seconds, 0.0)


# Tries [member rock_tries] rocks: where a wave is climbing the side the
# waves come from, it throws up a big sheet against the rock.
func _try_rocks(settings: WaveSettings, time: float, level: float, rolling: Vector2) -> void:
	if rocks.is_empty():
		return
	if _rock_resting.size() != rocks.size():
		_rock_resting.resize(rocks.size())
		_rock_resting.fill(0.0)
	for i: int in rock_tries:
		var which: int = _rng.randi() % rocks.size()
		if _rock_resting[which] > 0.0:
			continue
		var rock: Vector3 = rocks[which]
		var spot: Vector2 = rock_spot(Vector2(rock.x, rock.y), rock.z, rolling, _rng.randf_range(-1.0, 1.0))
		if not climbing(settings, spot, time, post_from):
			continue
		var height: float = Waves.height_at(settings, spot, time)
		_rock_resting[which] = rock_rest
		# Thrown up and back off the rock's face, not into it.
		var off: Vector2 = spot - Vector2(rock.x, rock.y)
		splash(Vector3(spot.x, level + height, spot.y), Shape.SHEET, off,
				clampf((height - post_from) / 0.4, 0.0, 1.0), rock_size)


func _bit(at: Vector3, seconds: float, size: float) -> SplashBit:
	var bit: SplashBit = SplashBit.new()
	bit.position = at
	bit.floor_y = at.y
	bit.seconds = maxf(seconds, 0.05)
	bit.size = size
	bit.seed = _rng.randf()
	return bit


# A turn that points a shape's +Z along [param flat] (x and z), upright.
func _facing(flat: Vector2) -> Basis:
	var forward: Vector3 = Vector3(flat.x, 0.0, flat.y).normalized()
	var right: Vector3 = Vector3.UP.cross(forward).normalized()
	return Basis(right, Vector3.UP, forward)


func _shape_list(shape: int) -> Array[SplashBit]:
	match shape:
		Shape.CROWN:
			return _crowns
		Shape.SHEET:
			return _sheets
	return _lips


func _let_go(bits: Array[SplashBit]) -> void:
	for i: int in range(bits.size() - 1, -1, -1):
		if bits[i].age >= 1.0:
			bits.remove_at(i)


# Hands each piece's place, size and age to its MultiMesh.
func _draw_pieces() -> void:
	if _mist_layer == null:
		return
	for shape: int in Shape.size():
		var layer: MultiMesh = _piece_layers[shape]
		var up_now: Array[SplashBit] = _shape_list(shape)
		layer.visible_instance_count = up_now.size()
		for i: int in up_now.size():
			var piece: SplashBit = up_now[i]
			# Shoots up fast, then slows; spreads a little as it wears away.
			var rise: float = 1.0 - pow(1.0 - minf(piece.age * 2.5, 1.0), 3.0)
			var width: float = piece.size * (0.8 + 0.4 * piece.age)
			var height: float = piece.size * (0.3 + 0.7 * rise) * (1.0 - 0.15 * piece.age)
			var turn: Basis = piece.facing.scaled_local(Vector3(width, height, width))
			layer.set_instance_transform(i, Transform3D(turn, _riding(piece) + piece.position))
			layer.set_instance_custom_data(i, Color(piece.age, piece.seed, piece.size, 0.0))
	_draw_sprites(_mist_layer, _mists, 1.0)
	_draw_sprites(_drop_layer, _drops, 0.0)


# Where the water [param piece] rides is now: its still-water point carried
# by the waves, or nothing (its position is already in the world).
func _riding(piece: SplashBit) -> Vector3:
	if not piece.rides or _waves == null:
		return Vector3.ZERO
	var moved: Vector3 = Waves.offset(_waves, piece.still, _wave_time)
	if piece.stays_put:
		return Vector3(piece.anchor.x, _level + moved.y, piece.anchor.z)
	return Vector3(piece.still.x + moved.x, _level + moved.y, piece.still.y + moved.z)


func _draw_sprites(layer: MultiMesh, bits: Array[SplashBit], grows: float) -> void:
	layer.visible_instance_count = bits.size()
	for i: int in bits.size():
		var bit: SplashBit = bits[i]
		var size: float = bit.size * (0.6 + 0.8 * bit.age * grows + (1.0 - grows))
		layer.set_instance_transform(i, Transform3D(Basis.IDENTITY, bit.position))
		layer.set_instance_custom_data(i, Color(bit.age, bit.seed, size, bit.floor_y))


func _layer(layer_name: String, mesh: Mesh, material: Material, capacity: int) -> MultiMesh:
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = capacity
	multimesh.visible_instance_count = 0
	var drawn: MultiMeshInstance3D = MultiMeshInstance3D.new()
	drawn.name = layer_name
	drawn.multimesh = multimesh
	drawn.material_override = material
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.top_level = true
	drawn.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# The pieces are placed in world space; the drawn node stays at the origin.
	drawn.extra_cull_margin = 4.0
	add_child(drawn)
	return multimesh
