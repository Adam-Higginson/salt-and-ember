@tool
class_name ThirdPartyModel
extends Node3D
## Dresses the scene with a third-party model when its file is there, and
## otherwise leaves our greybox stand-in showing.
##
## Third-party art lives in the gitignored assets/third_party/, so a scene
## can't reference it directly: on a fresh clone (or in CI) the file is
## missing and the scene would fail to load. This node loads the model by
## path instead, as a child, and hides the [member stand_ins]. Gameplay
## (collision, interaction) always stays on our own scenes; models are only
## looks.
##
## It runs in the editor too ([code]@tool[/code]), so you see the real model
## while placing things. The loaded model is never saved into the scene.
##
## Models from the packs are built at their own scale, so the model is
## fitted into [member fit_size] (sitting on this node's origin, centred).
##
## With a [member style], the model is drawn stylised instead (#168): every
## surface gets the soft cel-shaded character material, with its own texture,
## and an outline. Clearing the style dresses it again exactly as it was made.

## Emitted each time [method dress] has run. [param shown] says whether the
## model is showing (true) or the greybox is (false), so a node that drives
## the model (its animations, say) can find it.
signal dressed(shown: bool)

## The bit of a body mesh's [code]hidden_bones[/code] that hides its loose
## hair (marked in its vertex colour's red by [CharacterModel]) under an
## outfit that tucks hair in. Bones are bits from 0 up, and our rigs have
## 24, so this one is free.
const TUCKED_HAIR_BIT: int = 30
## How many vertices a row of [method face_shares] holds (the shader's too).
const SHARES_ACROSS: int = 512

## The model file, under res://assets/third_party/.
@export_file("*.gltf", "*.glb") var path: String = "":
	set(value):
		path = value
		if is_inside_tree() and not _holding:
			dress()
## The box the model is fitted into, in metres. Zero keeps its own size.
## A rigged model whose armature is scaled (Meshy's are, by 0.01, with their
## animations in centimetres) can't be measured this way: its mesh reads 100
## times too small, so fitting blows it up and its animations fly off. Leave
## this zero for those and scale this node instead.
@export var fit_size: Vector3 = Vector3.ZERO:
	set(value):
		fit_size = value
		if is_inside_tree():
			dress()
## Leave the model exactly as its file places it, at this node's origin and
## scale, instead of sitting it on the origin (and fitting it): for a set built
## around each model's own origin. [member fit_size] is then ignored.
@export var keep_placement: bool = false:
	set(value):
		keep_placement = value
		if is_inside_tree():
			dress()
## Stretch to fill [member fit_size] exactly (for boxy furniture like
## counters). Off scales evenly to fit inside it, keeping the model's shape.
@export var stretch: bool = false:
	set(value):
		stretch = value
		if is_inside_tree():
			dress()
## Greybox meshes to hide while the model shows.
@export var stand_ins: Array[VisualInstance3D] = []
## Multiplies the model's colours: above 1 in a channel makes it stronger,
## e.g. to keep greens green under warm lamplight.
@export var tint: Color = Color.WHITE
## Treat texture alpha as opaque, for solid props whose source textures have alpha.
@export var opaque: bool = false
## Draws the model stylised (cel shading, warm shadows, rim light, outline),
## sharing this look's settings with every other model that uses it. Empty
## draws it as it was made. Changing the look's settings shows at once.
@export var style: CharacterStyle:
	set(value):
		if style != null and style.changed.is_connected(_restyle):
			style.changed.disconnect(_restyle)
		style = value
		if style != null:
			style.changed.connect(_restyle)
		if is_inside_tree():
			dress()
## What this character wears: pieces put on its skeleton when the model
## loads, each following its animations. Empty wears only the model's own paint.
@export var outfit: CharacterOutfit:
	set(value):
		if outfit != null and outfit.changed.is_connected(_redress):
			outfit.changed.disconnect(_redress)
		outfit = value
		if outfit != null:
			outfit.changed.connect(_redress)
		_redress()
