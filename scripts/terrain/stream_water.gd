class_name StreamWater
extends MeshInstance3D
## The water in the home island's stream (#316): a ribbon laid along the
## stream's course ([method HomeIslandShape.stream_course]) just above its
## bed, from the spring to the shore, drawn by
## [code]stream_water.gdshader[/code]. It never climbs: each stretch lies no
## higher than the one above it, so it runs and falls but never flows uphill.
## Where the stream goes under a path the water fades out and back in (the
## walkway is kept there). It is looks only: you walk through it.

const SHADER: Shader = preload("res://shaders/stream_water.gdshader")
## How far apart the ribbon's cross-pieces are, in metres.
const STEP: float = 0.4
## How deep the water lies over the bed and half its width, in metres: on
## level ground, and on a fall (deeper, so it clears the bed's steps, and
## narrower).
const DEPTH: Vector2 = Vector2(0.13, 0.3)
const HALF_WIDTH: Vector2 = Vector2(0.75, 0.5)
## An edge of the water lies no higher than this above the ground under it,
## so on a face where a bank falls away the water follows it down.
const EDGE_OVER: float = 0.06
## The water ends where the bed is this close to the sea's height.
const SHORE: float = 0.25
## It fades in over this many metres from the spring, and out and in again
## this close to a path's middle.
const SPRING_FADE: float = 2.0
const PATH_FADE: Vector2 = Vector2(1.0, 2.2)
## A bed this steep (rise over run) is a fall, drawn as white water.
const FALL_SLOPE: Vector2 = Vector2(0.25, 1.2)

## Where the ground's height is read from: x, z to height.
var ground: Callable = Callable()
## How long the ribbon is, in metres, and its highest and lowest water, for
## the tests.
var run: float = 0.0
var top: float = 0.0
var bottom: float = 0.0

var _shape: HomeIslandShape = HomeIslandShape.new()


## Lays the ribbon.
func build() -> void:
	var course: PackedVector2Array = _resampled(HomeIslandShape.stream_course())
	var vertices: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var colours: PackedColorArray = PackedColorArray()
	var normals: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var surface: float = INF
	var far: float = 0.0
	var rows: int = 0
	for i: int in course.size():
		var at: Vector2 = course[i]
		var bed: float = _height(at)
		if bed < SHORE:
			break
		# How steeply the bed falls here, over a metre or so.
		var down: Vector2 = course[mini(i + 2, course.size() - 1)]
		var up: Vector2 = course[maxi(i - 2, 0)]
		var fall: float = maxf(_height(up) - _height(down), 0.0) / maxf(up.distance_to(down), 0.01)
		var falling: float = smoothstep(FALL_SLOPE.x, FALL_SLOPE.y, fall)
		# Never uphill: no higher than the water just upstream.
		surface = minf(surface, bed + lerpf(DEPTH.x, DEPTH.y, falling))
		var ahead: Vector2 = course[mini(i + 1, course.size() - 1)]
		var behind: Vector2 = course[maxi(i - 1, 0)]
		var along: Vector2 = (ahead - behind).normalized()
		var across: Vector2 = along.orthogonal()
		var steep: float = falling
		var shows: float = smoothstep(0.0, SPRING_FADE, far) \
				* smoothstep(PATH_FADE.x, PATH_FADE.y, _shape.path_at(at.x, at.y).x)
		for side: float in [-1.0, 1.0]:
			var edge: Vector2 = at + across * side * lerpf(HALF_WIDTH.x, HALF_WIDTH.y, falling)
			vertices.append(Vector3(edge.x, minf(surface, _height(edge) + EDGE_OVER
					+ lerpf(DEPTH.x, DEPTH.y, falling)), edge.y))
			uvs.append(Vector2(side * 0.5 + 0.5, far))
			colours.append(Color(steep, 0.0, 0.0, shows))
			normals.append(Vector3.UP)
		if rows > 0:
			var base: int = (rows - 1) * 2
			indices.append_array(PackedInt32Array([base, base + 1, base + 2,
					base + 1, base + 3, base + 2]))
		else:
			top = surface
		rows += 1
		far += STEP
		bottom = surface
	run = maxf(far - STEP, 0.0)
	if rows < 2:
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var ribbon: ArrayMesh = ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = ribbon
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# [param course] as points [constant STEP] apart.
func _resampled(course: PackedVector2Array) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var carried: float = 0.0
	for i: int in course.size() - 1:
		var a: Vector2 = course[i]
		var b: Vector2 = course[i + 1]
		var piece: float = a.distance_to(b)
		var at: float = carried
		while at < piece:
			points.append(a.lerp(b, at / piece))
			at += STEP
		carried = at - piece
	return points


func _height(at: Vector2) -> float:
	if ground.is_valid():
		var h: float = ground.call(at.x, at.y)
		if not is_nan(h):
			return h
	return _shape.height_at(at.x, at.y)
