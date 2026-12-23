class_name DeepSea
extends Node3D
## The painted deep under the Grave of the Lanterns: thousands of dead
## lanterns hung in chains, jellyfish, mantas, shoals and something vast, in
## water painted by shaders/deep_sea.gdshaderinc. The sea's surface is at
## y = 0 in this node's space and everything hangs below it.
##
## The models are ours (tools/props/grave_props.py). They're laid out from one
## seed, so the Grave is the same every time. Tell it where the lantern spirit
## is ([method light_from]) and everything near him warms.

## Something that goes slowly round and round the Grave.
class Swimmer:
	var node: Node3D
	var middle: Vector3
	var reach: float
	var pace: float
	var from: float

	func _init(who: Node3D, round_at: Vector3, how_far: float, how_fast: float,
			start: float) -> void:
		node = who
		middle = round_at
		reach = how_far
		pace = how_fast
		from = start

	func go(time: float) -> void:
		var angle: float = from + time * pace
		var bob: float = sin(time * 0.31 + from) * 0.8
		node.position = middle + Vector3(cos(angle) * reach, bob, sin(angle) * reach * 0.7)
		var ahead: Vector3 = Vector3(-sin(angle), cos(time * 0.31) * 0.08,
				cos(angle) * 0.7) * signf(pace)
		node.basis = Basis.looking_at(ahead, Vector3.UP).scaled_local(node.basis.get_scale())


const MODELS: String = "res://assets/placeholder/grave/"
const SHADERS: String = "res://shaders/"
const HERO_KINDS: PackedStringArray = ["onion", "hexagon", "tall", "broken"]
## Along this line, down from the boat, nothing is hung: you're
## dragged down it, and swim back up.
const LANE_END: Vector3 = Vector3(0.0, -34.0, -15.0)
const LANE_RADIUS: float = 3.2
## Where the camera is while you sink and he finds you: nothing hangs in its way.
const LOOKING_ON: Vector3 = Vector3(0.6, -17.8, -4.0)
const LOOKING_ON_RADIUS: float = 2.8
## How many lights the shaders can be told of at once (LAMPS in deep_sea.gdshaderinc).
const LAMPS: int = 24
const EMBER_GLOW: Color = Color(1.0, 0.42, 0.12)
const JELLY_GLOW: Color = Color(0.30, 0.62, 0.95)
const VEIL_GLOW: Color = Color(0.52, 0.36, 0.95)
## What everything is laid out round: half way along the lane.
const MIDDLE: Vector3 = Vector3(0.0, 0.0, -16.0)

## How many far lanterns there are: one mesh, drawn many times.
@export var crowd: int = 4200
@export var motes: int = 1400
@export var layout_seed: int = 16
## How bright the surface is overhead, 0 (night) to 1.
@export_range(0.0, 2.0) var surface_glow: float = 0.10:
	set(value):
		surface_glow = value
		_tell(&"surface_glow", value)
## How bright the one pale patch of it is, over the boat: the way out.
@export_range(0.0, 2.0) var way_out: float = 0.0:
	set(value):
		way_out = value
		_tell(&"patch_glow", value)
## How far you can see, in metres or so.
@export var clarity: float = 15.0:
	set(value):
		clarity = value
		_tell(&"clarity", value)
## Lightning coming down through the water, 0 to 1.
var flash: float = 0.0:
	set(value):
		flash = value
		_tell(&"deep_flash", value)

## Whether you're looking down into it from the boat: only the lanterns
## that have come up under the surface are there, for the sea to show.
var from_above: bool = false:
	set(value):
		from_above = value
		for part: Node3D in _depths:
			part.visible = not value
		_risen.visible = value and kindled > 0.0
