@tool
class_name HangingChain
extends MultiMeshInstance3D
## One of the enormous chains in the Grave of the Lanterns: iron links
## strung from [member top] down to [member bottom] (both in this node's own
## space), sagging a little between them, each link turned a quarter turn
## from the one before as real chain is. It runs in the editor too, so move
## its ends in the Inspector and the chain follows.
##
## All the links are one [MultiMesh] (many copies of one mesh drawn in a
## single go), which is how a long chain stays cheap.
##
## A link is a plain torus until [member link_model] (or [member link_mesh]) is
## set: then every link is that mesh instead, the Meshy chain link
## (assets/third_party/meshy/chain_link, #234). A link mesh lies the way the
## Meshy one does: its length along Y, its width along X, its thickness along
## Z. It is scaled so its length is [member link_length], and its own paint is
## used (so [member thickness] and [member iron] only dress the torus).

## Where the chain starts and ends, in metres in this node's own space.
@export var top: Vector3 = Vector3.ZERO:
	set(value):
		top = value
		_rebuild_if_ready()
@export var bottom: Vector3 = Vector3(0.0, -20.0, 0.0):
	set(value):
		bottom = value
		_rebuild_if_ready()
## How far the middle hangs below the straight line between the ends, in metres.
@export var sag: float = 1.5:
	set(value):
		sag = value
		_rebuild_if_ready()
## How long one link is, in metres.
@export var link_length: float = 0.7:
	set(value):
		link_length = maxf(value, 0.05)
		_rebuild_if_ready()
## How thick the iron of a link is, in metres.
@export var thickness: float = 0.08:
	set(value):
		thickness = maxf(value, 0.01)
		_rebuild_if_ready()
## The iron. Only for the plain torus: a link model brings its own paint.
@export var iron: Material:
	set(value):
		iron = value
		_rebuild_if_ready()
## A model file for one link (a .glb), under res://assets/third_party/. If the
## file isn't there (a fresh clone, or CI, has no art) the torus is used.
@export_file("*.glb", "*.gltf") var link_model: String = "":
	set(value):
		link_model = value
		_rebuild_if_ready()
## A mesh for one link, used instead of [member link_model] when set.
@export var link_mesh: Mesh:
	set(value):
		link_mesh = value
		_rebuild_if_ready()

## Maximum crosswind travel in metres at midspan. Only the long sea span moves.
@export_range(0.0, 1.0) var sway_metres: float = 0.0:
	set(value):
		sway_metres = value
		if is_node_ready():
			_set_motion()

const GROUP: StringName = &"hanging_chains"
## The iron the links are painted with.
const IRON_SHADER: Shader = preload("res://shaders/chain_iron.gdshader")
## A piece of the link mesh smaller than this share of the biggest is a moss card.
const CARD_SHARE: float = 0.2
## How far out from its middle a link can be struck, as a share of its length.
const STRIKE: float = 0.25

## Link meshes already taken from their model files, so a chain rebuilt in the
## editor (or the Grave's three chains) reads each file once.
static var _loaded: Dictionary[String, Mesh] = {}


## How long a tug takes from slack to taut and back, in seconds.
const TUG_SECONDS: float = 4.0

var _crosswind: Vector3 = Vector3.ZERO
var _fitted: Mesh
# How much of the sag has been pulled out, 0 to 1, and the shudder that goes
# through it while it is.
var _taut: float = 0.0
var _shiver: Vector3 = Vector3.ZERO
var _tug: Tween = null


func _set_motion() -> void:
	var active: bool = sway_metres > 0.0 and not Engine.is_editor_hint()
	set_physics_process(active)
	if not active and _crosswind != Vector3.ZERO:
		_crosswind = Vector3.ZERO
		_pose_links()


func _physics_process(delta: float) -> void:
	advance_sway(WindModel.shared, delta)


## The span takes time to respond to gusts, even if the wind stops suddenly.
func advance_sway(wind: WindModel, delta: float) -> void:
	var across: Vector3 = Vector3.UP.cross(bottom - top).normalized()
	var breeze: Vector2 = wind.velocity().limit_length(1.0)
	var pressure: float = across.dot(Vector3(breeze.x, 0.0, breeze.y))
	var swing: float = 0.24 + 0.76 * sin(wind.time * TAU / 12.8)
	var target: Vector3 = across * pressure * swing * sway_metres
	_crosswind = _crosswind.lerp(target, 1.0 - exp(-delta * 0.92))
	_pose_links()


## The chain takes the weight: it jerks straight, shudders and eases back.
func tug() -> void:
	if _tug != null:
		_tug.kill()
	_tug = create_tween()
	_tug.tween_method(strain, 0.0, TUG_SECONDS, TUG_SECONDS)


