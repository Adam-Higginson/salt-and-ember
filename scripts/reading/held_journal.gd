extends TextureRect
## First-person reading layer. The island camera supplies the view past the
## reader's hands. The near geometry has its own depth buffer, even at a wall.

const GRIP_X: float = 1.83
const Leaf = preload("res://scripts/reading/journal_leaf.gd")
const Grip = preload("res://scripts/reading/journal_grip.gd")
const PAPER: Shader = preload("res://shaders/journal_paper.gdshader")
const LEATHER: Material = preload("res://assets/placeholder/materials/leather.tres")
## How high the book settles once it has come up into the reader's hands.
const REST_Y: float = 0.055
## How far the reader's eye sits from the spread, held at arm's length.
const EYE_Z: float = 6.5
## How much nearer leaning in brings the writing (#720).
const CLOSER: float = 1.6
## Where a page's middle is across the spread, and how far above or below it
## the close view looks at the top and the foot of the page.
const PAGE_X: float = 0.8
const ROW_Y: float = 0.29
const LEAN_SECONDS: float = 0.32

var _stage: SubViewport
var _book: Node3D
var _rig: CameraRig
var _shot: Marker3D
var _leaves: Array[SubViewport] = []
var _next_leaves: Array[SubViewport] = []
var _paper_faces: Array[ShaderMaterial] = []
var _fold: MeshInstance3D
var _turning: Tween
var _index: int = -1
var _hands: Array[Node3D] = []
var _lift: Tween
var _camera: Camera3D
var _lean: Tween
var _closer: bool = false
## Which page the close view is on (-1 left, 1 right) and whether it looks at
## the top of it (1) or the foot (-1).
var _page: int = -1
var _row: int = 1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage = SubViewport.new()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	get_viewport().size_changed.connect(_fit)
	resized.connect(_fit)
	_fit()
	_stage.transparent_bg = true
	_stage.own_world_3d = true
	_stage.msaa_3d = Viewport.MSAA_2X
	add_child(_stage)
	texture = _stage.get_texture()
	var camera: Camera3D = Camera3D.new()
	_camera = camera
	camera.position.z = EYE_Z
	camera.fov = 22.6
	var environment: Environment = Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("ffe8cc")
	environment.ambient_light_energy = 0.63
	camera.environment = environment
	_stage.add_child(camera)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -32, 0)
	sun.light_energy = 1.04
	_stage.add_child(sun)
	_book = Node3D.new()
	_stage.add_child(_book)
	_book.position.y = REST_Y
	_book.rotation_degrees = Vector3(-9, 0, -1.4)
	for side: int in [-1, 1]:
		_binding(side)
		_leaves.append(_sheet(side))
		_next_leaves.append(_ink(null, 0))
	_fold = _paper(1)
	_fold.visible = false
	_lift = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_lift.tween_property(_book, "position:y", REST_Y, 0.42).from(-2.3)
	_lift.parallel().tween_property(_book, "rotation:x", deg_to_rad(-9.0), 0.42).from(-0.81)


func _fit() -> void:
	var ratio: float = size.x / maxf(1.0, size.y)
	# UI units stay constant at integer stretch factors. Sample in display pixels.
	var pixels: int = get_viewport().get_texture().get_height()
	var height: int = clampi(roundi(pixels * 1.4), 1080, 1800)
	_stage.size = Vector2i(roundi(height * clampf(ratio, 1.52, 2.5)), height)


func present(player: Player3D) -> void:
	for side: int in [-1, 1]:
		var grip: MeshInstance3D = Grip.make(player, side)
		if grip == null:
			_hands.append(_grip(side))
		else:
			var hand: Node3D = Node3D.new()
			hand.position = Vector3(side * GRIP_X, -0.63, 0.0)
			_book.add_child(hand)
			hand.add_child(grip)
			_hands.append(hand)
	_rig = player.camera_rig
	_shot = Marker3D.new()
	player.add_child(_shot)
	_shot.position = Vector3.UP * (PlayerLook.HEIGHT - 0.15)
	_shot.global_basis = Basis.looking_at(player.facing + Vector3.DOWN * 1.24)
	_shot.reset_physics_interpolation()
	_rig.hold_shot(_shot, false, true)


## Whether the reader has leant in close to the writing.
func is_closer() -> bool:
	return _closer


## Which page the close view is on: -1 the left, 1 the right.
func close_page() -> int:
	return _page


## Whether the close view is at the top of its page (1) or the foot (-1).
func close_row() -> int:
	return _row


## Leans in to read [param page] (-1 left, 1 right) from the top, or, with
## [param closer] false, holds the book back at arm's length.
func lean(closer: bool, page: int = -1) -> void:
	_closer = closer
	look(page, 1)