## How far those have come up to you, and their light with them, 0 to 1.
var kindled: float = 0.0:
	set(value):
		kindled = value
		_risen.visible = from_above and value > 0.0
		_risen.position.y = lerpf(-2.6, 0.0, smoothstep(0.0, 1.0, value))
		for paint: ShaderMaterial in _risen_paints:
			paint.set_shader_parameter(&"kindled", value)

## The vast thing that goes by.
var giant: Node3D
## How much of a shadow it is, 1 for nothing but its shape against the light.
var giant_gloom: float = 0.0:
	set(value):
		giant_gloom = value
		_giant_paint.set_shader_parameter(&"gloom", value)

var _giant_paint: ShaderMaterial
var _paints: Array[ShaderMaterial] = []
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _swimmers: Array[Swimmer] = []
var _time: float = 0.0
var _embers: Array[Vector3] = []
# Each light down there: where it is, its glow's size and its colour.
var _glows: Array[Transform3D] = []
var _glow_colours: PackedColorArray = PackedColorArray()
var _lamps: PackedVector4Array = PackedVector4Array()
var _lamp_colours: PackedVector3Array = PackedVector3Array()
# The lanterns under the boat, seen from above, and everything that isn't them.
var _risen: Node3D
var _risen_paints: Array[ShaderMaterial] = []
var _depths: Array[Node3D] = []


func _ready() -> void:
	_random.seed = layout_seed
	_build_water()
	_build_chains()
	_build_near_ones()
	_build_crowd()
	_build_life()
	_build_light()
	_build_glows()
	for part: Node in get_children():
		if part != giant:
			_depths.append(part as Node3D)
	_build_risen()
	_tell(&"surface_y", global_position.y)
	_tell(&"surface_glow", surface_glow)
	_tell(&"patch_glow", way_out)
	_tell(&"clarity", clarity)
	# They're only just under you.
	for paint: ShaderMaterial in _risen_paints:
		paint.set_shader_parameter(&"clarity", 42.0)
		paint.set_shader_parameter(&"surface_glow", 0.55)


func _process(delta: float) -> void:
	_time += delta
	for swimmer: Swimmer in _swimmers:
		swimmer.go(_time)


## Where the lantern spirit is, his colour, and how strongly he lights what's
## near him (0 is out).
func light_from(point: Vector3, colour: Color, strength: float) -> void:
	_tell(&"spirit", Vector4(point.x, point.y, point.z, strength))
	_tell(&"spirit_colour", Vector3(colour.r, colour.g, colour.b))


## How far [param point] is from the lane, in metres.
static func off_the_lane(point: Vector3) -> float:
	return point.distance_to(Geometry3D.get_closest_point_to_segment(point, Vector3.ZERO,
			LANE_END))


## The nearest lantern with an ember still in it, for the camera to find.
func ember_near(point: Vector3) -> Vector3:
	var best: Vector3 = Vector3(0.0, -6.0, -4.0)
	var least: float = INF
	for spot: Vector3 in _embers:
		if spot.distance_to(point) < least:
			least = spot.distance_to(point)
			best = spot
	return best


func _tell(what: StringName, value: Variant) -> void:
	for paint: ShaderMaterial in _paints:
		paint.set_shader_parameter(what, value)


func _paint(shader: String, settings: Dictionary[StringName, float] = {}) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(SHADERS + shader + ".gdshader") as Shader
	for what: StringName in settings:
		material.set_shader_parameter(what, settings[what])
	_paints.append(material)
	return material


## One named mesh out of a model file.
func _mesh(model: String, part: String) -> Mesh:
	var scene: Node = (load(MODELS + model + ".glb") as PackedScene).instantiate()
	var found: MeshInstance3D = scene.find_child(part, true, false) as MeshInstance3D
	var mesh: Mesh = found.mesh
	scene.free()
	return mesh


func _show(parent: Node3D, mesh: Mesh, paint: Material) -> MeshInstance3D:
	var shown: MeshInstance3D = MeshInstance3D.new()
	shown.mesh = mesh
	shown.material_override = paint
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shown)
	return shown