## Repaints this character's near-white cloth (only with a [member style]):
## a stand-in for outfits. Empty leaves its paint as it is.
@export var recolour: ClothRecolour:
	set(value):
		if recolour != null and recolour.changed.is_connected(_restyle):
			recolour.changed.disconnect(_restyle)
		recolour = value
		if recolour != null:
			recolour.changed.connect(_restyle)
		_restyle()
## Whether the model casts shadows. Off for a backdrop that would otherwise
## put the whole scene in its shade (an island's cliffs, with a low sun
## behind them).
@export var casts_shadow: bool = true
## Draws every surface with a copy of this material instead (#306), handed
## the surface's own texture as its [code]albedo_texture[/code]: for the
## home island's Meshy buildings and props up close
## ([code]meshy_prop.gdshader[/code]: depth, grain and lit windows). Not with
## a [member style].
@export var surface: ShaderMaterial = null
## Draws the back of every surface too (#318): for a model made as one mesh
## whose thin parts are a single layer, like an islander's hat brim, which
## vanishes when seen from underneath otherwise. With a [member style] its
## back faces are drawn as the inside of cloth (shaded), where the stylised
## shader would throw them away; without one, its materials stop culling
## them (not culling: drawing both sides).
@export var double_sided: bool = false:
	set(value):
		double_sided = value
		if is_inside_tree():
			dress()

## Every model loaded this run, kept so the next copy of a scene doesn't load
## it from disk again: the ship is made many times in the tests, and freeing it
## would otherwise free its models too (#196).
static var _loaded: Dictionary[String, PackedScene] = {}
## The files being read on another thread now (see [method fetch]).
static var _fetching: Dictionary[String, bool] = {}
# Files that are there but could not be read, so nothing waits for them again.
static var _broken: Dictionary[String, bool] = {}
## Reads every file on the spot instead, so a run takes the same number of
## frames however busy the machine is. For tests.
static var reads_at_once: bool = false

## The loaded model, or null when its file isn't there.
var model: Node3D = null
## The stylised materials on the model now, kept to follow [member style]'s changes.
var _styled: Array[ShaderMaterial] = []
## Whether a change is being made that dresses the model once at its end
## ([method dress_as]), so changing the path and outfit don't each dress it.
var _holding: bool = false


func _ready() -> void:
	dress()


## Loads and fits the source model, returning whether it is showing.
func dress() -> bool:
	if model != null:
		model.queue_free()
		model = null
	_styled.clear()
	var scene: PackedScene = null
	if not path.is_empty() and ResourceLoader.exists(path):
		scene = _load_model(path)
	if scene == null:
		_show_stand_ins(true)
		dressed.emit(false)
		return false
	model = scene.instantiate() as Node3D
	if model == null:
		_show_stand_ins(true)
		dressed.emit(false)
		return false
	add_child(model)
	_wear(model)
	if not keep_placement:
		_fit(model)
	if style != null or tint != Color.WHITE or opaque or surface != null or double_sided:
		_convert(model, {})
	if double_sided and style != null:
		_show_insides(model)
	if not casts_shadow:
		_cast_no_shadows(model)
	_show_stand_ins(false)
	dressed.emit(true)
	return true


## Draws the model in [param file] wearing [param pieces] (an outfit made of
## pieces, or null for none), dressing it once for both: a character
## changing into an outfit that is a whole model of its own, or out of one.
func dress_as(file: String, pieces: CharacterOutfit) -> void:
	_holding = true
	path = file
	outfit = pieces
	_holding = false
	if is_inside_tree():
		dress()


func _fit(node: Node3D) -> void:
	var box: AABB = _bounds(node, Transform3D.IDENTITY)
	if box.size == Vector3.ZERO:
		return
	var factor: Vector3 = Vector3.ONE
	if fit_size != Vector3.ZERO:
		factor = fit_size / box.size
		if not stretch:
			var even: float = minf(factor.x, minf(factor.y, factor.z))
			factor = Vector3(even, even, even)
	node.scale = factor
	# Sit it on the origin, centred across.
	var bottom_centre: Vector3 = box.position + Vector3(box.size.x / 2.0, 0.0, box.size.z / 2.0)
	node.position = -bottom_centre * factor


