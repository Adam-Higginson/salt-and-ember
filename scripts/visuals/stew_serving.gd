extends Node3D
## A bowl and the spoonful carried away from it. Posed by the diner's hand.
const Shapes = preload("res://scripts/visuals/stew_mesh.gd")
const PAINT: Shader = preload("res://scripts/visuals/stew.gdshader")
var _food: Node3D = Node3D.new()
var _scoop: Node3D = Node3D.new()
var _handle: MeshInstance3D = MeshInstance3D.new()
var _drop: MeshInstance3D
var _bite: MeshInstance3D

var _stock: ShaderMaterial
var _pieces: ShaderMaterial
var _steam: MeshInstance3D


class Dishes:
	var clay: Mesh
	var solids: Mesh
	var shadows: Texture2D


## An empty bowl of the same pottery, for ladling into.
static func empty_bowl() -> Node3D:
	var bowl: Node3D = Node3D.new()
	var clay: Shapes = Shapes.new()
	clay.pottery()
	clay.finish(bowl, _paint(&"porcelain"))
	return bowl


## The stew in a pot [param radius] across the middle: broth, and what floats in it.
static func potful(radius: float) -> Node3D:
	var pot: Node3D = Node3D.new()
	var solids: Shapes = Shapes.new()
	solids.garnish()
	var garnish: MeshInstance3D = solids.finish(pot, _paint(&"floating"))
	garnish.name = "Garnish"
	garnish.scale = Vector3(radius / 0.107, 1.0, radius / 0.107)
	var broth: ShaderMaterial = _paint(&"broth")
	broth.set_shader_parameter(&"contacts", ImageTexture.create_from_image(solids.contacts))
	broth.set_shader_parameter(&"radius", radius)
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.002
	disc.material = broth
	var liquid: MeshInstance3D = MeshInstance3D.new()
	liquid.mesh = disc
	pot.add_child(liquid)
	return pot


## Wisps of steam [param size] metres wide and high, standing on their own middle.
static func wisps(size: Vector2, offset: float = 0.0) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	var vapour: ShaderMaterial = ShaderMaterial.new()
	vapour.shader = preload("res://scripts/visuals/stew_steam.gdshader")
	vapour.set_shader_parameter(&"offset", offset)
	quad.material = vapour
	var steam: MeshInstance3D = MeshInstance3D.new()
	steam.mesh = quad
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return steam


static func _paint(kind: StringName) -> ShaderMaterial:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = PAINT
	if kind != &"":
		paint.set_shader_parameter(kind, true)
	return paint