func _many(mesh: Mesh, paint: Material, places: Array[Transform3D],
		custom: PackedFloat32Array = PackedFloat32Array()) -> MultiMeshInstance3D:
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = not custom.is_empty()
	many.mesh = mesh
	many.instance_count = places.size()
	for i: int in places.size():
		many.set_instance_transform(i, places[i])
		if not custom.is_empty():
			many.set_instance_custom_data(i, Color(custom[i], 0.0, 0.0))
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = paint
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.extra_cull_margin = 4.0
	add_child(shown)
	return shown


func _build_water() -> void:
	var shell: SphereMesh = SphereMesh.new()
	shell.radius = 150.0
	shell.height = 300.0
	shell.radial_segments = 32
	shell.rings = 16
	var backdrop: MeshInstance3D = _show(self, shell, _paint("deep_backdrop"))
	backdrop.position.y = -20.0
	backdrop.sorting_offset = -100.0
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2(220.0, 220.0)
	sheet.subdivide_width = 90
	sheet.subdivide_depth = 90
	_show(self, sheet, _paint("deep_surface"))


## Iron from far overhead to far below, with lanterns caught in it.
func _build_chains() -> void:
	var links: Array[Transform3D] = []
	var hung: Array[Array] = []
	for kind: int in HERO_KINDS.size():
		hung.append([])
	for chain: int in 17:
		var angle: float = chain * 2.4 + _random.randf_range(-0.3, 0.3)
		var out: float = lerpf(5.0, 34.0, pow(chain / 17.0, 0.8))
		var top: Vector3 = Vector3(cos(angle) * out, 2.0, sin(angle) * out)
		var lean: float = _random.randf_range(-7.0, 7.0)
		var bottom: Vector3 = Vector3(cos(angle + 0.5) * (out + lean), -104.0,
				sin(angle + 0.5) * (out + lean))
		top += MIDDLE
		bottom += MIDDLE
		var big: float = _random.randf_range(0.7, 1.5) if chain > 2 else 0.8
		var length: float = top.distance_to(bottom)
		var step: float = big * 0.70
		var count: int = int(length / step)
		var bow: Vector3 = Vector3(_random.randf_range(-3, 3), 0.0, _random.randf_range(-3, 3))
		for i: int in count:
			var t: float = float(i) / count
			var at: Vector3 = _on_chain(top, bottom, bow, t)
			var next: Vector3 = _on_chain(top, bottom, bow, t + 1.0 / count)
			# Never through the lane you swim: it bows round it.
			at = _clear_of_the_lane(at)
			next = _clear_of_the_lane(next)
			var along: Basis = Basis(Quaternion(Vector3.UP, (next - at).normalized())) \
					* Basis(Vector3.UP, PI * 0.5 * (i % 2) + i * 0.05)
			links.append(Transform3D(along.scaled_local(Vector3.ONE * big), at))
			if _random.randf() < 0.36 * big:
				var kind: int = _random.randi() % HERO_KINDS.size()
				var size: float = _random.randf_range(1.2, 2.3)
				var turn: Basis = Basis(Vector3.UP, _random.randf() * TAU) \
						* Basis(Vector3.RIGHT, _random.randf_range(-0.35, 0.35))
				var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, _random.randf() * TAU)
				var place: Transform3D = Transform3D(turn.scaled(Vector3.ONE * size),
						at + side * big * 0.28 + Vector3.DOWN * size * 0.35)
				if not _in_the_way(place.origin):
					hung[kind].append(place)
	_many(_mesh("chain_link", "Link"), _paint("deep_paint"), links)
	var shell: ShaderMaterial = _paint("deep_paint", {&"sway": 0.10})
	var pane: ShaderMaterial = _paint("deep_paint", {&"sway": 0.10, &"glass": 1.0})
	for i: int in HERO_KINDS.size():
		var kind: String = HERO_KINDS[i]
		var places: Array[Transform3D] = []
		places.assign(hung[i])
		var lit: PackedFloat32Array = _some_embers(places, 0.10, 1.9)
		_many(_mesh("dead_lantern_" + kind, "Shell"), shell, places, lit)
		_many(_mesh("dead_lantern_" + kind, "Glass"), pane, places, lit)


