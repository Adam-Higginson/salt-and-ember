@tool
class_name Bunting
extends Node3D
## A string of handmade bunting. Set [member start] and [member end] (two
## points, in this node's own space) and it hangs a rope between them on a
## natural catenary curve, with a row of slightly irregular cloth triangles
## along it. The cloth is moved by the shared wind in a vertex shader
## (shaders/bunting.gdshader), with the ripple running along the string, so it
## costs one draw call and no cloth simulation.
##
## Everything is rebuilt as you change a setting, in the editor too. Drag the
## two end points to the eaves, posts or poles you want it between.

## Where the string is tied at one end, in this node's space.
@export var start: Vector3 = Vector3(-2.0, 0.0, 0.0):
	set(value):
		start = value
		_rebuild()
## Where the string is tied at the other end.
@export var end: Vector3 = Vector3(2.0, 0.0, 0.0):
	set(value):
		end = value
		_rebuild()
## How far the middle of the string hangs below the straight line, in metres.
@export_range(0.0, 3.0, 0.05) var sag: float = 0.6:
	set(value):
		sag = value
		_rebuild()
## How many flags hang on it.
@export_range(1, 60) var flag_count: int = 9:
	set(value):
		flag_count = value
		_rebuild()
## How big a flag is: its width across the top, in metres (its drop is a bit
## more, as a flag is a long triangle).
@export_range(0.1, 0.8, 0.01) var flag_size: float = 0.42:
	set(value):
		flag_size = value
		_rebuild()
## The cloth's dyes. They go round in a shuffled order, so keep it to a few:
## the village's accents are rust red, dusty teal, mustard ochre and cream linen.
@export var colours: PackedColorArray = PackedColorArray([
		Color(0.58, 0.18, 0.12), Color(0.15, 0.42, 0.45),
		Color(0.8, 0.55, 0.1), Color(0.88, 0.8, 0.64)]):
	set(value):
		colours = value
		_rebuild()
## How much of the dye the sun has taken: 0 is new cloth, 1 is bleached.
@export_range(0.0, 0.9, 0.01) var sun_fade: float = 0.16:
	set(value):
		sun_fade = value
		_apply_look()
## How hard the wind works it, as a share of the island's wind: 0 hangs still,
## 1 follows the wind, 2 is a gale.
@export_range(0.0, 2.5, 0.05) var wind_strength: float = 1.0:
	set(value):
		wind_strength = value
		_apply_look()
## The colour of the rope.
@export var rope_colour: Color = Color(0.42, 0.33, 0.22):
	set(value):
		rope_colour = value
		_apply_look()
## Makes this string's flags its own (their size, tilt and order of colour).
@export var seed_value: int = 7:
	set(value):
		seed_value = value
		_rebuild()

const SHADER: Shader = preload("res://shaders/bunting.gdshader")
const ROPE_WIDTH: float = 0.022
## How many straight pieces the rope is cut into.
const ROPE_PIECES: int = 20

## The mesh it draws: a child that is not saved with the scene (it is rebuilt
## from the settings above, so the scene file stays small).
var drawn: MeshInstance3D = null
var _cloth: ShaderMaterial = null
var _rope: StandardMaterial3D = null


func _ready() -> void:
	_rebuild()


## Where the rope is at [param t] (0 at [member start], 1 at [member end]), in
## this node's space: a catenary dipping [member sag] at its lowest.
func point_at(t: float) -> Vector3:
	var on_line: Vector3 = start.lerp(end, t)
	on_line.y -= sag * _hang(t)
	return on_line


func _hang(t: float) -> float:
	# A catenary, cosh, is 1 at the middle of the string and 0 at both ends;
	# its steepness is how taut the string is (a longer span is more taut for
	# the same sag).
	var run: float = Vector2(end.x - start.x, end.z - start.z).length()
	if run < 0.01 or sag < 0.001:
		return 0.0
	var k: float = _steepness(run)
	var edge: float = cosh(k * 0.5)
	return (cosh(k * (t - 0.5)) - edge) / (1.0 - edge)


## The k of a catenary a*cosh(x/a) that dips [member sag] over [param run]
## metres (k is run divided by a), found by bisection.
func _steepness(run: float) -> float:
	var low: float = 0.01
	var high: float = 60.0
	var ratio: float = sag / run
	for i: int in 40:
		var mid: float = (low + high) * 0.5
		# The dip over the span, as a share of it, for this steepness.
		var dip: float = (cosh(mid * 0.5) - 1.0) / mid
		if dip > ratio:
			high = mid
		else:
			low = mid
	return (low + high) * 0.5


