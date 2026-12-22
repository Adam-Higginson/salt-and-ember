extends Node3D
## Looking out of Nell's window with your nose almost on the glass (#834). The
## room is built out of sight, so for a proper look the camera goes to where the
## window really is on the island, with a casement of its own round it.

const WINDOW_RAIN: Shader = preload("res://shaders/window_rain.gdshader")
const BACK: float = 0.33
const PANE: Vector2 = Vector2(1.16, 1.0)

var camera: Camera3D = Camera3D.new()
var _cottage: Node3D
var _frame: Node3D
var _glass: ShaderMaterial = ShaderMaterial.new()


## [param frame] is the window on the island, its -Z facing out.
func begin(frame: Node3D, cottage: Node3D) -> void:
	_cottage = cottage
	_cottage.hide()
	_frame = frame
	_frame.hide()
	add_to_group(Lightning.LIT_GROUP)
	global_transform = frame.global_transform.orthonormalized()
	# Clear of the wall, so its stones are not in the way.
	global_position -= global_basis.z * 0.25
	camera.near = 0.03
	camera.far = 1200.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.position = Vector3(0.24, -0.03, BACK)
	_glass.shader = WINDOW_RAIN
	_glass.set_shader_parameter(&"pane", PANE)
	var wet: QuadMesh = QuadMesh.new()
	wet.size = PANE
	wet.material = _glass
	var pane: MeshInstance3D = MeshInstance3D.new()
	pane.mesh = wet
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	pane.position.z = -0.03
	var oak: StandardMaterial3D = StandardMaterial3D.new()
	oak.albedo_color = Color("2b1a10")
	oak.roughness = 0.9
	_bar(Vector3(-0.03, 0, 0), Vector3(0.045, PANE.y, 0.05), oak)
	_bar(Vector3(0, 0.2, 0), Vector3(PANE.x, 0.04, 0.05), oak)
	for side: float in [-1.0, 1.0]:
		_bar(Vector3(side * 0.62, 0, 0.06), Vector3(0.14, 1.4, 0.2), oak)
		_bar(Vector3(0, side * 0.55, 0.06), Vector3(1.4, 0.13, 0.2), oak)
	set_lightning(0.0)


func set_lightning(brightness: float) -> void:
	_glass.set_shader_parameter(&"brightness", lerpf(0.1, 0.75, brightness))


func finish() -> void:
	_cottage.show()
	_frame.show()
	queue_free()


func _bar(at: Vector3, size: Vector3, coat: Material) -> void:
	var beam: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	box.material = coat
	beam.mesh = box
	beam.position = at
	add_child(beam)