## Lanterns on their own lines beside the way down, near enough to see what
## they were: a roof, a door, a face-sized window with nobody in it.
func _build_near_ones() -> void:
	var hung: Array[Array] = []
	for kind: int in HERO_KINDS.size():
		hung.append([])
	for i: int in 54:
		var down: float = 0.04 + 1.05 * i / 54.0
		var at: Vector3 = _beside_the_lane(down, i * 2.39996 + _random.randf_range(-0.3, 0.3),
				LANE_RADIUS + _random.randf_range(0.2, 2.6))
		# Nor in your face when the camera first looks down (IntoTheGrave._look_down).
		if off_the_lane(at) < LANE_RADIUS or at.distance_to(Vector3(-0.6, -7.0, -3.6)) < 3.4:
			continue
		var size: float = _random.randf_range(1.5, 2.6)
		var turn: Basis = Basis(Vector3.UP, _random.randf() * TAU) \
				* Basis(Vector3.RIGHT, _random.randf_range(-0.3, 0.3))
		var kind: int = _random.randi() % HERO_KINDS.size()
		if not _in_the_way(at):
			hung[kind].append(Transform3D(turn.scaled(Vector3.ONE * size), at))
	var shell: ShaderMaterial = _paint("deep_paint", {&"sway": 0.12})
	var pane: ShaderMaterial = _paint("deep_paint", {&"sway": 0.12, &"glass": 1.0})
	for i: int in HERO_KINDS.size():
		var places: Array[Transform3D] = []
		places.assign(hung[i])
		var lit: PackedFloat32Array = _some_embers(places, 0.26, 2.2)
		_many(_mesh("dead_lantern_" + HERO_KINDS[i], "Shell"), shell, places, lit)
		_many(_mesh("dead_lantern_" + HERO_KINDS[i], "Glass"), pane, places, lit)


## The ones that have come up under the boat, on the side you look over.
func _build_risen() -> void:
	_risen = Node3D.new()
	_risen.name = "Risen"
	add_child(_risen)
	var hung: Array[Array] = []
	for kind: int in HERO_KINDS.size():
		hung.append([])
	var placed: Array[Vector3] = []
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = layout_seed + 1
	for attempt: int in 900:
		if placed.size() >= 74:
			break
		var at: Vector3 = Vector3(chance.randf_range(-7.5, 1.0), 0.0, chance.randf_range(-7.0, 3.5))
		# Nearest the top close by the boat; further out they hang deeper.
		at.y = -1.35 - pow(chance.randf(), 1.8) * 4.2
		if at.x > -0.9 and at.y > -2.0:
			continue
		var crowded: bool = false
		for other: Vector3 in placed:
			crowded = crowded or other.distance_to(at) < 0.95
		if crowded:
			continue
		placed.append(at)
		# They lean in towards the boat, and his light.
		var turn: Basis = Basis(Vector3(-0.65, 0.0, -0.76), chance.randf_range(0.35, 0.95)) \
				* Basis(Vector3.UP, chance.randf() * TAU)
		hung[chance.randi() % HERO_KINDS.size()].append(Transform3D(
				turn.scaled(Vector3.ONE * chance.randf_range(1.2, 1.9)), at))
	# They ride with the sea, so their swing can't come from where they are: it
	# would be a new one every frame.
	var shell: ShaderMaterial = _paint("deep_paint", {&"sway": 0.16, &"roams": 1.0})
	var pane: ShaderMaterial = _paint("deep_paint", {&"sway": 0.16, &"roams": 1.0, &"glass": 1.0})
	var glow: ShaderMaterial = _paint("shallow_glow")
	# Over the top of the sea, which is drawn first of the see-through things.
	glow.render_priority = 6
	_risen_paints.append_array([shell, pane, glow])
	var burning: Array[Transform3D] = []
	var colours: PackedColorArray = PackedColorArray()
	for i: int in HERO_KINDS.size():
		var places: Array[Transform3D] = []
		places.assign(hung[i])
		var lit: PackedFloat32Array = []
		for place: Transform3D in places:
			lit.append(chance.randf_range(0.75, 1.0) if chance.randf() < 0.5 else 0.0)
			if lit[-1] > 0.0:
				burning.append(Transform3D(Basis().scaled(Vector3.ONE * 2.1), place.origin))
				colours.append(Color(EMBER_GLOW.r, EMBER_GLOW.g, EMBER_GLOW.b,
						lit[-1] * 0.78 * exp(place.origin.y * 0.2)))
		for part: String in ["Shell", "Glass"]:
			_many(_mesh("dead_lantern_" + HERO_KINDS[i], part), shell if part == "Shell" else pane,
					places, lit).reparent(_risen)
	_many_glows(burning, colours, glow).reparent(_risen)
	kindled = 0.0
	from_above = false


