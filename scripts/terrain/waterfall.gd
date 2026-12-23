@tool
class_name Waterfall
extends Node3D
## One fall of the home island's stream, from its lip to the pool under it.
## [StreamWater] makes one for each drop worth the name.
## - [b]Curtains[/b]: three sheets of water, one before another, along the arc
##   the water takes off the lip. The back one is nearly whole and the front
##   one only torn ropes, so you look into the fall, not at a picture of one
##   ([code]waterfall.gdshader[/code]).
## - [b]Mist[/b]: water boiling at the foot, and mist rolling off it down the
##   stream and away on the wind ([code]waterfall_mist.gdshader[/code]).
## - [b]Drops[/b]: thrown up where it lands, and coming away from the curtain
##   on the way down ([code]waterfall_drops.gdshader[/code]).
## - [b]Wet rock[/b]: the cliff beside and behind it is dark and shining, by a
##   [Decal] laid on the face.
## The mist and the drops move in their shaders, so a fall costs the processor
## nothing once it is made. Turn it by the dials in the shaders.

const CURTAIN: Shader = preload("res://shaders/waterfall.gdshader")
const MIST: Shader = preload("res://shaders/waterfall_mist.gdshader")
const DROPS: Shader = preload("res://shaders/waterfall_drops.gdshader")
const STRANDS: Texture2D = preload("res://assets/placeholder/textures/water/fall_strands.png")
const WET: Texture2D = preload("res://assets/placeholder/textures/water/fall_wet.png")
const WET_SHINE: Texture2D = preload("res://assets/placeholder/textures/water/fall_wet_shine.png")
const FOAM: Texture2D = preload("res://assets/placeholder/textures/water/fall_foam.png")
## How finely a curtain is cut, across and down.
const ACROSS: int = 24
const DOWN: int = 36
const CURTAINS: int = 3
## How far apart the curtains hang at the foot of a tall fall, in metres.
const APART: float = 0.20
## How hard the water is pulled down, in metres a second each second.
const GRAVITY: float = 9.8
## A fall this tall (metres) has all its mist and drops; a lower one has less.
const TALL: float = 5.0
## How far away the drops are still drawn, and the mist, in metres.
const DROPS_SEEN: float = 45.0
const MIST_SEEN: float = 160.0
## The layer the water is drawn on, so the wet doesn't darken the fall itself.
const WATER_LAYER: int = 1 << 11
## How far to each side of the water the rock is wet, and how far away it
## still looks it, in metres.
const WET_PAST: float = 2.1
const WET_SEEN: float = 90.0

## How far the water drops, in metres, and half how wide it is.
var height: float = 0.0
var half: float = 1.0

# The middle of the water from the lip to the foot, seen from above.
var _middle: PackedVector2Array = PackedVector2Array()
var _lip: float = 0.0
var _flow: Vector3 = Vector3.FORWARD
var _across: Vector3 = Vector3.RIGHT
# Where along the lip its thick tongues of water are.
var _waves: Vector3 = Vector3.ZERO
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# The falls share their materials, so they are drawn alike and together.
static var _materials: Dictionary[Shader, ShaderMaterial] = {}


## Makes the fall. [param middle] is the way the water takes seen from above
## (x, z), lip first; it falls from [param lip] metres up by [param drop], and
## is twice [param half_width] wide.
func build(middle: PackedVector2Array, lip: float, drop: float, half_width: float,
		seed_value: int) -> void:
	_middle = middle
	_lip = lip
	height = drop
	half = half_width
	_rng.seed = seed_value
	var flow: Vector2 = (middle[middle.size() - 1] - middle[0]).normalized()
	_flow = Vector3(flow.x, 0.0, flow.y)
	_across = Vector3(flow.orthogonal().x, 0.0, flow.orthogonal().y)
	_waves = Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU
	_hang_curtains()
	_raise_mist()
	_throw_drops()
	_wet_the_rock()


## How much of a tall fall this is, 0 to 1.
func might() -> float:
	return clampf(height / TALL, 0.0, 1.0)


## Where the water lands.
func foot() -> Vector3:
	var at: Vector2 = _middle[_middle.size() - 1]
	return Vector3(at.x, _lip - height, at.y)


