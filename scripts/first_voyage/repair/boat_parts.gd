extends "res://scripts/first_voyage/bay_joinery.gd"
## All details ride on the same transform as the rowing hull.
const TREAD := "res://assets/third_party/tripo/stair_step/stair_step_light.fbx"
var hull_finish := ShaderMaterial.new()
var oar: Node3D
var board: Node3D
var caulk := Node3D.new()
var fork := Node3D.new()


func build() -> void:
	var boat := get_parent().get_parent() as Node3D
	# Keep the loose gear in the stern so the split shows the flooded hull.
	var can := boat.get_node(^"Gear/OilCan") as Node3D
	can.position = Vector3(0.19, -0.1, 0.91)
	var coil := boat.get_node(^"Gear/RopeCoil") as Node3D
	coil.position = Vector3(-0.21, -0.1, 0.84)
	oar = boat.get_node(^"OarStarboard") as Node3D
	var skin := boat.get_node(^"HullModel") as ThirdPartyModel
	hull_finish.shader = preload("res://shaders/stranded_hull.gdshader")
	for child: Node in skin.find_children("*", "MeshInstance3D", true, false):
		var model := child as MeshInstance3D
		var paint := model.get_active_material(0) as BaseMaterial3D
		if paint != null and paint.albedo_texture:
			hull_finish.set_shader_parameter("timber", paint.albedo_texture)
			hull_finish.set_shader_parameter("stain", paint.albedo_color)
			hull_finish.set_shader_parameter("to_boat", boat.global_transform.affine_inverse() * model.global_transform)
			model.set_surface_override_material(0, hull_finish)
	# Water seeps in at the seam. The original prototype sprays large blue
	# beads out of the hull, across the viewer's sightline.
	var split := get_parent().get_node(^"Split") as Node3D
	split.hide()
	add_child(caulk)
	add_child(fork)
	var plank := art(TREAD, Vector3(0.70, -0.015, -0.56), Vector3(0.27, 0.05, 0.76), 0)
	board = plank
	if plank.model == null:
		board = box(Vector3(0.67, 0.08, -0.56), Vector3(0.27, 0.05, 0.76), oak)
	board.rotation = Vector3(0, 0.2, 1.34)
	var seam := Vector3(0.661, 0.052, 0.72)
	rod(seam - Vector3(0.0, 0, 0.26), seam + Vector3(-0.08, 0, 0.32),
			0.027, colour("ffc968")).reparent(caulk, false)
	var pin := Vector3(0.685, 0.31, -0.06)
	rod(pin - Vector3.UP * 0.16, pin, 0.028, brass)
	for side: int in [-1, 1]:
		var tooth: Node3D = rod(pin, pin + Vector3(0, 0.115, 0.082 * side), 0.024, brass)
		if side > 0:
			tooth.reparent(fork, false)


func refresh(fitted: int) -> void:
	hull_finish.set_shader_parameter("split", (fitted & 1) == 0)
	hull_finish.set_shader_parameter("leak", (fitted & 2) == 0)
	oar.visible = (fitted & 4) != 0
	(oar.get_parent().get_node(^"OarPort") as Node3D).visible = oar.visible
	board.visible = (fitted & 1) != 0
	caulk.visible = (fitted & 2) != 0
	fork.visible = (fitted & 4) != 0