## Poses the chain [param seconds] into a tug.
func strain(seconds: float) -> void:
	var let_go: float = 1.0 - smoothstep(1.2, TUG_SECONDS, seconds)
	_taut = smoothstep(0.0, 0.18, seconds) * let_go
	var across: Vector3 = Vector3.UP.cross(bottom - top).normalized()
	var ring: float = sin(seconds * TAU * 3.2) * exp(-seconds * 1.7) * let_go
	_shiver = (across * 0.35 + Vector3.UP * 0.65) * ring * sag * 0.3
	_pose_links()


## How much of its sag a tug has pulled out just now, 0 to 1.
func tautness() -> float:
	return _taut


func _pose_links() -> void:
	var count: int = link_count()
	for index: int in count:
		multimesh.set_instance_transform(index, link_transform(index, count, _fitted))


# Built from code: a save must not write it into the scene.
func _validate_property(property: Dictionary) -> void:
	Unsaved.not_stored(property, [&"multimesh"])


func _ready() -> void:
	add_to_group(GROUP)
	rebuild()
	_set_motion()


## How many links the chain has.
func link_count() -> int:
	return multimesh.instance_count if multimesh != null else 0


## Where along the chain [param share] of the way down is (0 the top, 1 the
## bottom), in this node's own space: a gentle curve sagging below the line.
func point_at(share: float) -> Vector3:
	var middle: Vector3 = (top + bottom) * 0.5 + Vector3.DOWN * sag * 2.0 * (1.0 - _taut)
	var a: Vector3 = top.lerp(middle, share)
	var b: Vector3 = middle.lerp(bottom, share)
	# Hold the end links and their tangents rigid at the mooring and seabed.
	var weight: float = smoothstep(0.06, 0.50, minf(share, 1.0 - share))
	return a.lerp(b, share) + (_crosswind + _shiver) * weight


## Where something flying from [param from] to [param to] (in the world) first
## strikes the iron, or [constant Vector3.INF] if it passes by. The links have no
## collision, so this is measured from their middles.
func struck_at(from: Vector3, to: Vector3) -> Vector3:
	var nearest: Vector3 = Vector3.INF
	var count: int = link_count()
	var half: Vector3 = (bottom - top).normalized() * link_length * 0.5
	for index: int in count:
		var middle: Vector3 = point_at((float(index) + 0.5) / count)
		var met: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
				from, to, to_global(middle - half), to_global(middle + half))
		if met[0].distance_to(met[1]) < link_length * STRIKE \
				and from.distance_to(met[0]) < from.distance_to(nearest):
			nearest = met[0]
	return nearest


## Builds the links again.
func rebuild() -> void:
	var count: int = _planned_count()
	var model: Mesh = _model_link()
	_fitted = model
	var torus: TorusMesh = null
	if model == null:
		torus = TorusMesh.new()
		torus.outer_radius = 0.5
		torus.inner_radius = 0.5 - thickness / link_length * 1.4
		torus.rings = 10
		torus.ring_segments = 6
		torus.material = iron
	var links: MultiMesh = MultiMesh.new()
	links.transform_format = MultiMesh.TRANSFORM_3D
	links.mesh = model if model != null else torus
	links.instance_count = count
	for index: int in count:
		links.set_instance_transform(index, link_transform(index, count, model))
	multimesh = links


## Where link [param index] of [param count] sits, in this node's own space.
## [param model] is the link mesh, or null for the torus.
func link_transform(index: int, count: int, model: Mesh) -> Transform3D:
	var share: float = (float(index) + 0.5) / count
	var here: Vector3 = point_at(share)
	var ahead: Vector3 = point_at(minf(share + 0.01, 1.0))
	var behind: Vector3 = point_at(maxf(share - 0.01, 0.0))
	var along: Vector3 = (ahead - behind).normalized()
	var side: Vector3 = along.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = along.cross(Vector3.RIGHT)
	side = side.normalized()
	# Every other link is turned a quarter turn about the chain.
	if index % 2 == 1:
		side = along.cross(side).normalized()
	var axis: Vector3 = side.cross(along).normalized()
	if model != null:
		# X across the link, Y along the chain, Z through the iron; the mesh's
		# middle sits on the chain.
		var box: AABB = model.get_aabb()
		var scale_up: float = link_length / maxf(box.size.y, 0.0001)
		var fitted: Basis = Basis(side, along, axis) * Basis.from_scale(Vector3.ONE * scale_up)
		return Transform3D(fitted, here - fitted * box.get_center())
	# A torus lies flat in its own XZ plane: X across the link, Z along the
	# chain (stretched, as a link is longer than it's wide).
	var link_basis: Basis = Basis(side * link_length * 0.62, axis * link_length * 0.62,
			along * link_length)
	return Transform3D(link_basis, here)


