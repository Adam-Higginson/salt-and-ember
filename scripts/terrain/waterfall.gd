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
## Whatever the falls wet is on this one as well: the ground and the rocks, and nobody who
## walks up to them.
const WET_LAYER: int = 1 << 12
## How far to each side of the water the rock is wet, and how far away it
## still looks it, in metres.
const WET_PAST: float = 2.9
const WET_SEEN: float = 90.0
## Where the water strikes a rock on its way down: how finely that is looked
## for across the fall, how far each step of the water running off the rock is,
## in metres, how many steps it runs, and how fast, in metres a second.
const STRIKES: int = 48
const RUN_STEP: float = 0.1
const RUN_STEPS: int = 30
const RUN_SPEED: float = 2.4
## Two threads of it further apart than this (metres) are not one sheet; and over how many
## steps, or threads, a sheet frays out before it ends.
const RUN_APART: float = 0.5
const RUN_FRAY: int = 5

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


## Breaks the water on any of [param rocks] standing in its way: spray where it
## strikes, and a sheet of it running down over the rock and off its edge.
## The rocks must be this fall's siblings.
func break_on(rocks: Array[Node3D]) -> void:
	var shapes: Array[TriangleMesh] = []
	var places: Array[Transform3D] = []
	for rock: Node3D in rocks:
		if rock.position.distance_to(_spot(1, 0.0, 0.7)) > height + half:
			continue
		for node: Node in rock.find_children("*", "MeshInstance3D", true, false):
			var part: MeshInstance3D = node as MeshInstance3D
			var place: Transform3D = part.transform
			var above: Node = part.get_parent()
			while above != rock and above is Node3D:
				place = (above as Node3D).transform * place
				above = above.get_parent()
			shapes.append(part.mesh.generate_triangle_mesh())
			places.append(rock.transform * place)
	var struck: Array[PackedVector3Array] = []
	var runs: Array[PackedVector3Array] = []
	var faces: Array[PackedVector3Array] = []
	var spray: Array[Transform3D] = []
	var customs: PackedColorArray = PackedColorArray()
	for i: int in STRIKES + 1:
		var side: float = lerpf(-0.97, 0.97, float(i) / STRIKES)
		# Not before it has gathered speed: at the lip it only slides past.
		for row: int in range(DOWN * 2 / 5, DOWN):
			var hit: PackedVector3Array = _meet(shapes, places, _spot(1, side, float(row) / DOWN),
					_spot(1, side, float(row + 1) / DOWN))
			# Only on its upper side, and not on what stands in the pool.
			if hit.is_empty() or hit[1].y < 0.12 or hit[0].y < foot().y + 0.4:
				continue
			struck.append(hit)
			for k: int in 2:
				spray.append(Transform3D(Basis(_across * 0.05, Vector3.UP, _flow),
						hit[0] + hit[1] * 0.06))
				customs.append(Color(_rng.randf(), 0.0, _rng.randf_range(0.14, 0.34), 0.10))
			break
		if struck.size() == i:
			struck.append(PackedVector3Array())
	for i: int in struck.size():
		var run: PackedVector3Array = PackedVector3Array()
		var face: PackedVector3Array = PackedVector3Array()
		if not struck[i].is_empty():
			# How far it is to the dry columns on either side says which way it fans.
			var before: int = 0
			while i - before >= 0 and not struck[i - before].is_empty():
				before += 1
			var after: int = 0
			while i + after < struck.size() and not struck[i + after].is_empty():
				after += 1
			_run_off(shapes, places, struck[i], float(before - after) / (before + after), run, face)
		runs.append(run)
		faces.append(face)
	if spray.is_empty():
		return
	_scatter("Splash", spray, customs, _material(MIST), 2.5 + height * 0.5, DROPS_SEEN)
	_lay_the_run_off(runs, faces)


# The first place between [param from] and [param to] where one of the
# [param shapes] is met, and which way it faces there (nothing if none is).
func _meet(shapes: Array[TriangleMesh], places: Array[Transform3D], from: Vector3,
		to: Vector3) -> PackedVector3Array:
	var nearest: PackedVector3Array = PackedVector3Array()
	var best: float = INF
	for i: int in shapes.size():
		var back: Transform3D = places[i].affine_inverse()
		var hit: Dictionary = shapes[i].intersect_segment(back * from, back * to)
		if hit.is_empty():
			continue
		var met: Vector3 = hit["position"]
		var normal: Vector3 = hit["normal"]
		var at: Vector3 = places[i] * met
		if from.distance_to(at) < best:
			best = from.distance_to(at)
			var facing: Vector3 = (places[i].basis.inverse().transposed() * normal).normalized()
			if facing.dot(to - from) > 0.0:
				facing = -facing
			nearest = PackedVector3Array([at, facing])
	return nearest