# How much water leaves the lip at [param side] (-1 to 1 across it), 0 to 1.
func _tongue(side: float) -> float:
	var x: float = side * half
	var wave: float = sin(x * 3.1 + _waves.x) * 0.5 + sin(x * 5.3 + _waves.y) * 0.32 \
			+ sin(x * 9.7 + _waves.z) * 0.18
	return clampf(0.55 + wave * 0.6, 0.0, 1.0)


# Where the water of [param curtain] is, [param side] across and [param t] of
# its falling time on from the lip (0 to 1).
func _spot(curtain: int, side: float, t: float) -> Vector3:
	var far: float = t * (_middle.size() - 1)
	var before: int = mini(int(far), _middle.size() - 2)
	var middle: Vector2 = _middle[before].lerp(_middle[before + 1], far - before)
	var layer: float = float(curtain) / (CURTAINS - 1)
	# The thick tongues are thrown further out than the thin water between.
	var out: float = (_tongue(side) - 0.5) * 0.42 * t * might()
	out += (layer - 0.4) * APART * (0.35 + 0.65 * t) * (0.5 + 0.5 * might())
	out -= 0.16 * pow(absf(side), 4.0)
	var wide: float = half * (0.94 + 0.05 * layer + 0.12 * t * t)
	var at: Vector3 = Vector3(middle.x, _lip - height * t * t, middle.y)
	return at + _across * side * wide + _flow * out


func _hang_curtains() -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seconds: float = sqrt(2.0 * height / GRAVITY)
	for curtain: int in CURTAINS:
		var base: int = curtain * (ACROSS + 1) * (DOWN + 1)
		for row: int in DOWN + 1:
			var t: float = float(row) / DOWN
			for column: int in ACROSS + 1:
				var side: float = column * 2.0 / ACROSS - 1.0
				var at: Vector3 = _spot(curtain, side, t)
				var along: Vector3 = _spot(curtain, side + 0.04, t) - _spot(curtain, side - 0.04, t)
				var down: Vector3 = _spot(curtain, side, minf(t + 0.02, 1.0)) \
						- _spot(curtain, side, maxf(t - 0.02, 0.0))
				var facing: Vector3 = along.cross(down).normalized()
				if facing.dot(_flow + Vector3.UP * 0.5) < 0.0:
					facing = -facing
				tool.set_normal(facing)
				tool.set_tangent(Plane(along.normalized(), 1.0))
				tool.set_uv(Vector2(side * half, t * seconds))
				tool.set_uv2(Vector2(side * 0.5 + 0.5, t * t))
				tool.set_color(Color(float(curtain) / (CURTAINS - 1), _tongue(side), might()))
				tool.add_vertex(at)
				if row > 0 and column > 0:
					var here: int = base + row * (ACROSS + 1) + column
					var above: int = here - ACROSS - 1
					for index: int in [above - 1, above, here - 1, above, here, here - 1]:
						tool.add_index(index)
	var sheet: MeshInstance3D = MeshInstance3D.new()
	sheet.name = "Curtains"
	sheet.mesh = tool.commit()
	sheet.material_override = _material(CURTAIN)
	sheet.layers = WATER_LAYER
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)


func _raise_mist() -> void:
	var strong: float = might()
	var land: Vector3 = foot()
	var places: Array[Transform3D] = []
	var customs: PackedColorArray = PackedColorArray()
	# Water boiling along the line where the fall strikes.
	# Enough of it, each kept to its own stretch, to hide the join all the way.
	var boils: int = roundi(half * lerpf(26.0, 40.0, strong))
	for i: int in boils:
		var side: float = (i + _rng.randf()) * 2.0 / boils - 1.0
		var heavy: float = 0.75 + 0.5 * _tongue(side)
		var at: Vector3 = land + _across * side * half * 1.02 - Vector3.UP * 0.05 \
				+ _flow * _rng.randf_range(-0.22, 0.30)
		places.append(Transform3D(Basis(_across * half * 0.12, Vector3.UP, _flow), at))
		customs.append(Color(_rng.randf(), 0.0,
				_rng.randf_range(0.34, 0.66) * lerpf(0.72, 1.0, strong) * heavy,
				lerpf(0.09, 0.40, strong)))
	# Mist off it.
	for i: int in roundi(lerpf(4.0, 26.0, strong)):
		var at: Vector3 = land + _flow * _rng.randf_range(0.0, 0.5) + Vector3.UP * 0.1
		places.append(Transform3D(Basis(_across * half * 0.75, Vector3.UP, _flow), at))
		customs.append(Color(_rng.randf(), 1.0, _rng.randf_range(0.8, 1.9) * lerpf(0.4, 1.0, strong),
				lerpf(0.4, 2.3, strong)))
	_scatter("Mist", places, customs, _material(MIST), 2.5 + height * 0.5, MIST_SEEN * maxf(strong, 0.3))