# How many links fit along the chain.
func _planned_count() -> int:
	var span: float = 0.0
	var steps: int = 64
	for index: int in steps:
		span += point_at(float(index) / steps).distance_to(point_at(float(index + 1) / steps))
	# Links overlap where they hook through each other.
	var pitch: float = link_length * 0.78
	return maxi(int(span / pitch), 1)


# The mesh for one link from [member link_mesh] or [member link_model], or null
# for the plain torus.
func _model_link() -> Mesh:
	if link_mesh != null:
		return link_mesh
	if link_model.is_empty() or not ResourceLoader.exists(link_model):
		return null
	if not Engine.is_editor_hint() and _loaded.has(link_model):
		return _loaded[link_model]
	var scene: PackedScene = load(link_model) as PackedScene
	if scene == null:
		return null
	var root: Node = scene.instantiate()
	var mesh: Mesh = null
	for found: Node in root.find_children("*", "MeshInstance3D", true, false):
		mesh = (found as MeshInstance3D).mesh
		break
	root.free()
	if mesh == null:
		return null
	mesh = _weathered(mesh)
	if not Engine.is_editor_hint():
		_loaded[link_model] = mesh
	return mesh


## No sunset on its edges: this chain alone, dark iron against the storm. The
## links are shared with every other chain, so it gets a mesh of its own.
func cool_for_the_night() -> void:
	if multimesh == null or multimesh.mesh == null:
		return
	var cold: Mesh = multimesh.mesh.duplicate() as Mesh
	for surface: int in cold.get_surface_count():
		var iron: ShaderMaterial = cold.surface_get_material(surface) as ShaderMaterial
		if iron == null or iron.shader != IRON_SHADER:
			continue
		iron = iron.duplicate() as ShaderMaterial
		iron.set_shader_parameter(&"sun_rim", Color(0.3, 0.42, 0.7))
		iron.set_shader_parameter(&"rim_strength", 0.3)
		cold.surface_set_material(surface, iron)
	multimesh.mesh = cold


# A copy of the Meshy link as dark iron: the loose moss cards (small pieces
# standing off the link, flat triangles that show their edges) are left out,
# and the painted rust is replaced by the chain_iron shader, which reads only
# how light the texture is.
func _weathered(source: Mesh) -> Mesh:
	var result: ArrayMesh = ArrayMesh.new()
	for surface: int in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(surface)
		arrays = without_cards(arrays)
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var paint: BaseMaterial3D = source.surface_get_material(surface) as BaseMaterial3D
		var iron_paint: ShaderMaterial = ShaderMaterial.new()
		iron_paint.shader = IRON_SHADER
		if paint != null and paint.albedo_texture != null:
			iron_paint.set_shader_parameter(&"albedo_texture", paint.albedo_texture)
		result.surface_set_material(surface, iron_paint)
	return result


## [param arrays] with every connected piece of under [constant CARD_SHARE] of
## the biggest piece left out: the link is one big piece, the moss cards are
## dozens of tiny ones.
func without_cards(arrays: Array) -> Array:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		return arrays
	# Union-find over vertices, welding those at the same place (the texture
	# seams split them).
	var parent: PackedInt32Array = PackedInt32Array()
	parent.resize(verts.size())
	var first_at: Dictionary[Vector3i, int] = {}
	for index: int in verts.size():
		parent[index] = index
		var spot: Vector3i = Vector3i((verts[index] * 10000.0).round())
		if first_at.has(spot):
			parent[index] = first_at[spot]
		else:
			first_at[spot] = index
	var triangles: int = indices.size() / 3
	for triangle: int in triangles:
		var root: int = _root(parent, indices[triangle * 3])
		for corner: int in [1, 2]:
			var other: int = _root(parent, indices[triangle * 3 + corner])
			if other != root:
				parent[other] = root
	var sizes: Dictionary[int, int] = {}
	var biggest: int = 0
	for triangle: int in triangles:
		var root: int = _root(parent, indices[triangle * 3])
		sizes[root] = sizes.get(root, 0) + 1
		biggest = maxi(biggest, sizes[root])
	var kept: PackedInt32Array = PackedInt32Array()
	for triangle: int in triangles:
		if sizes[_root(parent, indices[triangle * 3])] >= biggest * CARD_SHARE:
			kept.append(indices[triangle * 3])
			kept.append(indices[triangle * 3 + 1])
			kept.append(indices[triangle * 3 + 2])
	arrays[Mesh.ARRAY_INDEX] = kept
	return arrays


func _root(parent: PackedInt32Array, start: int) -> int:
	var node: int = start
	while parent[node] != node:
		parent[node] = parent[parent[node]]
		node = parent[node]
	return node


func _rebuild_if_ready() -> void:
	if is_node_ready():
		rebuild()