# The bounding box of every mesh under [param node], in [param node]'s parent
# space before scaling.
func _bounds(node: Node, transform_so_far: Transform3D) -> AABB:
	var here: Transform3D = transform_so_far
	if node is Node3D and node != model:
		here = transform_so_far * (node as Node3D).transform
	var box: AABB = AABB()
	var found: bool = false
	var mesh_node: MeshInstance3D = node as MeshInstance3D
	if mesh_node != null and mesh_node.mesh != null:
		box = here * mesh_node.mesh.get_aabb()
		found = true
	for child: Node in node.get_children():
		var inner: AABB = _bounds(child, here)
		if inner.size == Vector3.ZERO:
			continue
		box = inner if not found else box.merge(inner)
		found = true
	return box


# Reuses the converted material across surfaces that share the same source.
func _convert(node: Node, made: Dictionary[Array, Material]) -> void:
	var mesh_node: MeshInstance3D = node as MeshInstance3D
	var override: BaseMaterial3D = null
	if mesh_node != null:
		override = mesh_node.material_override as BaseMaterial3D
	if override != null:
		# One material over the whole mesh: convert that instead.
		var head: Vector2i = _face_of(mesh_node, override)
		var whole: Material = made.get([override, head], null)
		if whole == null:
			whole = _material_for(override, head)
			made[[override, head]] = whole
		mesh_node.material_override = whole
	elif mesh_node != null and mesh_node.mesh != null:
		for index: int in mesh_node.mesh.get_surface_count():
			var source: BaseMaterial3D = \
					mesh_node.mesh.surface_get_material(index) as BaseMaterial3D
			if source == null:
				continue
			# One of our own props has its painted coat on already (PaintedModel).
			if style == null and mesh_node.get_surface_override_material(index) is ShaderMaterial:
				continue
			var head: Vector2i = _face_of(mesh_node, source)
			# A finely skinned surface has a picture of its own vertices, so its
			# material is shared with no other.
			var fine: ArrayMesh = mesh_node.mesh as ArrayMesh
			if style == null or fine == null or not _is_finely_skinned(fine):
				fine = null
			var key: Array = [source, head] if fine == null else [source, head, fine, index]
			var converted: Material = made.get(key, null)
			if converted == null:
				converted = _material_for(source, head)
				made[key] = converted
				if fine != null:
					_give_face_shares(converted as ShaderMaterial, fine, index, head)
			mesh_node.set_surface_override_material(index, converted)
	for child: Node in node.get_children():
		_convert(child, made)


# Tells [param material] which vertices of a finely skinned surface hang off
# the head, as the shader can't read that from its bones.
func _give_face_shares(material: ShaderMaterial, mesh: ArrayMesh, surface_index: int,
		head: Vector2i) -> void:
	material.set_shader_parameter(&"finely_skinned", true)
	if head != Vector2i.ZERO:
		material.set_shader_parameter(&"face_shares",
				ImageTexture.create_from_image(face_shares(mesh, surface_index, head)))


## How much of each vertex of [param mesh]'s surface [param surface_index]
## hangs off the bones in [param head] (see [method face_bones]), as a picture
## the character shader reads: one texel a vertex, in rows of
## [constant SHARES_ACROSS].
static func face_shares(mesh: ArrayMesh, surface_index: int, head: Vector2i) -> Image:
	var arrays: Array = mesh.surface_get_arrays(surface_index)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	@warning_ignore("integer_division")
	var each: int = bones.size() / points.size()
	# Back to unsigned, as GDScript won't shift a negative number.
	var halves: Array[int] = [head.x & 0xFFFFFFFF, head.y & 0xFFFFFFFF]
	var rows: int = ceili(float(points.size()) / SHARES_ACROSS)
	var texels: PackedByteArray = []
	texels.resize(SHARES_ACROSS * rows)
	for point: int in points.size():
		var share: float = 0.0
		for slot: int in range(point * each, (point + 1) * each):
			var bind: int = bones[slot]
			if bind < 64 and (halves[bind >> 5] >> (bind & 31)) & 1 == 1:
				share += weights[slot]
		texels[point] = roundi(clampf(share, 0.0, 1.0) * 255.0)
	return Image.create_from_data(SHARES_ACROSS, rows, false, Image.FORMAT_R8, texels)


