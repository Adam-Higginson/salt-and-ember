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
const CORNERS: Array[Vector2] = [Vector2.ONE, Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]
const TARGET_BLOCK: int = 128
const PADDING: int = 16

## The matching spot on the island: where this window is on the real house, its -Z out.
@export var outside: Node3D
## The real house's walls and anything else of it the view would otherwise look through.
@export var house_walls: Array[Node3D] = []
## Optional solid floor or wall between storeys. Only a fully covered pane can skip drawing.
@export var blocker: CollisionShape3D
## The pane's size in metres.
@export var size: Vector2 = Vector2(1.0, 1.0):
	set(value):
		size = value
		_shape_pane()
## The glass material samples the live view using the crop supplied by this window.
@export var glass_shader: Shader = preload("res://assets/placeholder/materials/portal_pane.gdshader")
## The outside view's resolution, as a share of the room's.
@export_range(0.25, 1.0) var resolution: float = 1.0

## Zero keeps the view live at any distance.
@export var max_distance: float = 0.0

## Rooms only need the few metres behind the glass. Zero inherits the main camera.
var view_depth: float = 0.0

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
	# Never draw from the default camera before the two sides are paired.
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	# Follow the already moving eye without a second interpolation pass.
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.cull_mask = 0xFFFFF & ~(1 << (HOUSE_LAYER - 1))
	_viewport.add_child(_camera)
	_on_screen = VisibleOnScreenNotifier3D.new()
	_on_screen.aabb = AABB(Vector3(-size.x, -size.y, -0.1) * 0.5, Vector3(size.x, size.y, 0.1))
	add_child(_on_screen)
	var pane: ShaderMaterial = ShaderMaterial.new()
	pane.shader = glass_shader
	pane.set_shader_parameter(&"view", _viewport.get_texture())
	material_override = pane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	if _viewport == null:
		return
	var eye: Camera3D = get_viewport().get_camera_3d()
	var looking: bool = is_instance_valid(outside) and eye != null \
			and is_visible_in_tree() and _on_screen.is_on_screen() \
			and (max_distance <= 0.0 or global_position.distance_to(eye.global_position) < max_distance) \
			and to_local(eye.global_position).z > 0.0 and overlaps_view(eye) \
			and not is_obscured_from(eye.global_position)
	_viewport.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if looking else SubViewport.UPDATE_DISABLED)
	if not looking:
		# A hidden room can otherwise keep a full screen per window after leaving.
		if not is_visible_in_tree() and _viewport.size != Vector2i(2, 2):
			_viewport.size = Vector2i(2, 2)
		return
	# Late, not in _ready: a house drawn from a model file builds its meshes as it loads.
	if not _walls_hidden:
		_walls_hidden = true
		for wall: Node3D in house_walls:
			_hide_from_view(wall)
	var pixels: Vector2i = view_pixels()
	var region: Rect2i = _pane_region(eye, pixels)
	if _viewport.size != region.size:
		_viewport.size = region.size
	_camera.global_transform = view_from(eye.global_transform)
	var uv: Rect2 = Rect2(Vector2(region.position) / Vector2(pixels),
			Vector2(region.size) / Vector2(pixels))
	(material_override as ShaderMaterial).set_shader_parameter(&"crop", Vector4(
			uv.position.x, uv.position.y, uv.size.x, uv.size.y))
	# Offset the near plane so the smaller picture has exactly the original perspective.
	var near_clip: float = pane_near(eye)
	var span: float = 2.0 * near_clip * tan(deg_to_rad(eye.fov) * 0.5)
	var axis: int = pixels.y if eye.keep_aspect == Camera3D.KEEP_HEIGHT else pixels.x
	var step: float = span / axis
	var offset: Vector2 = Vector2(region.position) + Vector2(region.size - pixels) * 0.5
	_camera.set_frustum(region.size.y * step, Vector2(offset.x, -offset.y) * step,
			near_clip, near_clip + view_depth if view_depth > 0.0 else eye.far)


## Has this pane requested a live frame? The door stays shut for its first draw.
func drawing() -> bool:
	return _viewport != null and _viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS


## The camera outside that this pane shows the view of.
func view_camera() -> Camera3D:
	return _camera


## The virtual eye can be inside a neighbouring building when the viewer
## backs into a hallway. Clip up to the closest edge of the window, keeping
## the entire opening visible even when looking across it at an angle.
func pane_near(eye: Camera3D) -> float:
	var pane: Transform3D = eye.global_transform.affine_inverse() * global_transform
	var half_depth: float = (absf(pane.basis.x.z) * size.x + absf(pane.basis.y.z) * size.y) * 0.5
	return maxf(eye.near, -pane.origin.z - half_depth - 0.02)


## The notifier can still see the pane from another camera or the previous frame.
## Reject only if the entire pane lies beyond one plane of the current view.
func overlaps_view(eye: Camera3D) -> bool:
	var half_x: Vector3 = global_basis.x * size.x * 0.5
	var half_y: Vector3 = global_basis.y * size.y * 0.5
	for plane: Plane in eye.get_frustum():
		var reach: float = absf(plane.normal.dot(half_x)) + absf(plane.normal.dot(half_y))
		if plane.distance_to(global_position) > reach:
			return false
	return true


# Round up in blocks so a step forward doesn't allocate a new render target every frame.
func _pane_region(eye: Camera3D, pixels: Vector2i) -> Rect2i:
	var full: Rect2i = Rect2i(Vector2i.ZERO, pixels)
	var low: Vector2 = Vector2.ONE
	var high: Vector2 = Vector2.ZERO
	var canvas: Vector2 = eye.get_viewport().get_visible_rect().size
	for corner: Vector2 in CORNERS:
		var edge: Vector2 = corner * size * 0.5
		var point: Vector3 = to_global(Vector3(edge.x, edge.y, 0))
		if eye.is_position_behind(point):
			return full
		var uv: Vector2 = eye.unproject_position(point) / canvas
		low = low.min(uv)
		high = high.max(uv)
	var start: Vector2 = low.clampf(0.0, 1.0) * Vector2(pixels)
	var end: Vector2 = high.clampf(0.0, 1.0) * Vector2(pixels)
	var padded: Vector2 = end - start + Vector2.ONE * (2 * PADDING)
	var extent: Vector2i = Vector2i((padded / TARGET_BLOCK).ceil()) * TARGET_BLOCK
	extent = extent.min(pixels)
	var origin: Vector2i = Vector2i((start + end - Vector2(extent)) * 0.5)
	return Rect2i(origin.clamp(Vector2i.ZERO, pixels - extent), extent)


## How big the whole view outside is drawn now: as finely as the room (#1019).
## Canvas stretch makes the logical UI rectangle just 480 x 270 even at 1080p.
func view_pixels() -> Vector2i:
	return render_size(get_viewport(), GameSettings.view_scale())


## Size in output pixels, independent of the UI scale, times [param scale].
func render_size(surface: Viewport, scale: float = 1.0) -> Vector2i:
	var window: Window = surface as Window
	var pixels: Vector2i = window.size if window else (surface as SubViewport).size
	return Vector2i(Vector2(pixels) * resolution * scale).maxi(1)


## Where the outside camera stands for an eye at `eye` in the room.
func view_from(eye: Transform3D) -> Transform3D:
	return outside.global_transform * global_transform.affine_inverse() * eye


## A box is convex. If all four sight lines cross it, so does every ray between them.
func is_obscured_from(eye: Vector3) -> bool:
	if not blocker or blocker.disabled:
		return false
	var box: BoxShape3D = blocker.shape as BoxShape3D
	if not box:
		return false
	var bounds: AABB = AABB(-box.size * 0.5, box.size)
	var origin: Vector3 = blocker.to_local(eye)
	var local: Transform3D = blocker.global_transform.affine_inverse() * global_transform
	for corner: Vector2 in CORNERS:
		var edge: Vector2 = corner * size * 0.5
		var end: Vector3 = local * Vector3(edge.x, edge.y, 0)
		if bounds.intersects_segment(origin, end) == null:
			return false
	return true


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
