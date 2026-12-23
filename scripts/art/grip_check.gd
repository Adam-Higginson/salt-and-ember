extends Node3D
## Photographs hands holding things, close up (#885): a held prop goes in the
## game only once these show the fingers shut round it for the whole of a move.
## Needs the art, and a window (headless draws nothing). Run
## scenes/tools/grip_check.tscn with user arguments:
## [br][code]-- --parts=res://a.tres,res://b.tres[/code] whose hands;
## [br][code]--shots=<folder>[/code] where the pictures go;
## [br][code]--clip=Farm_Watering:4[/code] the move, and at how many moments
## ([code]Rest:1[/code] for arms held out, clear of the clothes); [code]--left=yes[/code] the left hand;
## [br][code]--prop=res://watering_can.tscn[/code] a [HeldProp] to hold; without
## one, a plain bar [code]--radius=0.012[/code] metres thick.
## [br]Each moment gives the whole body and the leading hand from the thumb's
## side, the knuckles and the palm.

const FAR_OFF: Vector3 = Vector3(0.0, 0.0, 200.0)
const SETTLE: int = 10

var _camera: Camera3D = Camera3D.new()


func _ready() -> void:
	var given: Dictionary[String, String] = {
		"parts": "", "shots": "", "clip": "Idle:1", "prop": "", "radius": "0.012", "left": "",
	}
	for option: String in OS.get_cmdline_user_args():
		var called: String = option.trim_prefix("--").get_slice("=", 0)
		if given.has(called):
			given[called] = option.get_slice("=", 1)
	_build_stage()
	DirAccess.make_dir_recursive_absolute(given["shots"])
	for path: String in given["parts"].split(",", false):
		await _photograph(path, given)
	get_tree().quit()


func _photograph(path: String, given: Dictionary[String, String]) -> void:
	var person: CharacterModel = CharacterModel.new()
	person.parts_override = load(path) as CharacterParts
	add_child(person)
	for frame: int in 30:
		await get_tree().process_frame
	var left: bool = not given["left"].is_empty()
	var clasp: HandClasp = null
	if given["prop"].is_empty():
		clasp = _hold_bar(person, left, given["radius"].to_float())
	else:
		var prop: HeldProp = (load(given["prop"]) as PackedScene).instantiate() as HeldProp
		add_child(prop)
		prop.hold_now(person)
		clasp = prop.leading_clasp()
	if clasp == null:
		push_error("GripCheck: %s has no fingers to close" % path)
		return
	var clip: StringName = StringName(given["clip"].get_slice(":", 0))
	var moments: int = maxi(given["clip"].get_slice(":", 1).to_int(), 1)
	var tag: String = path.trim_suffix("/parts.tres").get_base_dir().get_file()
	for moment: int in moments:
		person.hold(clip, person.clip_length(clip) * (moment + 0.5) / moments)
		if clip == &"Rest":
			person.hold(&"Idle", 0.0)
			person.skeleton.reset_bone_poses()
		await _settle()
		var held: Transform3D = clasp.handle.global_transform.orthonormalized()
		var middle: Vector3 = held.origin
		var side: float = -1.0 if left else 1.0
		var views: Dictionary[String, Vector3] = {
			"thumb": held.basis.y + held.basis.z * 0.35,
			"back": -held.basis.z,
			"palm": held.basis.z + held.basis.x * 0.5 * side,
		}
		_camera.fov = 34.0
		_look(person.global_position + Vector3(1.6, 1.25, -2.6),
				person.global_position + Vector3.UP * 0.85)
		await _save("%s/%s_%d_body.png" % [given["shots"], tag, moment])
		_camera.fov = 30.0
		for view: String in views:
			_look(middle + views[view].normalized() * 0.55, middle)
			await _save("%s/%s_%d_%s.png" % [given["shots"], tag, moment, view])
	person.position = FAR_OFF


func _hold_bar(person: CharacterModel, left: bool, radius: float) -> HandClasp:
	var bar: MeshInstance3D = MeshInstance3D.new()
	var rod: CylinderMesh = CylinderMesh.new()
	rod.top_radius = radius
	rod.bottom_radius = radius
	rod.height = 0.32
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = Color("d8c08a")
	rod.material = wood
	bar.mesh = rod
	add_child(bar)
	var middle: Marker3D = Marker3D.new()
	bar.add_child(middle)
	var clasp: HandClasp = HandClasp.close_on(person, left, middle, radius)
	if clasp != null:
		clasp.thing = bar
		clasp.leads = true
	return clasp


func _look(from: Vector3, at: Vector3) -> void:
	var up: Vector3 = Vector3.UP
	if absf((at - from).normalized().y) > 0.95:
		up = Vector3.FORWARD
	_camera.look_at_from_position(from, at, up)


func _settle() -> void:
	for frame: int in SETTLE:
		await get_tree().process_frame


func _save(path: String) -> void:
	for frame: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("GRIP: ", path)


func _build_stage() -> void:
	var sky: WorldEnvironment = WorldEnvironment.new()
	var air: Environment = Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0.42, 0.45, 0.5)
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.75, 0.78, 0.85)
	air.ambient_light_energy = 0.7
	sky.environment = air
	add_child(sky)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 155.0, 0.0)
	add_child(sun)
	_camera.near = 0.02
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.make_current()
