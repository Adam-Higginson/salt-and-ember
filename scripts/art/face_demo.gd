extends Node3D
## A twin with a living face, to look at and play with (#409): the girl or
## the boy on a plain stage, idling as they do in the game, with a
## [FaceRig]. Needs the art. Run scenes/tools/face_demo.tscn and press the
## keys shown; or, for pictures, run it (not headless) with user arguments:
## [br][code]-- --shots=<folder>[/code] saves every pose from every
## distance, and the untouched original beside it, then quits;
## [br][code]-- --perform[/code] plays the little performance once and
## quits (with Godot's own [code]--write-movie[/code] it becomes a film);
## [br][code]--boy[/code] shows the boy, [code]--view=close|talk|play[/code]
## picks the distance, [code]--original[/code] shows the untouched model.

const GIRL: CharacterParts = preload("res://data/characters/kid_girl.tres")
const BOY: CharacterParts = preload("res://data/characters/kid_boy.tres")
const GIRL_FACE: FaceSpec = preload("res://data/characters/faces/kid_girl.tres")
const BOY_FACE: FaceSpec = preload("res://data/characters/faces/kid_boy.tres")
## The three distances: a close-up, across a conversation, and as far as the
## game's camera sits. Each is how far in front of the face, and the lens.
const VIEWS: Dictionary[String, Vector2] = {
	"close": Vector2(0.62, 30.0),
	"talk": Vector2(1.5, 40.0),
	"play": Vector2(3.0, 60.0),
}
## The poses photographed by --shots: each a name and what's asked of the
## face (an expression's weight, "blink" for how shut, "gaze" for where).
const POSES: Dictionary[String, Dictionary] = {
	"neutral": {},
	"blink_half": {"blink": 0.5},
	"blink_shut": {"blink": 1.0},
	"smile": {"smile": 1.0},
	"worry": {"worry": 1.0},
	"notice": {"notice": 1.0},
	"look_left": {"gaze": Vector2(-1.0, 0.0)},
	"look_right": {"gaze": Vector2(1.0, 0.0)},
	"look_up": {"gaze": Vector2(0.0, -1.0)},
	"look_down": {"gaze": Vector2(0.0, 1.0)},
	"smile_blink_look": {"smile": 1.0, "blink": 0.5, "gaze": Vector2(1.0, 0.0)},
	"worry_look": {"worry": 1.0, "gaze": Vector2(-1.0, 0.3)},
	"smile_worry": {"smile": 0.6, "worry": 0.6},
}
## Where the camera stands for the performance: radians round towards the
## visitor.
const PERFORM_SIDE: float = 0.3
## Frames to wait for a pose to settle before a photograph.
const SETTLE: int = 10

var _kid: CharacterModel = null
var _original: CharacterModel = null
var _face: FaceRig = null
var _spec: FaceSpec = GIRL_FACE
var _camera: Camera3D = null
var _visitor: Node3D = null
var _visitor_head: Node3D = null
var _view: String = "close"
var _side: float = 0.0
var _keys: Label = null
var _performing: bool = false
var _showing_original: bool = false


func _ready() -> void:
	var shots: String = ""
	var perform: bool = false
	var parts: CharacterParts = GIRL
	var show_original: bool = false
	for option: String in OS.get_cmdline_user_args():
		if option.begins_with("--shots="):
			shots = option.trim_prefix("--shots=")
		if option == "--perform":
			perform = true
		if option == "--boy":
			parts = BOY
			_spec = BOY_FACE
		if option.begins_with("--view="):
			_view = option.trim_prefix("--view=")
		if option.begins_with("--side="):
			_side = option.trim_prefix("--side=").to_float()
		if option == "--original":
			show_original = true
	_build_stage()
	if not _spec.has_art():
		push_warning("FaceDemo: the face's art isn't here (assets/third_party)")
	_original = _stand(parts)
	var with_face: CharacterParts = parts.duplicate() as CharacterParts
	# The face is the everyday outfit's: that outfit is a model of its own,
	# so the copy with the plate's UVs stands in for it.
	if _spec.has_art():
		var everyday: CharacterOutfit = parts.whole_outfit.duplicate() as CharacterOutfit
		everyday.model = _spec.model
		with_face.whole_outfit = everyday
		with_face.whole_wardrobe = {}
	_kid = _stand(with_face)
	_face = FaceRig.new()
	_face.spec = _spec
	_face.model = _kid
	add_child(_face)
	_show_original(show_original)
	_build_visitor()
	_camera = Camera3D.new()
	# Moved every drawn frame, not every physics tick.
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.make_current()
	_build_keys()
	for frame: int in 30:
		await get_tree().process_frame
	_aim_camera()
	if not shots.is_empty():
		_keys.visible = false
		await _photograph(shots)
		get_tree().quit()
	elif perform:
		_keys.visible = false
		await _perform()
		get_tree().quit()


