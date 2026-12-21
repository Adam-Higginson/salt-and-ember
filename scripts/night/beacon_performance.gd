extends Node3D
## The steam, low scraps running ahead of the bank, and the twins on the step.

const WISPS: Shader = preload("res://shaders/beacon_wisps.gdshader")

var _clem: CharacterModel
var _hero: CharacterModel
var _twin: Crewmate
var _player: Player3D
var _animator: CrewAnimator
var _sleeve: Marker3D
var _shade: ColorRect
var _separate: bool = false
var _elbow: int = -1
var _arm: ArmReach
var _old_pole: Vector3
var _fill: OmniLight3D
var _faces: Array[FacePerformer] = []


func setup(twin: Crewmate, player: Player3D, beacon: Node3D) -> void:
	_twin = twin
	_player = player
	_animator = twin.get_node(^"Animator") as CrewAnimator
	_clem = _animator.character
	_hero = player.get_node(^"Model/Character") as CharacterModel
	for body: CharacterModel in [_clem, _hero]:
		var face: FacePerformer = body.get_node_or_null(^"Face") as FacePerformer
		if face != null:
			_faces.append(face)
			face.set_mood(&"worried", 0.8, 0.35)
			face.gaze_at(beacon, 0.23)
	var screen: CanvasLayer = CanvasLayer.new()
	add_child(screen)
	_shade = ColorRect.new()
	screen.add_child(_shade)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.004, 0.006, 0.022, 0.12)
	_fill = OmniLight3D.new()
	_fill.light_color = Color("97b7ff")
	_fill.light_energy = 0.52
	_fill.omni_range = 3.7
	_fill.light_volumetric_fog_energy = 0.0
	add_child(_fill)
	_fill.global_position = _player.global_position + Vector3(-1.1, 1.82, -1.28)
	set_process(false)


func steam(brazier: Node3D) -> void:
	# Smoke rises across the whole bowl, with a lower layer spilling over the lip.
	for i: int in 2:
		var veil: MeshInstance3D = _wisp(Vector2(3.85, 2.9 - i * 0.8), i * 7.3, true)
		veil.reparent(brazier, false)
		veil.position = Vector3(0.28 + i * 0.32, 1.54 - i * 0.46, i * 0.76)
		veil.rotation.y = 0.44
		var fade: Tween = create_tween()
		fade.tween_property(veil, "transparency", 1.0, 4.8).set_delay(1.1)
		fade.tween_callback(veil.queue_free)


func advance(origin: Vector3) -> void:
	# Separate depths and speeds break up the straight edge near the water.
	for i: int in 6:
		var wisp: MeshInstance3D = _wisp(Vector2(38 + i * 5, 5 + i % 3 * 2), i * 13.7)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		wisp.global_position = origin + Vector3(side * (9 + i * 4), 1.5, -44 + 5 * i)
		wisp.transparency = 1.0
		var run: Tween = create_tween().set_parallel().set_speed_scale(0.7)
		run.tween_property(wisp, "transparency", 0.15, 1.4)
		var end: Vector3 = origin + Vector3(-side * 12, 2, 48 - i * 3)
		run.tween_property(wisp, "global_position", end, 7.8 - i * 0.28)
		run.tween_property(wisp, "transparency", 1.0, 1.2).set_delay(5.6)
		run.chain().tween_callback(wisp.queue_free)


func _wisp(size: Vector2, phase: float, steam_only: bool = false) -> MeshInstance3D:
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var plane: QuadMesh = QuadMesh.new()
	plane.size = size
	sheet.mesh = plane
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = WISPS
	material.render_priority = 2
	material.set_shader_parameter(&"steam", steam_only)
	material.set_shader_parameter(&"seed", phase)
	sheet.material_override = material
	add_child(sheet)
	return sheet


func recoil() -> void:
	# The walking capsules are wider than their shoulders. Let her get
	# close enough to hold his sleeve without pushing him off the step.
	if not _player.get_collision_exceptions().has(_twin):
		_player.add_collision_exception_with(_twin)
		_separate = true
	for face: FacePerformer in _faces:
		face.set_mood(&"surprised", 0.74, 0.16)
	_clem.watch = _player
	_clem.turn_head(0.55, 0.4)
	_twin.face_towards(_player.global_position + Vector3.FORWARD * 0.5)
	_animator.direct(_clem.walk_animation, &"loop")
	var retreat: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	var beside: Vector3 = _player.global_position + Vector3(-0.47, 0, 0.06)
	retreat.tween_property(_twin, "global_position", beside, 0.58)
	retreat.tween_callback(_animator.release_pose)
	retreat.tween_callback(_grasp)


