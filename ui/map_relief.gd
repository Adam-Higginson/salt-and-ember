class_name MapRelief
extends TextureRect
## A private camera above a terrain mesh. The viewport only redraws while
## the wash spreads or when the player pans, zooms or resizes the window.

signal clouds_parted(amount: float)

# Offshore positions in projected metres. These are decorations only.
const SHIP: Vector2 = Vector2(211, 65)
const BALLOON: Vector2 = Vector2(-20, 128)
const MAIL: GDScript = preload("res://scripts/sea/mail_balloon.gd")
const PAINT: Shader = preload("res://shaders/map_relief.gdshader")
const CAMERA_DISTANCE: float = 310.0
const PIXELS_PER_UNIT: int = 3

var _view: SubViewport = SubViewport.new()
var _camera: Camera3D = Camera3D.new()
var _material: ShaderMaterial = ShaderMaterial.new()


func _init(chart: HomeChart) -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	texture = _view.get_texture()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.far = CAMERA_DISTANCE * 2.0
	_camera.rotation.x = HomeChart.TILT - PI / 2.0
	_view.add_child(_camera)
	_material.shader = PAINT
	_material.set_shader_parameter("relief", ImageTexture.create_from_image(chart.relief))
	_material.set_shader_parameter("wash", ImageTexture.create_from_image(chart.wash))
	_material.set_shader_parameter("trail", ImageTexture.create_from_image(chart.lines))
	_material.set_shader_parameter("old_wash", ImageTexture.create_from_image(chart.previous))
	_material.set_shader_parameter("lift", HomeChart.LIFT)
	_material.set_shader_parameter("bloom", 0.0)
	_build_surface()
	_add_miniatures()


func _ready() -> void:
	var spread: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	spread.tween_method(_spread, 0.0, 1.0, 0.95)


## The centre is in projected map metres. Keep the paper and the ink in
## canvas units so their size and the camera's frame agree at any zoom.
func frame(centre: Vector2, zoom: float, page: Vector2) -> void:
	if page.x <= 0.0 or page.y <= 0.0:
		return
	_view.size = Vector2i(page * PIXELS_PER_UNIT)
	_camera.position = _camera.basis * Vector3(centre.x, -centre.y, CAMERA_DISTANCE)
	_camera.size = page.y / zoom
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _build_surface() -> void:
	var side: int = HomeExploration.SIDE - 1
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE * side
	plane.subdivide_width = side - 1
	plane.subdivide_depth = side - 1
	var island: MeshInstance3D = MeshInstance3D.new()
	island.mesh = plane
	island.position = Vector3(1, 0, 1) * float(side) * 0.5
	# The shader lifts the summit above the plane's original bounding box.
	island.extra_cull_margin = 50.0
	island.material_override = _material
	_view.add_child(island)


func _add_miniatures() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.55
	_view.add_child(sun)
	# Tip the miniatures toward the reader to show the sails and basket.
	var berth: Node3D = Node3D.new()
	berth.position = Vector3(SHIP.x, 0, SHIP.y / cos(HomeChart.TILT))
	berth.rotation_degrees.x = -25
	_view.add_child(berth)
	var ship: FarShip = FarShip.new()
	ship.process_mode = Node.PROCESS_MODE_DISABLED
	ship.heading_degrees = 121
	ship.sail_glow = 0.63
	ship.masts = 2
	ship.hull_length = 19
	ship.sail_color = Color("ffecbb")
	ship.flag_color = Color("c63f2c")
	berth.add_child(ship)
	var balloon: Node3D = MAIL.new()
	balloon.process_mode = Node.PROCESS_MODE_DISABLED
	balloon.position = Vector3(BALLOON.x, 16, BALLOON.y / cos(HomeChart.TILT))
	balloon.rotation_degrees.x = -30
	balloon.scale = Vector3.ONE * 0.88
	_view.add_child(balloon)


func _spread(amount: float) -> void:
	clouds_parted.emit(amount)
	_material.set_shader_parameter("bloom", amount)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