# Follows the water from where it struck ([param hit]) down over the rock and
# off its edge to the pool.
# [param fan] is which way it spreads, -1 to 1 across the fall.
func _run_off(shapes: Array[TriangleMesh], places: Array[Transform3D], hit: PackedVector3Array,
		fan: float, run: PackedVector3Array, face: PackedVector3Array) -> void:
	var at: Vector3 = hit[0]
	var facing: Vector3 = hit[1]
	var going: Vector3 = _flow
	var falling: float = 0.0
	for step: int in RUN_STEPS:
		run.append(at + facing * 0.07)
		face.append(facing)
		if falling > 0.0:
			falling += 0.35
			going = (going + Vector3.DOWN * falling).normalized()
			at = at + going * RUN_STEP * 1.4
		else:
			var down: Vector3 = Vector3.DOWN - facing * facing.dot(Vector3.DOWN)
			# It fans out as it goes, or it would gather into one thin cord.
			going = (going * 0.4 + down + _flow * 0.15 + _across * fan * 0.35).normalized()
			var next: Vector3 = at + going * RUN_STEP
			var under: PackedVector3Array = _meet(shapes, places, next + facing * 0.22, next - facing * 0.22)
			if under.is_empty():
				falling = 0.1
				at = next
			else:
				at = under[0]
				facing = (facing + under[1]).normalized()
		at.y = maxf(at.y, foot().y - 0.12)


# Eases each thread of the run-off towards its neighbours, so the sheet doesn't crease
# over every facet of the rock.
func _even_out(runs: Array[PackedVector3Array], faces: Array[PackedVector3Array]) -> void:
	var before: Array[PackedVector3Array] = runs.duplicate()
	var faced: Array[PackedVector3Array] = faces.duplicate()
	for i: int in range(1, runs.size() - 1):
		if before[i - 1].is_empty() or before[i].is_empty() or before[i + 1].is_empty():
			continue
		var run: PackedVector3Array = before[i].duplicate()
		var face: PackedVector3Array = faced[i].duplicate()
		for step: int in run.size():
			var here: Vector3 = before[i][step]
			if here.distance_to(before[i - 1][step]) > RUN_APART \
					or here.distance_to(before[i + 1][step]) > RUN_APART:
				break
			var mean: Vector3 = (before[i - 1][step] + before[i + 1][step]) * 0.5
			# Never down into the rock.
			run[step] = Vector3(lerpf(here.x, mean.x, 0.6), maxf(here.y - 0.02, lerpf(here.y, mean.y, 0.6)),
					lerpf(here.z, mean.z, 0.6))
			face[step] = (faced[i - 1][step] + faced[i][step] + faced[i + 1][step]).normalized()
		runs[i] = run
		faces[i] = face


# The last step of each thread: where it goes into the pool, or tears from the next.
func _where_it_ends(runs: Array[PackedVector3Array]) -> PackedInt32Array:
	var ends: PackedInt32Array = PackedInt32Array()
	for i: int in runs.size():
		var end: int = 0
		while end < runs[i].size() - 1 and runs[i][end].y > foot().y - 0.05:
			var torn: bool = false
			for near: int in [i - 1, i + 1]:
				if near >= 0 and near < runs.size() and not runs[near].is_empty() \
						and runs[i][end + 1].distance_to(runs[near][end + 1]) > RUN_APART:
					torn = true
			if torn:
				break
			end += 1
		ends.append(end)
	return ends


func _lay_the_run_off(runs: Array[PackedVector3Array], faces: Array[PackedVector3Array]) -> void:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var made: bool = false
	for pass_over: int in 3:
		_even_out(runs, faces)
	var ends: PackedInt32Array = _where_it_ends(runs)
	for i: int in runs.size() - 1:
		if runs[i].is_empty() or runs[i + 1].is_empty():
			continue
		for step: int in RUN_STEPS - 1:
			var corners: Array[Vector2i] = [Vector2i(i, step), Vector2i(i + 1, step),
					Vector2i(i, step + 1), Vector2i(i + 1, step + 1)]
			if step + 1 > mini(ends[i], ends[i + 1]):
				break
			for k: int in [0, 1, 2, 1, 3, 2]:
				var column: int = corners[k].x
				var row: int = corners[k].y
				var side: float = lerpf(-1.0, 1.0, float(column) / STRIKES)
				# Fraying at the sides of the sheet, wherever those are.
				var rim: float = 1.0
				for off: int in range(-4, 5):
					var near: int = column + off
					if near < 0 or near >= runs.size() or runs[near].is_empty():
						rim = minf(rim, (absf(off) - 1.0) / 4.0)
					else:
						rim = minf(rim, float(absi(off) + maxi(ends[near] - row, 0)) / RUN_FRAY)
				tool.set_normal(faces[column][row])
				tool.set_tangent(Plane(_across, 1.0))
				tool.set_uv(Vector2(side * half, row * RUN_STEP / RUN_SPEED))
				tool.set_uv2(Vector2(rim * 0.5, 0.95))
				tool.set_color(Color(0.5, 0.6 + 0.35 * _tongue(side), might()))
				tool.add_vertex(runs[column][row])
				made = true
	if not made:
		return
	var sheet: MeshInstance3D = MeshInstance3D.new()
	sheet.name = "RunOff"
	sheet.mesh = tool.commit()
	sheet.material_override = _material(CURTAIN)
	sheet.layers = WATER_LAYER
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)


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
	for i: int in roundi(lerpf(8.0, 38.0, strong)):
		var at: Vector3 = land + _flow * _rng.randf_range(0.0, 0.4) - Vector3.UP * 0.1
		places.append(Transform3D(Basis(_across * half * 0.6, Vector3.UP, _flow), at))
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
	# The ground is only marked in the game, or the mark would be saved into its scene.
	wet.cull_mask = 0xFFFFF & ~WATER_LAYER if Engine.is_editor_hint() else WET_LAYER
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