# The material a surface painted with [param source] is drawn with, on a mesh
# whose head and neck bones are [param head] (see [method face_bones]).
func _material_for(source: BaseMaterial3D, head: Vector2i) -> Material:
	if surface != null and style == null:
		var drawn: ShaderMaterial = surface.duplicate() as ShaderMaterial
		drawn.set_shader_parameter(&"albedo_texture", source.albedo_texture)
		drawn.set_shader_parameter(&"tint", source.albedo_color * tint)
		return drawn
	var base: BaseMaterial3D = source
	if tint != Color.WHITE or opaque or double_sided:
		base = source.duplicate() as BaseMaterial3D
		base.albedo_color *= tint
		if opaque:
			base.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		if double_sided:
			base.cull_mode = BaseMaterial3D.CULL_DISABLED
	if style == null:
		return base
	var material: ShaderMaterial = style.make_material(base)
	material.set_shader_parameter(&"face_bones", head)
	if recolour != null:
		recolour.apply(material)
	_styled.append(material)
	return material


# The face bones for a surface of [param mesh_node] painted with [param source]:
# none without a style, and none for hair that is a mesh or material of its own,
# which keeps the body's strokes.
func _face_of(mesh_node: MeshInstance3D, source: BaseMaterial3D) -> Vector2i:
	if style == null or source.resource_name.containsn("hair"):
		return Vector2i.ZERO
	return face_bones(mesh_node)


## Which of [param mesh_node]'s first 64 skin bones are the head, the neck or
## hang off the head, as the two bitmasks the character shader reads to keep
## faces free of brush strokes. Zero for a mesh with no skin or no head, and
## for one that is named as hair.
static func face_bones(mesh_node: MeshInstance3D) -> Vector2i:
	if mesh_node == null or mesh_node.skin == null \
			or String(mesh_node.name).containsn("hair"):
		return Vector2i.ZERO
	var skeleton: Skeleton3D = mesh_node.get_node_or_null(mesh_node.skeleton) as Skeleton3D
	if skeleton == null:
		return Vector2i.ZERO
	var halves: Array[int] = [0, 0]
	var skin: Skin = mesh_node.skin
	for bind: int in mini(skin.get_bind_count(), 64):
		var bone: int = skin.get_bind_bone(bind)
		var named: String = String(skin.get_bind_name(bind))
		if not named.is_empty():
			bone = skeleton.find_bone(named)
		if bone >= 0 and _is_face_bone(skeleton, bone):
			halves[bind >> 5] |= 1 << (bind & 31)
	# Each half as the signed 32 bits a Vector2i holds.
	return Vector2i(_signed(halves[0]), _signed(halves[1]))


static func _is_face_bone(skeleton: Skeleton3D, bone: int) -> bool:
	if skeleton.get_bone_name(bone).to_lower() == "neck":
		return true
	while bone >= 0:
		if skeleton.get_bone_name(bone).to_lower() == "head":
			return true
		bone = skeleton.get_bone_parent(bone)
	return false


static func _signed(half: int) -> int:
	return half - 0x100000000 if half >= 0x80000000 else half