func _throw_drops() -> void:
	var strong: float = might()
	var places: Array[Transform3D] = []
	var customs: PackedColorArray = PackedColorArray()
	for i: int in roundi(lerpf(14.0, 70.0, strong)):
		var at: Vector3 = foot() + _flow * _rng.randf_range(-0.1, 0.35)
		places.append(Transform3D(Basis(_across * half * 0.9, Vector3.UP, _flow), at))
		customs.append(Color(_rng.randf(), 0.0, _rng.randf_range(0.012, 0.030),
				lerpf(1.3, 3.4, strong)))
	# And a few off the edges and the front of the curtain.
	for i: int in roundi(lerpf(0.0, 26.0, strong)):
		var side: float = (1.0 if i % 2 == 0 else -1.0) * _rng.randf_range(0.55, 1.05)
		var t: float = _rng.randf_range(0.30, 0.75)
		var at: Vector3 = _spot(CURTAINS - 1, side, t) + _flow * 0.06
		places.append(Transform3D(Basis(_across * 0.08, Vector3.UP, _flow), at))
		customs.append(Color(_rng.randf(), height * (1.0 - t * t), _rng.randf_range(0.010, 0.022), 0.7))
	_scatter("Drops", places, customs, _material(DROPS), 2.0, DROPS_SEEN * maxf(strong, 0.4))


# A Decal is a picture thrown on whatever is inside its box, along its own
# downward axis: here, back into the cliff.
func _wet_the_rock() -> void:
	var wet: Decal = Decal.new()
	wet.name = "WetRock"
	wet.texture_albedo = WET
	wet.texture_orm = WET_SHINE
	wet.size = Vector3((half + WET_PAST) * 2.0, 5.2, height + 1.6)
	wet.cull_mask = 0xFFFFF & ~WATER_LAYER
	# Sharp in front, so a rock standing out in the spray is wet as well.
	wet.upper_fade = 0.08
	wet.lower_fade = 0.5
	wet.distance_fade_enabled = true
	wet.distance_fade_begin = WET_SEEN * maxf(might(), 0.3)
	wet.distance_fade_length = 15.0
	var middle: Vector3 = _spot(0, 0.0, 0.55)
	middle.y = _lip - height * 0.5 - 0.15
	wet.transform = Transform3D(Basis(_across, _flow, _across.cross(_flow)), middle + _flow * 0.2)
	add_child(wet)


# One MultiMesh of squares the shader moves about, so Godot has to be told how
# far they may stray ([param reach] metres), and is drawn out to [param seen].
func _scatter(title: String, places: Array[Transform3D], customs: PackedColorArray,
		material: ShaderMaterial, reach: float, seen: float) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = quad
	multi.instance_count = places.size()
	for i: int in places.size():
		multi.set_instance_transform(i, places[i])
		multi.set_instance_custom_data(i, customs[i])
	var drawn: MultiMeshInstance3D = MultiMeshInstance3D.new()
	drawn.name = title
	drawn.multimesh = multi
	drawn.material_override = material
	drawn.layers = WATER_LAYER
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box: AABB = AABB(foot(), Vector3.ZERO).expand(foot() + Vector3.UP * height * 0.6)
	drawn.custom_aabb = box.grow(reach)
	# In front of the curtain, wherever you stand: it is the nearer water.
	drawn.sorting_offset = 1.0
	add_child(drawn)
	PictureDetail.draw_out_to(drawn, seen)


static func _material(shader: Shader) -> ShaderMaterial:
	if not _materials.has(shader):
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter(&"strands", STRANDS)
		material.set_shader_parameter(&"foam", FOAM)
		_materials[shader] = material
	return _materials[shader]
