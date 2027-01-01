extends "res://scripts/first_voyage/bay_joinery.gd"
## All details ride on the same transform as the rowing hull.
const TREAD := "res://assets/third_party/tripo/stair_step/stair_step_light.fbx"
var hull_finish := ShaderMaterial.new()
var oar: Node3D
var board: Node3D
var caulk := Node3D.new()
var fork := Node3D.new()
var _gear: Node3D
var _hull: VoyageHullRepair


# The seam is painted in boat-local space. A negative time releases the
# cinematic to the repair state, including when the player skips or loads.
func set_seep(seconds: float) -> void:
	_gear.visible = seconds < 0.0
	if seconds < 0.0:
		seconds = 4.0 if _hull.is_discovered() else 0.0
	hull_finish.set_shader_parameter("seep", seconds)


func build(dry_start: bool = false) -> void:
	var boat := get_parent().get_parent() as Node3D
	_hull = get_parent() as VoyageHullRepair
	# The older bailing trial fills the boat to the benches before the player
	# arrives. This version shows the water on the wood itself instead.
	if dry_start:
		for sibling: Node in _hull.get_children():
			if sibling is BoatDiscovery:
				(sibling as BoatDiscovery).hide()
	_gear = boat.get_node(^"Gear") as Node3D
	# Keep the loose gear in the stern, clear of the split.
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
	if skin.model != null:
		return
	var pin := Vector3(0.577, 0.29, -0.041)
	rod(pin - Vector3.UP * 0.16, pin, 0.028, brass)
	for side: int in [-1, 1]:
		var tooth: Node3D = rod(pin, pin + Vector3(0, 0.115, 0.082 * side), 0.024, brass)
		if side > 0:
			tooth.reparent(fork, false)


## Seat the wood against the painted hull. Only play on fitting, never restore.
func seat_plank() -> void:
	var sound := AudioStreamPlayer3D.new()
	add_child(sound)
	sound.position = board.position
	sound.stream = preload("res://assets/audio/reef/wood_step_1.wav")
	sound.pitch_scale = .78
	sound.finished.connect(sound.queue_free)
	var settle := create_tween()
	settle.tween_property(board, "position", board.position, .3).from(
			board.position + Vector3(.18, .08, 0)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	settle.tween_callback(sound.play)


func refresh(fitted: int) -> void:
	hull_finish.set_shader_parameter("split", (fitted & 1) == 0)
	hull_finish.set_shader_parameter("leak", (fitted & 2) == 0)
	oar.visible = (fitted & 4) != 0
	(oar.get_parent().get_node(^"OarPort") as Node3D).visible = oar.visible
	board.visible = (fitted & 1) != 0
	caulk.visible = (fitted & 2) != 0
	fork.visible = (fitted & 4) != 0
	hull_finish.set_shader_parameter("broken_fork", not fork.visible)
	set_seep(-1.0)