# Puts each piece of the [member outfit] on the model's skeleton: the piece's
# skinned meshes move onto it, so its bones (matched by name) move them.
func _wear(node: Node3D) -> void:
	if outfit == null:
		return
	var found: Array[Node] = node.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	var skeleton: Skeleton3D = found[0] as Skeleton3D
	var pieces: Dictionary[StringName, String] = outfit.pieces()
	for slot: StringName in pieces:
		var piece_path: String = pieces[slot]
		if not ResourceLoader.exists(piece_path):
			continue
		var scene: PackedScene = load(piece_path) as PackedScene
		if scene == null:
			continue
		var piece: Node = scene.instantiate()
		var part: int = 0
		for mesh: Node in piece.find_children("*", "MeshInstance3D", true, false):
			var skinned: MeshInstance3D = mesh as MeshInstance3D
			if skinned.skin == null:
				continue
			skinned.get_parent().remove_child(skinned)
			skinned.owner = null
			skinned.name = "Outfit_%s_%d" % [slot, part]
			part += 1
			skeleton.add_child(skinned)
			skinned.skeleton = NodePath("..")
			# No outline on clothes: the outline round a garment's lining
			# shows through the cloth as dark patches.
			skinned.set_instance_shader_parameter(&"outline_amount", 0.0)
			# Its back faces, seen through a sleeve or a hem, are its inside.
			skinned.set_instance_shader_parameter(&"cloth", 1.0)
		piece.free()
	# With none of it there to wear (art not fetched yet), the body stays whole.
	if not skeleton.find_children("Outfit_*", "MeshInstance3D", false, false).is_empty():
		_hide_under_outfit(skeleton)


# Tells each of the body's own meshes (not the pieces) which of its skin's
# bones are under clothing, as a bitmask the shaders read per mesh, and
# whether its loose hair is tucked in ([constant TUCKED_HAIR_BIT]).
func _hide_under_outfit(skeleton: Skeleton3D) -> void:
	var hidden: PackedStringArray = outfit.hidden_bones()
	for child: Node in skeleton.get_children():
		var body: MeshInstance3D = child as MeshInstance3D
		if body == null or body.skin == null or String(body.name).begins_with("Outfit_"):
			continue
		var mask: int = 0
		if outfit.tucks_hair:
			mask |= 1 << TUCKED_HAIR_BIT
		for bind: int in mini(body.skin.get_bind_count(), TUCKED_HAIR_BIT):
			var bone: String = String(body.skin.get_bind_name(bind))
			if bone.is_empty():
				bone = skeleton.get_bone_name(body.skin.get_bind_bone(bind))
			if hidden.has(bone):
				mask |= 1 << bind
		body.set_instance_shader_parameter(&"hidden_bones", mask)
		if outfit.sleeve_end > 0.0:
			body.set_instance_shader_parameter(&"sleeve_end", outfit.sleeve_end)
		var drawn: ArrayMesh = body.mesh as ArrayMesh
		if drawn != null and (_is_finely_skinned(drawn) or outfit.covered_box.has_volume()):
			body.mesh = without_covered(drawn, mask, outfit.covered_box)


# Whether a mesh follows up to eight bones a point (a sculpted body), where
# the shaders are only told of four, and hide nothing on it.
static func _is_finely_skinned(mesh: ArrayMesh) -> bool:
	return mesh.get_surface_count() > 0 \
			and mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS != 0


