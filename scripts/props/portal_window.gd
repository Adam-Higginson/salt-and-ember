class_name PortalWindow
extends MeshInstance3D
## A window in a room built out of sight that shows the real outside: what you would see
## through the matching window of the house on the island. A second camera stands where
## your eye would be if the room were really inside that house, and this pane shows its
## picture, so the view moves as you do and the evening outside stays live.
##
## Put the pane where the window is (its -Z facing out), and give it Outside: a marker
## on the island at the matching window, facing the same way. The house's own walls,
## listed in House Walls, are left out of the view, or they would block it.

## Drawn on this render layer while a portal looks out of them, and nowhere else.
const HOUSE_LAYER: int = 20

## The matching spot on the island: where this window is on the real house, its -Z out.
@export var outside: Node3D
## The real house's walls and anything else of it the view would otherwise look through.
@export var house_walls: Array[Node3D] = []
## The pane's size in metres.
@export var size: Vector2 = Vector2(1.0, 1.0):
	set(value):
		size = value
		_shape_pane()
## The outside view's resolution, as a share of the screen's.
@export_range(0.25, 1.0) var resolution: float = 0.5

var _viewport: SubViewport
var _camera: Camera3D
var _on_screen: VisibleOnScreenNotifier3D
var _walls_hidden: bool = false


func _ready() -> void:
	_shape_pane()
	if Engine.is_editor_hint():
		return
	_viewport = SubViewport.new()
	_viewport.name = "View"
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.cull_mask = 0xFFFFF & ~(1 << (HOUSE_LAYER - 1))
	_viewport.add_child(_camera)
	_on_screen = VisibleOnScreenNotifier3D.new()
	_on_screen.aabb = AABB(Vector3(-size.x, -size.y, -0.1) * 0.5, Vector3(size.x, size.y, 0.1))
	add_child(_on_screen)
	var pane: ShaderMaterial = ShaderMaterial.new()
	pane.shader = preload("res://assets/placeholder/materials/portal_pane.gdshader")
	pane.set_shader_parameter(&"view", _viewport.get_texture())
	material_override = pane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	if _viewport == null or outside == null:
		return
	var eye: Camera3D = get_viewport().get_camera_3d()
	var looking: bool = eye != null and _on_screen.is_on_screen()
	_viewport.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if looking else SubViewport.UPDATE_DISABLED)
	if not looking:
		return
	# Late, not in _ready: a house drawn from a model file builds its meshes as it loads.
	if not _walls_hidden:
		_walls_hidden = true
		for wall: Node3D in house_walls:
			_hide_from_view(wall)
	var screen: Vector2 = get_viewport().get_visible_rect().size
	_viewport.size = Vector2i(maxi(1, int(screen.x * resolution)), maxi(1, int(screen.y * resolution)))
	_camera.global_transform = view_from(eye.global_transform)
	_camera.fov = eye.fov
	_camera.near = eye.near
	_camera.far = eye.far
	_camera.keep_aspect = eye.keep_aspect


## Where the outside camera stands for an eye at `eye` in the room.
func view_from(eye: Transform3D) -> Transform3D:
	return outside.global_transform * global_transform.affine_inverse() * eye


func _shape_pane() -> void:
	var quad: QuadMesh = mesh as QuadMesh
	if quad == null:
		quad = QuadMesh.new()
		mesh = quad
	quad.size = size
	# The quad faces +Z; the pane is seen from inside, which is +Z of a window facing out.


func _hide_from_view(node: Node) -> void:
	var drawn: VisualInstance3D = node as VisualInstance3D
	# Only on the house layer: a mesh is drawn by any camera that sees one of its layers.
	# Every other camera sees all twenty, so only the portal's misses it.
	if drawn != null:
		drawn.layers = 1 << (HOUSE_LAYER - 1)
	for child: Node in node.get_children():
		_hide_from_view(child)