func _on_chain(top: Vector3, bottom: Vector3, bow: Vector3, t: float) -> Vector3:
	return top.lerp(bottom, t) + bow * sin(t * PI)


func _in_the_way(at: Vector3) -> bool:
	return at.distance_to(LOOKING_ON) < LOOKING_ON_RADIUS


func _clear_of_the_lane(at: Vector3) -> Vector3:
	var near: float = LANE_RADIUS + 2.0 - off_the_lane(at)
	if near <= 0.0:
		return at
	return at + Vector3(near * 1.6 * (1.0 if at.x >= 0.0 else -1.0), 0.0, 0.0)


# Leaves a little flame in some of them, with a glow [param haze] metres across for
# a lantern of size 1.
func _some_embers(places: Array[Transform3D], share: float, haze: float) -> PackedFloat32Array:
	var lit: PackedFloat32Array = []
	for place: Transform3D in places:
		var burning: bool = _random.randf() < share
		lit.append(_random.randf_range(0.35, 0.9) if burning else 0.0)
		if burning:
			_embers.append(place.origin)
			_glow(place.origin, place.basis.get_scale().x * haze, EMBER_GLOW, lit[-1] * 0.17)
	return lit


## The thousands: hung in long curtains that go down out of sight.
func _build_crowd() -> void:
	var places: Array[Transform3D] = []
	while places.size() < crowd:
		var angle: float = _random.randf() * TAU
		var out: float = lerpf(3.8, 44.0, sqrt(_random.randf()))
		var string_at: Vector3 = Vector3(cos(angle) * out, _random.randf_range(-30.0, -4.0),
				sin(angle) * out) + MIDDLE
		# Thinner near the top, so the deeper you go the more there are.
		for i: int in _random.randi_range(5, 16):
			var at: Vector3 = string_at + Vector3(sin(i * 0.5 + angle) * 0.4, -i * 1.25,
					cos(i * 0.7) * 0.4)
			if off_the_lane(at) < LANE_RADIUS + 0.6:
				continue
			var size: float = _random.randf_range(1.0, 2.0)
			var turn: Basis = Basis(Vector3.UP, _random.randf() * TAU)
			if not _in_the_way(at):
				places.append(Transform3D(turn.scaled(Vector3.ONE * size), at))
	var crowd_model: PackedScene = load(MODELS + "dead_lantern_crowd.glb") as PackedScene
	var scene: Node = crowd_model.instantiate()
	var lit: PackedFloat32Array = _some_embers(places, 0.05, 1.5)
	for part: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var glass: float = 1.0 if String(part.name).begins_with("Glass") else 0.0
		_many((part as MeshInstance3D).mesh, _paint("deep_paint",
				{&"sway": 0.08, &"glass": glass}), places, lit)
	scene.free()


