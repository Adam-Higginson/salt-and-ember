class_name IslandFogCards
extends Node3D
## The fog on the home island given body (#747): low painted cards of fog in
## the lanes and across the ground, which thicken as the storm's fog front
## passes over them, so the island goes under from the beacon's side in banks
## rather than behind a flat veil. They thin round the camera, so the twin and
## the path at her feet stay clear, and a lamp still burning lights the fog
## round it. All of them are one MultiMesh, laid as the island loads.

const SHADER: Shader = preload("res://shaders/fog_card.gdshader")
## How far apart along a path, and across the open ground, the cards stand,
## in metres.
const PATH_STEP: float = 7.0
const GROUND_STEP: float = 14.0
## How far past the lamps the ground cards reach, in metres.
const MARGIN: float = 30.0

## The storm whose fog front they follow.
@export var storm: IslandStorm
## How wide and how tall a card is, in metres (each a little different).
@export var card_width: Vector2 = Vector2(8.0, 14.0)
@export var card_height: Vector2 = Vector2(2.5, 4.5)
## How far behind the front a card takes to thicken, in metres.
@export var thicken: float = 25.0
## The cards' own faint glow at full night, so they read between the lamps.
@export var night_glow: Color = Color(0.3, 0.38, 0.46)
## Which places, of those that would do.
@export var seed_value: int = 747

## Where each card stands (its foot, on the ground).
var places: PackedVector3Array = PackedVector3Array()

var _material: ShaderMaterial = null
var _cards: MultiMeshInstance3D = null


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# The paths build their lines as they enter the tree; wait for them.
	_build.call_deferred()


func _process(_delta: float) -> void:
	if _cards == null or storm == null:
		return
	var fog: float = storm.fog
	_cards.visible = fog > 0.0
	if fog <= 0.0:
		return
	_material.set_shader_parameter(&"front", storm.fog_front())
	_material.set_shader_parameter(&"sanctuary", storm.sanctuary)
	_material.set_shader_parameter(&"parting", storm.parting)
	_material.set_shader_parameter(&"draw_point", storm.draw_point)
	_material.set_shader_parameter(&"wake", storm.wake)
	_material.set_shader_parameter(&"companion", storm.companion_wake)
	_material.set_shader_parameter(&"night", storm.night)
	# Closing in, the fog keeps thickening and creeps up round the camera.
	var closing: float = smoothstep(0.6, 1.0, fog)
	_material.set_shader_parameter(&"amount", smoothstep(0.0, 0.15, fog) * lerpf(0.8, 1.3, closing))
	_material.set_shader_parameter(&"clear_near", lerpf(5.0, 2.0, closing))
	_material.set_shader_parameter(&"colour", storm.fog_tint())
	_material.set_shader_parameter(&"glow", Color.BLACK.lerp(night_glow, storm.night))


## The places for cards: along [param paths] every [constant PATH_STEP] metres,
## and every [constant GROUND_STEP] metres within [param area], on the ground
## or, where [param height] gives NAN or under a metre, on the sea; never under
## the [param tree]'s shelters.
func choose(paths: Array[PathLine], area: Rect2, height: Callable, tree: SceneTree) -> PackedVector3Array:
	var chosen: PackedVector3Array = PackedVector3Array()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var tries: PackedVector2Array = PackedVector2Array()
	var ground_tries: int = 0
	for line: PathLine in paths:
		var along: float = PATH_STEP
		for i: int in range(1, line.points.size()):
			var from: Vector3 = line.points[i - 1]
			var to: Vector3 = line.points[i]
			along += Vector2(to.x - from.x, to.z - from.z).length()
			if along >= PATH_STEP:
				along = 0.0
				tries.append(Vector2(to.x, to.z))
	ground_tries = tries.size()
	var x: float = area.position.x
	while area.has_area() and x <= area.end.x:
		var z: float = area.position.y
		while z <= area.end.y:
			var jitter: Vector2 = Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
			tries.append(Vector2(x, z) + jitter * GROUND_STEP)
			z += GROUND_STEP
		x += GROUND_STEP
	for i: int in tries.size():
		var at: Vector2 = tries[i]
		var ground: float = height.call(at.x, at.y)
		var foot: Vector3 = Vector3(at.x, ground, at.y)
		if is_nan(ground) or ground < 1.0:
			# Off the paths, the open grid lays mist on the water near the
			# shore too, so the island's fog and the sea's are one.
			if i < ground_tries or rng.randf() < 0.5:
				continue
			foot = Vector3(at.x, 0.0, at.y)
		if tree != null and ShelterZone.any_covers(tree, foot + Vector3.UP):
			continue
		chosen.append(foot)
	return chosen