func _rebuild() -> void:
	if not is_inside_tree() or colours.is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var mesh_out: ArrayMesh = ArrayMesh.new()
	_add_rope(mesh_out)
	_add_flags(mesh_out, rng)
	_drawing().mesh = mesh_out
	# The wind moves cloth past the mesh's own bounds.
	_drawing().extra_cull_margin = 0.6
	_apply_look()


func _add_rope(into: ArrayMesh) -> void:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	# Two thin strips crossed, so the rope has a body from any side.
	for piece: int in ROPE_PIECES:
		var a: Vector3 = point_at(float(piece) / ROPE_PIECES)
		var b: Vector3 = point_at(float(piece + 1) / ROPE_PIECES)
		var along: Vector3 = (b - a).normalized()
		var side: Vector3 = along.cross(Vector3.UP)
		if side.length() < 0.001:
			side = Vector3.RIGHT
		side = side.normalized() * ROPE_WIDTH
		var up: Vector3 = side.cross(along).normalized() * ROPE_WIDTH
		for offset: Vector3 in [side, up]:
			var base: int = verts.size()
			verts.append_array(PackedVector3Array([a - offset, a + offset, b - offset, b + offset]))
			var normal: Vector3 = offset.cross(along).normalized()
			normals.append_array(PackedVector3Array([normal, normal, normal, normal]))
			indices.append_array(PackedInt32Array(
					[base, base + 1, base + 2, base + 1, base + 3, base + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	into.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _add_flags(into: ArrayMesh, rng: RandomNumberGenerator) -> void:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var uv2s: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	var order: Array[int] = _colour_order(rng)
	var span: float = start.distance_to(end)
	var margin: float = minf(0.12, 0.6 / maxf(span, 0.1))
	for i: int in flag_count:
		# Hand-hung: spaced about evenly, never exactly.
		var t: float = lerpf(margin, 1.0 - margin, (float(i) + 0.5) / flag_count)
		t += rng.randf_range(-0.25, 0.25) / maxf(flag_count, 1) * 0.6
		var width: float = flag_size * rng.randf_range(0.85, 1.12)
		var drop: float = flag_size * rng.randf_range(1.05, 1.5)
		var half_t: float = width * 0.5 / maxf(span, 0.1)
		var left: Vector3 = point_at(t - half_t)
		var right: Vector3 = point_at(t + half_t)
		var middle: Vector3 = (left + right) * 0.5
		var along: Vector3 = (right - left).normalized()
		# Pins a little off the vertical, and a twist about the string.
		var tip: Vector3 = middle + Vector3.DOWN * drop \
				+ along * rng.randf_range(-0.05, 0.05) * flag_size \
				+ Vector3.UP.cross(along).normalized() * rng.randf_range(-0.06, 0.06)
		var normal: Vector3 = (right - left).cross(tip - left).normalized()
		var dye: Color = colours[order[i % order.size()]]
		# A little different, cloth to cloth.
		dye = dye.lightened(rng.randf_range(-0.06, 0.05))
		var variation: float = rng.randf()
		verts.append_array(PackedVector3Array([left, right, tip]))
		normals.append_array(PackedVector3Array([normal, normal, normal]))
		uvs.append_array(PackedVector2Array(
				[Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.5, 1.0)]))
		var place: Vector2 = Vector2(t, variation)
		uv2s.append_array(PackedVector2Array([place, place, place]))
		cols.append_array(PackedColorArray([dye, dye, dye]))
	if verts.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_COLOR] = cols
	into.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## The colour of each flag in turn: the palette shuffled, never the same twice
## running.
func _colour_order(rng: RandomNumberGenerator) -> Array[int]:
	var order: Array[int] = []
	var last: int = -1
	for i: int in flag_count:
		var pick: int = rng.randi() % colours.size()
		if colours.size() > 1 and pick == last:
			pick = (pick + 1 + rng.randi() % (colours.size() - 1)) % colours.size()
		order.append(pick)
		last = pick
	return order


func _apply_look() -> void:
	if drawn == null or drawn.mesh == null:
		return
	if _cloth == null:
		_cloth = ShaderMaterial.new()
		_cloth.shader = SHADER
	_cloth.set_shader_parameter("wind_scale", wind_strength)
	_cloth.set_shader_parameter("fade", sun_fade)
	if _rope == null:
		_rope = StandardMaterial3D.new()
		_rope.roughness = 0.95
		_rope.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rope.albedo_color = rope_colour
	var mesh_surfaces: int = drawn.mesh.get_surface_count()
	if mesh_surfaces > 0:
		drawn.mesh.surface_set_material(0, _rope)
	if mesh_surfaces > 1:
		drawn.mesh.surface_set_material(1, _cloth)


func _drawing() -> MeshInstance3D:
	if drawn == null:
		drawn = MeshInstance3D.new()
		drawn.name = "Drawn"
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# No owner: it is drawn fresh each time and never saved.
		add_child(drawn)
	return drawn