func set_table(seat: int, shared: Dishes) -> void:
	# Share the detailed meshes across place settings, but move the food independently.
	if shared.clay == null:
		var clay: Shapes = Shapes.new()
		clay.pottery()
		shared.clay = clay.finish(self, _paint(&"porcelain")).mesh
	else:
		var bowl: MeshInstance3D = MeshInstance3D.new()
		bowl.mesh = shared.clay
		add_child(bowl)
	add_child(_food)
	_stock = _paint(&"broth")
	var liquid: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 0.109
	disc.bottom_radius = 0.107
	disc.height = 0.002
	disc.material = _stock
	liquid.mesh = disc
	liquid.position.y = -0.001
	_food.add_child(liquid)
	_pieces = _paint(&"floating")
	if shared.solids == null:
		var solids: Shapes = Shapes.new()
		solids.garnish()
		shared.shadows = ImageTexture.create_from_image(solids.contacts)
		shared.solids = solids.finish(_food, _pieces).mesh
	else:
		var garnish: MeshInstance3D = MeshInstance3D.new()
		garnish.mesh = shared.solids
		garnish.material_override = _pieces
		_food.add_child(garnish)
	_stock.set_shader_parameter(&"contacts", shared.shadows)
	_food.rotation.y = seat * 2.1

	_steam = wisps(Vector2(0.24, 0.21), float(seat) * 4.1)
	_steam.position.y = 0.105
	_food.add_child(_steam)

	add_child(_scoop)
	var wood: Shapes = Shapes.new()
	wood.spoon()
	wood.finish(_scoop, _paint(&""))
	var bite: Shapes = Shapes.new()
	bite.piece(Vector3(0, 0, 0), Vector3(23, 3, 16), Color("e28426"), 0, 0, 0.96)
	bite.fish(Vector3(-4, 5, 0), 0.3, 0.62)
	bite.thyme(Vector3(-4, 11, 0), -0.5, 0.56)
	bite.piece(Vector3(11, 4, 4), Vector3(5, 4, 5), Color("ff8028"), 0.3)
	_bite = bite.finish(_scoop, _paint(&""))
	var drip: Shapes = Shapes.new()
	drip.piece(Vector3.ZERO, Vector3(2.6, 4.7, 2.6), Color("ee9726"), 0, 0, 1.0)
	_drop = drip.finish(self, _paint(&""))
	_drop.hide()
	var shaft: CylinderMesh = CylinderMesh.new()
	shaft.top_radius = 0.0065
	shaft.bottom_radius = 0.005
	shaft.height = 1.0
	shaft.material = _paint(&"wood")
	_handle.mesh = shaft
	add_child(_handle)
	_food.position.y = level(0.0)
	_scoop.hide()
	_handle.hide()


func level(seconds: float) -> float:
	return lerpf(0.078, 0.034, smoothstep(3.0, 112.0, seconds))


func pose(tip: Vector3, palm: Vector3, seconds: float, phase: float) -> void:
	var height: float = level(seconds)
	_food.position.y = height
	var fill: float = (height - 0.034) / 0.044
	# Meet the curved inner wall as the level drops.
	var width: float = lerpf(0.81, 1.0, fill) + 0.12 * fill * (1.0 - fill)
	_food.scale = Vector3(width, 1.0, width)
	_steam.transparency = 0.17 + 0.66 * smoothstep(0.0, 100.0, seconds)
	var contact: Vector3 = _food.to_local(tip)
	# A bead collects under the scoop, then falls independently into the bowl.
	var fall: float = maxf(0, phase - 1.05)
	_drop.position = Vector3(-0.018, height + 0.039 - 4.9 * fall * fall, -0.014)
	_drop.visible = phase >= 1.05 and _drop.position.y >= height - 0.004
	_pieces.set_shader_parameter(&"fill", fill)
	var dip: float = 1.0 - smoothstep(0.0, 0.052, contact.y)
	_stock.set_shader_parameter(&"splash", phase - 1.14)
	for mat: ShaderMaterial in [_stock, _pieces]:
		mat.set_shader_parameter(&"dip", dip)
		mat.set_shader_parameter(&"spoon", Vector2(contact.x, contact.z))
	align_spoon(tip, palm)
	_bite.visible = phase < 1.94 or phase > 4.15
	var remaining: float = 1.0 - smoothstep(1.68, 1.94, phase) if phase < 2.0 else 1.0
	_bite.scale = Vector3.ONE * maxf(0.001, remaining)


## Update again after the skeleton settles so the handle follows the current frame.
func align_spoon(tip: Vector3, palm: Vector3) -> void:
	_scoop.show()
	_handle.show()
	_scoop.global_position = tip
	var direction: Vector3 = to_local(palm) - to_local(tip)
	_scoop.rotation.y = atan2(-direction.z, direction.x)
	var heel: Vector3 = _scoop.to_global(Vector3(0.021, 0, 0))
	var dir: Vector3 = heel.direction_to(palm)
	var length: float = heel.distance_to(palm) + 0.036
	var shaft: Basis = Basis(Quaternion(Vector3.UP, dir)).scaled_local(Vector3(1, length, 1))
	_handle.global_transform = Transform3D(shaft, heel + dir * length * 0.5)