func _process(_delta: float) -> void:
	if _camera != null and _kid != null and _kid.skeleton != null:
		_aim_camera()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo or _performing:
		return
	match key.keycode:
		KEY_1:
			_face.blink()
		KEY_2:
			_toggle(&"smile")
		KEY_3:
			_toggle(&"worry")
		KEY_4:
			_toggle(&"notice")
		KEY_LEFT:
			_face.gaze.x = clampf(_face.gaze.x - 0.5, -1.0, 1.0)
		KEY_RIGHT:
			_face.gaze.x = clampf(_face.gaze.x + 0.5, -1.0, 1.0)
		KEY_UP:
			_face.gaze.y = clampf(_face.gaze.y - 0.5, -1.0, 1.0)
		KEY_DOWN:
			_face.gaze.y = clampf(_face.gaze.y + 0.5, -1.0, 1.0)
		KEY_0:
			_face.relax()
			_face.gaze = Vector2.ZERO
		KEY_5:
			_perform()
		KEY_C:
			var names: Array[String] = VIEWS.keys()
			_view = names[(names.find(_view) + 1) % names.size()]
		KEY_O:
			_show_original(not _showing_original)
			_keys.text = _keys_text()


func _toggle(called: StringName) -> void:
	var which: int = _spec.index_of(called)
	if which < 0:
		return
	_face.express(called, 0.0 if _face.weights[which] > 0.5 else 1.0)


# The little performance: she notices someone, looks, blinks, smiles gently,
# and then becomes concerned.
func _perform() -> void:
	if _performing:
		return
	_performing = true
	_face.relax(0.2)
	_face.look_target = null
	_face.gaze = Vector2.ZERO
	_kid.watch = _visitor_head
	_kid.head_turn = 0.0
	_visitor.visible = false
	# Watched from a little to the visitor's side, so her face stays in view
	# as she turns to them.
	var side_before: float = _side
	_side = PERFORM_SIDE
	# Her idle starts by looking about on its own, which would fight the
	# acting: it begins again, and she acts once that has passed.
	_kid.pose = CharacterModel.Pose.WALK
	_kid.play(CharacterModel.Pose.IDLE)
	await _wait(2.6)
	# Someone arrives. Her eyes go first (and blink as they go), then her head.
	_visitor.visible = true
	_face.look_target = _visitor_head
	_face.express(&"notice", 1.0, 0.18)
	await _wait(0.25)
	var turn: Tween = create_tween()
	turn.tween_property(_kid, "head_turn", 0.5, 0.55).set_trans(Tween.TRANS_SINE)
	await _wait(0.9)
	# She knows them: the brows settle and a smile comes.
	_face.express(&"notice", 0.0, 0.5)
	_face.express(&"smile", 1.0, 0.45)
	await _wait(1.1)
	_face.blink()
	await _wait(1.0)
	# Something's wrong with them: they sag. The smile goes, worry comes.
	var sag: Tween = create_tween()
	sag.tween_property(_visitor, "rotation:x", 0.35, 0.6).set_trans(Tween.TRANS_SINE)
	await _wait(0.35)
	_face.express(&"smile", 0.0, 0.5)
	_face.express(&"worry", 1.0, 0.6)
	await _wait(0.9)
	_face.blink()
	await _wait(1.6)
	# Back to rest, ready to go again.
	_face.relax(0.5)
	_face.look_target = null
	var back: Tween = create_tween()
	back.tween_property(_kid, "head_turn", 0.0, 0.5)
	await _wait(1.0)
	_visitor.rotation.x = 0.0
	_side = side_before
	_performing = false


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