## Moves the close view to the top (1) or foot (-1) of [param page].
func look(page: int, row: int) -> void:
	_page = -1 if page < 0 else 1
	_row = -1 if row < 0 else 1
	var eye: Vector3 = Vector3(0, 0, EYE_Z)
	if _closer:
		eye = Vector3(_page * PAGE_X, REST_Y + _row * ROW_Y, EYE_Z / CLOSER)
	if _lean != null:
		_lean.kill()
	_lean = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_lean.tween_property(_camera, "position", eye, LEAN_SECONDS)


func lower(seconds: float) -> void:
	_release()
	if _closer:
		lean(false)
	_lift.kill()
	_lift = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_lift.tween_property(_book, "position:y", -2.65, seconds)
	_lift.tween_property(_book, "rotation:x", -0.81, seconds)
	_lift.chain().tween_callback(queue_free)


func _exit_tree() -> void:
	_release()


func _release() -> void:
	if not is_instance_valid(_shot):
		return
	if is_instance_valid(_rig) and _rig.held_shot() == _shot:
		_rig.release_shot()
		# The rig still samples this marker as it glides back into third person.
		if is_instance_valid(_shot) and _shot.is_inside_tree():
			var returning: Tween = _shot.create_tween()
			returning.tween_interval(_rig.blend_seconds + 0.1)
			returning.tween_callback(_shot.queue_free)
			_shot = null
			return
	if is_instance_valid(_shot):
		_shot.queue_free()


func show_spread(reading: BookReading) -> void:
	if _turning != null and _turning.is_running():
		_turning.custom_step(1.0)
	var next: int = reading.left_index
	var right: bool = next > _index
	var moving: int = 1 if right else 0
	var back: int = 1 - moving
	var pages: Array[BookPage] = [reading.left_page(), reading.right_page()]
	if _index >= 0:
		# The viewport draws after this frame. Keep the already printed front
		# on the fold while both new pages draw underneath it.
		for i: int in 2:
			_paint(_next_leaves[i], pages[i], next + i + 1)
		_turning = create_tween()
		var material: ShaderMaterial = _fold.material_override as ShaderMaterial
		material.set_shader_parameter("side", 1.0 if right else -1.0)
		material.set_shader_parameter("ink", _leaves[moving].get_texture())
		material.set_shader_parameter("reverse_ink", _next_leaves[back].get_texture())
		_paper_faces[moving].set_shader_parameter("ink", _next_leaves[moving].get_texture())
		_fold.position.z = 0.009
		_fold.visible = true
		material.set_shader_parameter("turn", 0.0)
		_turning.tween_method(_curl, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE)
		_turning.tween_callback(func() -> void:
			# The landing page and the back of the fold must share the same ink.
			_paper_faces[back].set_shader_parameter("ink", _next_leaves[back].get_texture())
			_fold.visible = false
			var previous: Array[SubViewport] = _leaves
			_leaves = _next_leaves
			_next_leaves = previous)
	else:
		for i: int in 2:
			_paint(_leaves[i], pages[i], i + 1)
	_index = next


func _curl(amount: float) -> void:
	var material: ShaderMaterial = _fold.material_override as ShaderMaterial
	material.set_shader_parameter("turn", amount)
	for hand: Node3D in _hands:
		hand.position.x = signf(hand.position.x) * (GRIP_X + 0.08 * sin(amount * PI))


func _ink(page: BookPage, number: int) -> SubViewport:
	var sheet: SubViewport = SubViewport.new()
	sheet.size = Leaf.SIZE
	sheet.disable_3d = true
	add_child(sheet)
	var leaf: Leaf = Leaf.new()
	leaf.size = Vector2(Leaf.SIZE)
	sheet.add_child(leaf)
	_paint(sheet, page, number)
	return sheet


func _paint(sheet: SubViewport, page: BookPage, number: int) -> void:
	var leaf: Leaf = sheet.get_child(0) as Leaf
	if page != null and page.illustration != null:
		sheet.size = Vector2i(page.illustration.get_size())
	else:
		sheet.size = Leaf.SIZE
	leaf.size = sheet.size
	leaf.page = page
	leaf.number = number
	leaf.queue_redraw()
	sheet.render_target_update_mode = SubViewport.UPDATE_ONCE


func _sheet(side: int) -> SubViewport:
	var sheet: SubViewport = _ink(null, 0)
	var paper: MeshInstance3D = _paper(side)
	var material: ShaderMaterial = paper.material_override as ShaderMaterial
	_paper_faces.append(material)
	material.set_shader_parameter("ink", sheet.get_texture())
	return sheet