func _grasp() -> void:
	_sleeve = Marker3D.new()
	add_child(_sleeve)
	_sleeve.global_position = _player.global_position + Vector3(-0.17, 0.88, 0.0)
	var rig: Skeleton3D = _hero.skeleton
	if rig != null:
		var nearest: float = INF
		for joint: String in ["lowerarm_l", "lowerarm_r"]:
			var bone: int = rig.find_bone(_hero.bone_name(joint))
			if bone < 0:
				continue
			var at: Vector3 = rig.to_global(rig.get_bone_global_pose(bone).origin)
			var gap: float = at.distance_squared_to(_twin.global_position)
			if gap < nearest:
				nearest = gap
				_elbow = bone
	if _clem.skeleton != null:
		_arm = _clem.skeleton.get_node_or_null(^"ArmReach") as ArmReach
		if _arm != null:
			_old_pole = _arm.elbow_pole
			_arm.elbow_pole = Vector3(0, -1, -0.32)
	set_process(true)
	_clem.reach_for = _sleeve
	var catch: Tween = create_tween().set_parallel()
	catch.tween_property(_clem, "reach", 1.0, 0.32)
	catch.tween_property(_clem, "hand_grip", 0.7, 0.22).set_delay(0.25)
	_hero.watch = _twin
	_hero.turn_head(0.65, 0.35)
	for face: FacePerformer in _faces:
		face.set_mood(&"worried", 1.0, 0.45)


func _process(_delta: float) -> void:
	if _elbow >= 0:
		var rig: Skeleton3D = _hero.skeleton
		_sleeve.global_position = rig.to_global(rig.get_bone_global_pose(_elbow).origin)


func flash() -> void:
	# Keep the flash off the warm sunset sun and the house behind the twins.
	var pulse: Tween = create_tween()
	pulse.tween_property(_fill, "light_energy", 7.0, 0.08)
	pulse.tween_property(_fill, "light_energy", 1.1, 0.12)
	pulse.tween_property(_fill, "light_energy", 4.8, 0.07)
	pulse.tween_property(_fill, "light_energy", 0.98, 0.55)


func engulf() -> void:
	var fade: Tween = create_tween()
	fade.tween_property(_shade, "color:a", 0.99, 0.43)
	fade.tween_interval(1.38)
	fade.tween_property(_shade, "color:a", 0.17, 2.3)
	fade.parallel().tween_property(_fill, "light_energy", 1.75, 2.1)


func let_go() -> void:
	var drop: Tween = create_tween().set_parallel()
	drop.tween_property(_clem, "reach", 0.0, 0.42)
	drop.tween_property(_clem, "hand_grip", 0.0, 0.12)
	await drop.finished
	set_process(false)
	_clem.reach_for = null
	if _arm != null:
		_arm.elbow_pole = _old_pole
	_sleeve.queue_free()
	if _separate:
		# Back apart under black before restoring normal collision.
		_twin.global_position = _player.global_position + Vector3(-0.75, 0, 0.06)
		_twin.reset_physics_interpolation()
		_player.remove_collision_exception_with(_twin)
		_separate = false


func listen(target: Node3D) -> void:
	for body: CharacterModel in [_clem, _hero]:
		body.watch = target
		body.turn_head(0.9, 0.6)
	for face: FacePerformer in _faces:
		face.gaze_at(target, 0.22)


func exchange_look() -> void:
	_hero.watch = _twin
	_clem.watch = _player
	for face: FacePerformer in _faces:
		if face.get_parent() == _clem:
			face.gaze_at(_player, 0.25)
		else:
			face.gaze_at(_twin, 0.25)


func finish() -> void:
	for face: FacePerformer in _faces:
		face.release()
	for body: CharacterModel in [_clem, _hero]:
		body.watch = null
		body.turn_head(0.0, 0.25)
	var fade: Tween = create_tween().set_parallel()
	fade.tween_property(_fill, "light_energy", 0.0, 0.45)
	fade.tween_property(_shade, "color:a", 0.0, 0.45)
	await fade.finished
	queue_free()