# Every pose from every distance, the kid's own idle held still so the
# pictures line up, and the untouched original at each distance too.
func _photograph(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	_face.blinks = false
	_face.wanders = false
	for kid: CharacterModel in [_kid, _original]:
		kid.hold(&"Idle", 0.5)
	for view: String in VIEWS:
		for side: float in [0.0, 0.6]:
			_view = view
			_side = side
			var tag: String = "%s_%s" % [view, "front" if side == 0.0 else "angle"]
			_show_original(true)
			await _settle()
			await _save(folder, "%s_original" % tag)
			_show_original(false)
			for pose_name: String in POSES:
				var pose: Dictionary = POSES[pose_name]
				_face.relax(0.0)
				_face.gaze = Vector2.ZERO
				_face.shut = 0.0
				for key: String in pose:
					if key == "gaze":
						var where: Vector2 = pose[key]
						_face.gaze = where
						continue
					var amount: float = pose[key]
					if key == "blink":
						_face.shut = amount
					else:
						_face.express(StringName(key), amount, 0.0)
				await _settle()
				await _save(folder, "%s_%s" % [tag, pose_name])
	_face.shut = 0.0


func _settle() -> void:
	for frame: int in SETTLE:
		await get_tree().process_frame


func _save(folder: String, called: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/face_%s.png" % [folder, called])


# Shows the untouched original in the living one's place, or back again. The
# one not shown stands far off rather than hidden, so both keep animating.
func _show_original(original: bool) -> void:
	_showing_original = original
	_original.position = Vector3.ZERO if original else Vector3(0.0, 0.0, 200.0)
	_kid.position = Vector3(0.0, 0.0, 200.0) if original else Vector3.ZERO


func _stand(parts: CharacterParts) -> CharacterModel:
	var kid: CharacterModel = CharacterModel.new()
	kid.parts_override = parts
	add_child(kid)
	return kid


# The camera looks at the face from in front (the kids face -Z), [member
# _side] radians round to one side.
func _aim_camera() -> void:
	var shown: CharacterModel = _original if _showing_original else _kid
	var rig: Skeleton3D = shown.skeleton
	if rig == null:
		return
	var head: int = rig.find_bone(&"Head")
	var face: Vector3 = Vector3(0.0, 1.1, 0.0)
	if head >= 0:
		face = rig.to_global(rig.get_bone_global_rest(head).origin) + Vector3(0.0, 0.07, 0.0)
	var view: Vector2 = VIEWS.get(_view, VIEWS["close"])
	var drop: float = 0.0 if _view == "close" else (0.12 if _view == "talk" else 0.45)
	_camera.fov = view.y
	_camera.global_position = face + Vector3(sin(_side), 0.03, -cos(_side)) * view.x \
			+ Vector3(0.0, 0.05, 0.0)
	_camera.look_at(face - Vector3(0.0, drop, 0.0))


# Someone to notice: a greybox figure a little to one side, in front.
func _build_visitor() -> void:
	_visitor = Node3D.new()
	_visitor.position = Vector3(1.1, 0.0, -1.7)
	add_child(_visitor)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = Color(0.45, 0.52, 0.6)
	var body: MeshInstance3D = MeshInstance3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = 0.17
	capsule.height = 1.0
	body.mesh = capsule
	body.position.y = 0.5
	body.material_override = paint
	_visitor.add_child(body)
	var head: MeshInstance3D = MeshInstance3D.new()
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.15
	ball.height = 0.3
	head.mesh = ball
	head.position.y = 1.12
	head.material_override = paint
	_visitor.add_child(head)
	_visitor_head = head
	_visitor.visible = false


func _build_keys() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	_keys = Label.new()
	_keys.position = Vector2(16.0, 12.0)
	_keys.add_theme_color_override(&"font_color", Color.WHITE)
	_keys.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_keys.add_theme_constant_override(&"outline_size", 6)
	_keys.text = _keys_text()
	layer.add_child(_keys)


func _keys_text() -> String:
	var showing: String = "the ORIGINAL (no face rig)" if _showing_original else "the living face"
	return "\n".join(PackedStringArray([
		"Showing %s" % showing,
		"1 blink   2 smile   3 worry   4 notice",
		"arrows look   0 rest",
		"5 the performance (starts after a few seconds)",
		"C nearer / further   O original / living",
	]))


# A floor, a sky and a warm key light, as the kids' own photographs have.
func _build_stage() -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.62, 0.66, 0.7)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	environment.ambient_light_energy = 0.6
	world.environment = environment
	add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, -150.0, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	floor_mesh.mesh = plane
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = Color(0.55, 0.5, 0.44)
	floor_mesh.material_override = paint
	add_child(floor_mesh)