func _build() -> void:
	# Built a frame late: the island may already have been taken away.
	if not is_inside_tree() or storm == null:
		return
	var terrain: Terrain3D = GroundSnap.terrain_in(get_tree())
	if terrain == null:
		return
	var paths: Array[PathLine] = []
	for node: Node in get_tree().get_nodes_in_group(IslandPath.GROUP):
		var path: IslandPath = node as IslandPath
		if path != null and path.line() != null:
			paths.append(path.line())
	var area: Rect2 = Rect2()
	var first: bool = true
	if storm.evening != null:
		for lamp: Lantern in storm.evening.lanterns():
			var at: Vector2 = Vector2(lamp.global_position.x, lamp.global_position.z)
			area = Rect2(at, Vector2.ZERO) if first else area.expand(at)
			first = false
	if first:
		return
	area = area.grow(MARGIN)
	var height: Callable = func(x: float, z: float) -> float:
		return GroundSnap.height_at(terrain, x, z)
	places = choose(paths, area, height, get_tree())
	if _cards != null:
		_cards.queue_free()
		_cards = null
	if places.is_empty():
		return
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"thicken", thicken)
	_material.set_shader_parameter(&"billows", _billows())
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var cards: MultiMesh = MultiMesh.new()
	cards.transform_format = MultiMesh.TRANSFORM_3D
	cards.use_custom_data = true
	cards.mesh = quad
	# Sample the lower streamers separately. A path can climb several
	# metres between two of the high billows, especially at the stairs.
	var ribbons: PackedVector3Array = PackedVector3Array()
	for line: PathLine in paths:
		var next: float = 0.0
		for j: int in range(1, line.points.size()):
			var a: Vector3 = line.points[j - 1]
			var b: Vector3 = line.points[j]
			var length: float = a.distance_to(b)
			if length < 0.01:
				continue
			while next < length:
				var pos: Vector3 = a.lerp(b, next / length)
				if pos.y > 0.5 and not ShelterZone.any_covers(get_tree(), pos + Vector3.UP):
					ribbons.append(pos)
				next += 3.1
			next -= length
	cards.instance_count = places.size() + ribbons.size()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	var origin: Vector3 = storm.fog_origin()
	for i: int in places.size():
		var wide: float = rng.randf_range(card_width.x, card_width.y)
		var tall: float = rng.randf_range(card_height.x, card_height.y)
		var foot: Vector3 = places[i]
		if foot.y <= 0.0:
			# Out on the water the mist lies wider and lower.
			wide *= 1.6
			tall *= 0.6
		var basis: Basis = Basis.from_scale(Vector3(wide, tall, 1.0))
		cards.set_instance_transform(i, Transform3D(basis, foot + Vector3.UP * tall * 0.4))
		var away: float = Vector2(foot.x - origin.x, foot.z - origin.z).length()
		var on_water: float = 1.0 if foot.y <= 0.0 else 0.0
		cards.set_instance_custom_data(i, Color(away, rng.randf(), on_water, 0.0))
	for i: int in ribbons.size():
		var index: int = places.size() + i
		var pos: Vector3 = ribbons[i]
		var size: Vector3 = Vector3(rng.randf_range(4.8, 8.5), rng.randf_range(.8, 1.65), 1)
		var base: Vector3 = pos + Vector3.UP * size.y * .36
		var distance: float = Vector2(pos.x - origin.x, pos.z - origin.z).length()
		cards.set_instance_transform(index, Transform3D(Basis.from_scale(size), base))
		cards.set_instance_custom_data(index, Color(distance, rng.randf(), 0.0, 1.0))
	_cards = MultiMeshInstance3D.new()
	_cards.name = "Cards"
	_cards.top_level = true
	_cards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cards.multimesh = cards
	_cards.material_override = _material
	_cards.visible = storm.fog > 0.0
	add_child(_cards)
	_cards.global_transform = Transform3D.IDENTITY


func _billows() -> NoiseTexture2D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	var texture: NoiseTexture2D = NoiseTexture2D.new()
	texture.noise = noise
	texture.seamless = true
	texture.width = 256
	texture.height = 256
	return texture