func _build_life() -> void:
	# Jellyfish drift in two loose companies, small ones near and veils far.
	var moon: Array[Mesh] = [_mesh("jelly_moon", "Bell"), _mesh("jelly_moon", "Trail")]
	var veil: Array[Mesh] = [_mesh("jelly_veil", "Bell"), _mesh("jelly_veil", "Trail")]
	var small: ShaderMaterial = _paint("deep_jelly", {&"pace": 0.36, &"glow": 1.0})
	var great: ShaderMaterial = _paint("deep_jelly",
			{&"pace": 0.19, &"glow": 1.15, &"trail_reach": 3.6})
	for i: int in 17:
		var angle: float = i * 2.39996
		var out: float = lerpf(4.6, 19.0, _random.randf())
		var down: float = _random.randf()
		_drift(moon, small, _beside_the_lane(down, angle, out * 0.55), _random.randf_range(0.3, 0.75), JELLY_GLOW)
	for i: int in 7:
		var angle: float = i * 2.1 + 0.4
		var out: float = _random.randf_range(9.0, 24.0)
		_drift(veil, great, _beside_the_lane(0.1 + i * 0.16, angle, out * 0.62),
				_random.randf_range(1.5, 2.8), VEIL_GLOW)
	var wing: ShaderMaterial = _paint("deep_paint", {&"flap": 0.34, &"flap_speed": 0.75,
			&"roams": 1.0})
	for i: int in 3:
		var manta: MeshInstance3D = _show(self, _mesh("manta", "Body"), wing)
		manta.extra_cull_margin = 2.0
		manta.scale = Vector3.ONE * 1.3
		_swimmers.append(Swimmer.new(manta, Vector3(2.0 * i, -9.0 - 6.0 * i, -8.0 - 5.0 * i),
				13.0 + 3.0 * i, 0.075 if i != 1 else -0.06, 3.6 + i * 1.9))
	var fin: ShaderMaterial = _paint("deep_paint", {&"wriggle": 0.05, &"wriggle_speed": 8.0,
			&"roams": 1.0})
	for company: int in 3:
		var places: Array[Transform3D] = []
		for i: int in 130:
			var spread: Vector3 = Vector3(_random.randfn(0.0, 1.5), _random.randfn(0.0, 0.7),
					_random.randfn(0.0, 2.3))
			places.append(Transform3D(Basis(Vector3.UP, _random.randfn(0.0, 0.16))
					.scaled(Vector3.ONE * _random.randf_range(0.35, 0.65)), spread))
		var shoal: MultiMeshInstance3D = _many(_mesh("shoal_fish", "Body"), fin, places)
		_swimmers.append(Swimmer.new(shoal, Vector3(0.0, -5.0 - 8.0 * company, -4.0 - 6.0 * company),
				11.0 + 4.0 * company, 0.14 - 0.24 * (company % 2), 0.9 + company * 2.2))
	giant = Node3D.new()
	giant.name = "Giant"
	add_child(giant)
	_giant_paint = _paint("deep_paint",
			{&"wriggle": 2.2, &"wriggle_speed": 0.55, &"detail": 0.55, &"roams": 1.0})
	var vast: MeshInstance3D = _show(giant, _mesh("giant", "Body"), _giant_paint)
	vast.extra_cull_margin = 12.0
	giant.visible = false


## A place [param out] metres to the side of the lane, [param down] of the way along it.
func _beside_the_lane(down: float, angle: float, out: float) -> Vector3:
	var along: Vector3 = LANE_END.normalized()
	var side: Vector3 = Vector3.RIGHT
	var over: Vector3 = side.cross(along)
	var at: Vector3 = LANE_END * down + (side * cos(angle) + over * sin(angle)) * out
	at.y = minf(at.y, -2.5)
	return at


