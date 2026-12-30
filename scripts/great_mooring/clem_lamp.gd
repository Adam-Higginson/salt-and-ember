extends Node3D
## The lantern on Clem's belt. It is how you tell where they are in the dark, so it burns
## brighter while the two of you are apart. It hangs from the hip, and swings as they run.

const Room = preload("res://scripts/great_mooring/room.gd")
const SIZE: float = 0.4
const APART: float = 2.6
const TOGETHER: float = 0.7
## Off their left hip, in their own metres: left, up from the hips, and forward.
const HIP: Vector3 = Vector3(0.19, -0.13, 0.02)

var _whose: Crewmate
var _light: OmniLight3D = OmniLight3D.new()
var _model: CharacterModel
var _bone: int = -1
var _swing: Vector3 = Vector3.ZERO
var _was: Vector3 = Vector3.INF


## Hangs it on [param whose]. [param builder] knows how to make a lantern.
func hang_on(whose: Crewmate, builder: Room) -> void:
	_whose = whose
	top_level = true
	if builder.lantern_view(self, SIZE) == null:
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.1, 0.16, 0.1)
		var glow: StandardMaterial3D = StandardMaterial3D.new()
		glow.emission_enabled = true
		glow.emission = Color("ffb75c")
		box.material = glow
		var view: MeshInstance3D = MeshInstance3D.new()
		view.mesh = box
		add_child(view)
	_light.light_color = Color("ffb566")
	_light.omni_range = 5.5
	_light.light_energy = TOGETHER
	_light.position = Vector3(0, 0.1, 0)
	add_child(_light)


## Call each tick: [param apart] is whether they are away from the player.
func burn(delta: float, apart: bool) -> void:
	visible = _whose.is_visible_in_tree()
	_light.light_energy = move_toward(_light.light_energy, APART if apart else TOGETHER, delta * 1.5)


## Whether the lantern itself is seen. Its light stays, so the floor doesn't blink.
func show_case(shown: bool) -> void:
	for part: Node in get_children():
		if part is Node3D and part != _light:
			(part as Node3D).visible = shown


func _process(delta: float) -> void:
	if not is_instance_valid(_whose):
		return
	var hips: Vector3 = _hips()
	var facing: Basis = _facing()
	var at: Vector3 = hips + facing * HIP
	if _was == Vector3.INF or _was.distance_to(at) > 1.0:
		_was = at
		_swing = Vector3.ZERO
	# It trails behind the hip that carries it.
	var pace: Vector3 = (at - _was) / maxf(delta, 0.001)
	_was = at
	_swing = _swing.lerp((-pace * 0.09).limit_length(0.45), 1.0 - exp(-7.0 * delta))
	var hung: Vector3 = (Vector3.UP - _swing.slide(Vector3.UP)).normalized()
	global_transform = Transform3D(Basis(Quaternion(Vector3.UP, hung)) * facing, at)


func _facing() -> Basis:
	var ahead: Vector3 = _whose.global_basis.z
	if _model:
		ahead = _model.global_basis.z
	ahead = ahead.slide(Vector3.UP).normalized()
	return Basis(Vector3.UP.cross(ahead), Vector3.UP, ahead)


func _hips() -> Vector3:
	if _model == null or not is_instance_valid(_model) or _model.skeleton == null:
		_model = (_whose.get_node(^"Animator") as CrewAnimator).character
		_bone = -1
	if _model and _model.skeleton:
		if _bone < 0:
			_bone = _model.skeleton.find_bone("Hips")
		if _bone >= 0:
			return _model.skeleton.global_transform * _model.skeleton.get_bone_global_pose(_bone).origin
	return _whose.global_position + Vector3.UP * 0.75
