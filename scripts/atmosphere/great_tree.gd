@tool
class_name GreatTree
extends StaticBody3D
## One of the great old trees whose boughs close over the shrine clearing (#902). The models are our
## own (tools/props/great_trees.py). A tree reaches towards its +X: turn that over the open ground.

const BARK: Shader = preload("res://shaders/great_bark.gdshader")
const LEAF: Shader = preload("res://shaders/great_leaf.gdshader")
const SPRAY: Texture2D = preload("res://assets/placeholder/greatwood/leaf_spray.png")

## The trees are drawn on a layer of their own, which the clearing's light casts no shadows from:
## it stands among their leaves.
const LAYER: int = 1 << 11

static var _bark: ShaderMaterial
static var _leaf: ShaderMaterial


func _ready() -> void:
	var terrain: Terrain3D = GroundSnap.terrain_in(get_tree())
	if terrain != null and not Engine.is_editor_hint():
		global_position.y = GroundSnap.height_or_sea(terrain, global_position.x, global_position.z)
	if _bark == null:
		_bark = ShaderMaterial.new()
		_bark.shader = BARK
		_leaf = ShaderMaterial.new()
		_leaf.shader = LEAF
		_leaf.set_shader_parameter(&"leaves", SPRAY)
		FoliageFade.track(_leaf)
	for part: Node in find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = part as MeshInstance3D
		var is_leaf: bool = mesh.name.begins_with("Leaves")
		mesh.material_override = _leaf if is_leaf else _bark
		mesh.layers = LAYER
		# Sprays shading each other come out speckled. The clearing's own light carries their shade.
		if is_leaf:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