func _drift(parts: Array[Mesh], paint: ShaderMaterial, at: Vector3, size: float,
		colour: Color) -> void:
	var jelly: Node3D = Node3D.new()
	add_child(jelly)
	jelly.position = at
	jelly.scale = Vector3.ONE * size
	jelly.rotation = Vector3(_random.randf_range(-0.3, 0.3), _random.randf() * TAU,
			_random.randf_range(-0.3, 0.3))
	for part: Mesh in parts:
		_show(jelly, part, paint).extra_cull_margin = 1.5
	_glow(at, 1.4 + size * 2.8, colour, 0.13)
	if _lamps.size() < LAMPS:
		_lamps.append(Vector4(at.x, at.y, at.z, 0.7 + size))
		_lamp_colours.append(Vector3(colour.r, colour.g, colour.b))
	# It lights you too as you go by.
	var shine: OmniLight3D = OmniLight3D.new()
	jelly.add_child(shine)
	shine.light_color = colour
	shine.light_energy = 1.1
	shine.omni_range = 3.0 + size * 2.4
	shine.shadow_enabled = false


func _glow(at: Vector3, across: float, colour: Color, strength: float) -> void:
	_glows.append(Transform3D(Basis().scaled(Vector3.ONE * across), at))
	_glow_colours.append(Color(colour.r, colour.g, colour.b, strength))


# All the murk that's lit, in one go.
func _build_glows() -> void:
	_many_glows(_glows, _glow_colours, _paint("deep_glow")).name = "Glows"
	_lamps.resize(LAMPS)
	_lamp_colours.resize(LAMPS)
	_tell(&"lamps", _lamps)
	_tell(&"lamp_colours", _lamp_colours)


func _many_glows(places: Array[Transform3D], colours: PackedColorArray,
		paint: ShaderMaterial) -> MultiMeshInstance3D:
	var sheet: QuadMesh = QuadMesh.new()
	sheet.size = Vector2.ONE
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = sheet
	many.instance_count = places.size()
	for i: int in places.size():
		many.set_instance_transform(i, places[i])
		many.set_instance_custom_data(i, colours[i])
	var shown: MultiMeshInstance3D = MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = paint
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	return shown


func _build_light() -> void:
	var sheet: QuadMesh = QuadMesh.new()
	sheet.size = Vector2(1.0, 1.0)
	sheet.center_offset = Vector3(0.0, -0.5, 0.0)
	var shafts: Array[Transform3D] = []
	for i: int in 24:
		var angle: float = i * 2.39996
		var out: float = 2.0 + i * 1.15
		var tilt: Basis = Basis(Vector3(0.0, 0.0, 1.0), 0.22) * Basis(Vector3.RIGHT, -0.10)
		shafts.append(Transform3D(tilt.scaled_local(Vector3(_random.randf_range(2.0, 5.5),
				_random.randf_range(20.0, 34.0), 1.0)),
				Vector3(cos(angle) * out, 0.2, sin(angle) * out - 6.0)))
	_many(sheet, _paint("deep_shaft"), shafts).extra_cull_margin = 30.0
	var dot: QuadMesh = QuadMesh.new()
	dot.size = Vector2(1.0, 1.0)
	var specks: Array[Transform3D] = []
	for i: int in motes:
		specks.append(Transform3D(Basis().scaled(Vector3.ONE * _random.randf_range(0.02, 0.07)),
				LANE_END * _random.randf_range(-0.05, 1.15) + Vector3(_random.randf_range(-9, 9),
				_random.randf_range(-7, 7), _random.randf_range(-9, 9))))
		if specks[i].origin.y > -0.4:
			specks[i].origin.y = -0.4 - _random.randf() * 5.0
	var snow: MultiMeshInstance3D = _many(dot, _paint("deep_mote"), specks)
	snow.name = "Snow"