func _paper(side: int) -> MeshInstance3D:
	var paper: MeshInstance3D = MeshInstance3D.new()
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(1.58, 2.12)
	mesh.subdivide_width = 47
	mesh.subdivide_depth = 6
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = PAPER
	material.set_shader_parameter("side", float(side))
	paper.material_override = material
	paper.mesh = mesh
	paper.extra_cull_margin = 2.0
	_book.add_child(paper)
	return paper


func _binding(side: int) -> void:
	var cover: MeshInstance3D = _box(_book, Vector3(0.84 * side, 0, -0.155),
			Vector3(1.68, 2.29, 0.09), Color("603325"))
	cover.material_override = LEATHER
	for i: int in 9:
		var tint: Color = Color("c8a372") if i % 3 == 0 else Color("eed2a1")
		_box(_book, Vector3(side * (0.8 - i * 0.001), 0, -0.107 + 0.011 * i),
				Vector3(1.6, 2.16 - 0.004 * i, 0.012), tint)
	for end: int in [-1, 1]:
		_box(_book, Vector3(1.61 * side, 1.076 * end, -0.09),
				Vector3(0.14, 0.14, 0.054), Color("bc8740"))
	if side == -1:
		var tail: MeshInstance3D = _box(_book, Vector3(-0.96, -1.045, -0.10),
				Vector3(0.115, 0.51, 0.023), Color("9e3524"))
		tail.rotation.z = -0.13


func _box(root: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	return _piece(root, mesh, at, color)


func _piece(root: Node3D, mesh: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	var piece: MeshInstance3D = MeshInstance3D.new()
	var surface: StandardMaterial3D = StandardMaterial3D.new()
	surface.albedo_color = color
	surface.roughness = 0.85
	mesh.material = surface
	piece.mesh = mesh
	piece.position = at
	root.add_child(piece)
	return piece


# Only the near silhouettes are needed here. The fingers curl behind the
# leather, with the pad of each thumb resting on the outer margin.
func _grip(side: int) -> Node3D:
	var hand: Node3D = Node3D.new()
	hand.position = Vector3(GRIP_X * side, -0.63, 0)
	hand.scale.x = float(side)
	_book.add_child(hand)
	var skin: Color = Color("c58560")
	var cuff: Color = Color("287c7c") if Game.look == PlayerLook.Body.GIRL else Color("a2432d")
	_tube(hand, Vector3(0.45, -1.06, 0.44), Vector3(0.14, -0.32, 0.02), 0.27, 0.21, cuff)
	_tube(hand, Vector3(0.22, -0.52, 0.13), Vector3(0.153, -0.35, 0.03),
			0.245, 0.235, Color("774326"))
	_tube(hand, Vector3(0.174, -0.406, 0.065), Vector3(0.166, -0.38, 0.05),
			0.241, 0.241, Color("cd9554"))
	_tube(hand, Vector3(0.16, -0.39, 0.02), Vector3(0.08, -0.14, -0.04), 0.164, 0.19, skin)
	_oval(hand, Vector3(0.055, -0.025, -0.085), Vector3(0.199, 0.31, 0.21), skin)
	_oval(hand, Vector3(0.094, -0.12, 0.042), Vector3(0.14, 0.208, 0.13), skin)
	for i: int in 4:
		var y: float = 0.225 - i * 0.129
		_oval(hand, Vector3(-0.08, y, -0.26), Vector3(0.228, 0.073, 0.09), skin)
	var thumb: MeshInstance3D = _oval(hand, Vector3(-0.019, 0.062, 0.093),
			Vector3(0.115, 0.285, 0.113), skin)
	thumb.rotation.z = 0.63
	var nail: MeshInstance3D = _oval(hand, Vector3(-0.113, 0.201, 0.186),
			Vector3(0.058, 0.077, 0.016), Color("dca080"))
	nail.rotation.x = -0.27
	nail.rotation.z = 0.63
	return hand


func _oval(root: Node3D, at: Vector3, radii: Vector3, color: Color) -> MeshInstance3D:
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 12
	var part: MeshInstance3D = _piece(root, ball, at, color)
	part.scale = radii
	return part


func _tube(root: Node3D, start: Vector3, end: Vector3, lower: float, upper: float,
		color: Color) -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.bottom_radius = lower
	mesh.top_radius = upper
	mesh.height = start.distance_to(end)
	mesh.radial_segments = 20
	var part: MeshInstance3D = _piece(root, mesh, start.lerp(end, 0.5), color)
	part.quaternion = Quaternion(Vector3.UP, start.direction_to(end))