## A copy of [param mesh] without the triangles that hang mostly off the bones
## in [param mask] (one bit per bone of its skin) or lie inside [param box]:
## the shaders' hiding, for a body they can't do it on.
static func without_covered(mesh: ArrayMesh, mask: int, box: AABB = AABB()) -> ArrayMesh:
	var trimmed: ArrayMesh = ArrayMesh.new()
	trimmed.blend_shape_mode = mesh.blend_shape_mode
	for shape: int in mesh.get_blend_shape_count():
		trimmed.add_blend_shape(mesh.get_blend_shape_name(shape))
	for index: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(index)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var each: int = bones.size() / points.size()
		var covered: PackedByteArray = []
		covered.resize(points.size())
		for point: int in points.size():
			var share: float = 0.0
			for slot: int in range(point * each, (point + 1) * each):
				if (mask >> bones[slot]) & 1 == 1:
					share += weights[slot]
			var boxed: bool = box.has_volume() and box.has_point(points[point])
			covered[point] = 1 if share > 0.5 or boxed else 0
		var kept: PackedInt32Array = []
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for corner: int in range(0, corners.size(), 3):
			if covered[corners[corner]] + covered[corners[corner + 1]] \
					+ covered[corners[corner + 2]] < 3:
				kept.append_array(corners.slice(corner, corner + 3))
		# A surface can't be empty: one all under the clothes keeps one point.
		arrays[Mesh.ARRAY_INDEX] = kept if not kept.is_empty() \
				else PackedInt32Array([0, 0, 0])
		trimmed.add_surface_from_arrays(mesh.surface_get_primitive_type(index), arrays,
				mesh.surface_get_blend_shape_arrays(index), {},
				mesh.surface_get_format(index) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		trimmed.surface_set_name(index, mesh.surface_get_name(index))
		trimmed.surface_set_material(index, mesh.surface_get_material(index))
	return trimmed


## Starts reading [param file] on another thread, and says whether showing it
## now would be quick: ask again each frame until it is. Reading a model freezes
## the game for up to a tenth of a second the first time, so something that turns
## up while you play waits for this first. A file that isn't there, or can't be
## read, is always ready: the greybox shows.
static func fetch(file: String) -> bool:
	if Engine.is_editor_hint() or reads_at_once or Seeding.is_on() \
			or _loaded.has(file) or _broken.has(file):
		return true
	if not _fetching.has(file):
		if file.is_empty() or not ResourceLoader.exists(file) or ResourceLoader.has_cached(file) \
				or ResourceLoader.load_threaded_request(file, "PackedScene") != OK:
			return true
		_fetching[file] = true
		return false
	if ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return false
	_load_model(file)
	return true


## Waits for every file still being read. Whoever calls [method fetch] while you
## play sees that this runs as the scene goes, so none is left half read as the
## game closes.
static func finish_fetching() -> void:
	for file: String in _fetching.duplicate():
		_load_model(file)


## [param file] loaded, from [member _loaded] if it was loaded before. One that's
## being read on another thread is waited for, and taken from there. In the
## editor it's always loaded afresh, so a model imported again shows at once.
static func _load_model(file: String) -> PackedScene:
	if not Engine.is_editor_hint() and _loaded.has(file):
		return _loaded[file]
	var scene: PackedScene = null
	if _fetching.erase(file):
		scene = ResourceLoader.load_threaded_get(file) as PackedScene
	else:
		scene = load(file) as PackedScene
	if Engine.is_editor_hint():
		return scene
	if scene != null:
		_loaded[file] = scene
	else:
		_broken[file] = true
	return scene


# The outfit changed: dress the model again in it.
func _redress() -> void:
	if is_inside_tree() and not _holding:
		dress()


# The style's settings changed: show them on the model straight away.
func _restyle() -> void:
	if style == null:
		return
	for material: ShaderMaterial in _styled:
		style.apply(material)
		if recolour != null:
			recolour.apply(material)
		else:
			ClothRecolour.clear(material)


func _cast_no_shadows(node: Node) -> void:
	var shape: GeometryInstance3D = node as GeometryInstance3D
	if shape != null:
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_cast_no_shadows(child)


# Marks every mesh in [param node] as cloth for the stylised shader, so its
# back faces are drawn as an inside rather than thrown away (see
# [member double_sided]).
func _show_insides(node: Node) -> void:
	for found: Node in node.find_children("*", "MeshInstance3D", true, false):
		(found as MeshInstance3D).set_instance_shader_parameter(&"cloth", 1.0)


# Shows or hides the greybox. In the editor this is done on the renderer
# only, so hiding never gets saved into the scene.
func _show_stand_ins(show_them: bool) -> void:
	for stand_in: VisualInstance3D in stand_ins:
		if stand_in == null:
			continue
		if Engine.is_editor_hint():
			RenderingServer.instance_set_visible(stand_in.get_instance(), show_them)
		else:
			stand_in.visible = show_them
