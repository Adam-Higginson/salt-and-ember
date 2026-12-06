extends Node3D
## Characters side by side under one light and one camera, to judge a new
## one against those the game has (the character artist experiment). Each
## stands in the same place in turn and is photographed from the same spots.
## Needs the art. Run scenes/tools/character_compare.tscn (not headless)
## with user arguments:
## [br][code]-- --parts=res://a.tres,res://b.tres[/code] who to compare;
## [br][code]--shots=<folder>[/code] photographs everyone and quits;
## [br][code]--faces=name:Shape=1+Other=0.5,name2:...[/code] faces to
## photograph on a character whose mesh has blend shapes;
## [br][code]--clips=Idle,Walk[/code] moves to photograph, part way through;
## [br][code]--looks=left:20:0,up:0:10[/code] gazes to photograph on a
## character with eye bones: degrees to its left, then degrees up;
## [br][code]--turn=40[/code] also photographs the head turned that far.
## Without --shots it shows the characters in a row to look at.

## The three distances: how far in front of the face, the lens, and how far
## below the face the camera looks.
const VIEWS: Dictionary[String, Vector3] = {
	"close": Vector3(0.62, 30.0, 0.0),
	"talk": Vector3(1.5, 40.0, 0.12),
	"play": Vector3(3.0, 60.0, 0.45),
}
const SIDES: Dictionary[String, float] = {"front": 0.0, "angle": 0.6}
## Views taken once, of the neutral face, to judge the join: how far round, and
## how far the camera drops below the face.
const JOINS: Dictionary[String, Vector2] = {
	"profile": Vector2(1.5, 0.0),
	"behind": Vector2(2.4, 0.0),
	"chin": Vector2(0.35, 0.3),
}
const FAR_OFF: Vector3 = Vector3(0.0, 0.0, 200.0)
const SETTLE: int = 12

var _people: Array[CharacterModel] = []
var _names: PackedStringArray = PackedStringArray()
var _camera: Camera3D = null
var _shown: int = 0
var _view: String = "close"
var _side: float = 0.0
var _drop: float = 0.0


func _ready() -> void:
	var paths: PackedStringArray = PackedStringArray([
		"res://data/characters/kid_boy.tres",
		"res://data/characters/vroid/boy_00_base.tres",
	])
	var shots: String = ""
	var faces: Dictionary[String, Dictionary] = {}
	var clips: PackedStringArray = PackedStringArray(["Idle"])
	var looks: Dictionary[String, Vector2] = {}
	var turn: float = 0.0
	for option: String in OS.get_cmdline_user_args():
		if option.begins_with("--parts="):
			paths = option.trim_prefix("--parts=").split(",")
		if option.begins_with("--shots="):
			shots = option.trim_prefix("--shots=")
		if option.begins_with("--faces="):
			faces = faces_from(option.trim_prefix("--faces="))
		if option.begins_with("--clips="):
			clips = option.trim_prefix("--clips=").split(",")
		if option.begins_with("--looks="):
			looks = looks_from(option.trim_prefix("--looks="))
		if option.begins_with("--turn="):
			turn = option.trim_prefix("--turn=").to_float()
	_build_stage()
	for path: String in paths:
		var parts: CharacterParts = load(path) as CharacterParts
		if parts == null or not parts.is_whole():
			push_warning("CharacterCompare: %s isn't a whole character with its art" % path)
			continue
		var person: CharacterModel = CharacterModel.new()
		person.parts_override = parts
		add_child(person)
		_people.append(person)
		_names.append(path.get_file().get_basename())
	_camera = Camera3D.new()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.make_current()
	for frame: int in 30:
		await get_tree().process_frame
	for index: int in _people.size():
		print("COMPARE %s: face at %.3f m, blend shapes %d" % [_names[index],
				face_height(_people[index]), shape_names(_people[index]).size()])
	if shots.is_empty():
		for index: int in _people.size():
			_people[index].position = Vector3((index - (_people.size() - 1) * 0.5) * 0.8, 0.0, 0.0)
		_view = "talk"
		return
	await _photograph(shots, faces, clips)
	await _photograph_joins(shots, looks, turn)
	get_tree().quit()


func _process(_delta: float) -> void:
	if _camera != null and not _people.is_empty():
		_aim_camera()


## Reads "name:Shape=1+Other=0.5,name2:Shape=1" into a face's blend shape
## weights by name.
static func faces_from(text: String) -> Dictionary[String, Dictionary]:
	var faces: Dictionary[String, Dictionary] = {}
	for entry: String in text.split(",", false):
		var halves: PackedStringArray = entry.split(":")
		var weights: Dictionary = {}
		if halves.size() > 1:
			for pair: String in halves[1].split("+", false):
				var sides: PackedStringArray = pair.split("=")
				weights[sides[0]] = sides[1].to_float() if sides.size() > 1 else 1.0
		faces[halves[0]] = weights
	return faces


## Reads "left:20:0,up:0:10" into gazes: degrees to the character's left, then
## degrees up.
static func looks_from(text: String) -> Dictionary[String, Vector2]:
	var looks: Dictionary[String, Vector2] = {}
	for entry: String in text.split(",", false):
		var parts: PackedStringArray = entry.split(":")
		if parts.size() == 3:
			looks[parts[0]] = Vector2(parts[1].to_float(), parts[2].to_float())
	return looks


## Turns a bone from its rest by degrees to the character's left and degrees
## up, whichever way the bone's own axes lie. False if there is no such bone.
static func turn_bone(person: CharacterModel, bone_name: StringName, left: float, up: float) -> bool:
	var rig: Skeleton3D = person.skeleton
	var bone: int = rig.find_bone(bone_name) if rig != null else -1
	if bone < 0:
		return false
	var rest_global: Basis = rig.get_bone_global_rest(bone).basis.orthonormalized()
	var wanted: Basis = Basis(Vector3.UP, deg_to_rad(left)) * Basis(Vector3.RIGHT, deg_to_rad(up))
	var local: Basis = rest_global.inverse() * wanted * rest_global
	var rest: Quaternion = rig.get_bone_rest(bone).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(bone, rest * local.get_rotation_quaternion())
	return true


## Points both eyes: degrees to the character's left, degrees up.
static func set_gaze(person: CharacterModel, left: float, up: float) -> bool:
	var moved: bool = turn_bone(person, &"LeftEye", left, up)
	return turn_bone(person, &"RightEye", left, up) and moved


## Every blend shape on a character's meshes, by name.
static func shape_names(person: CharacterModel) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for mesh_node: MeshInstance3D in _shaped_meshes(person):
		var shapes: ArrayMesh = mesh_node.mesh as ArrayMesh
		for index: int in shapes.get_blend_shape_count():
			names.append(String(shapes.get_blend_shape_name(index)))
	return names


## Sets a character's blend shapes: those named in [param weights] to their
## weights, every other one to nothing.
static func set_face(person: CharacterModel, weights: Dictionary) -> void:
	for mesh_node: MeshInstance3D in _shaped_meshes(person):
		var shapes: ArrayMesh = mesh_node.mesh as ArrayMesh
		for index: int in shapes.get_blend_shape_count():
			var called: String = String(shapes.get_blend_shape_name(index))
			var weight: float = weights.get(called, 0.0)
			mesh_node.set_blend_shape_value(index, weight)


## How high a character's face is off the ground.
static func face_height(person: CharacterModel) -> float:
	return _face_point(person).y - person.global_position.y


static func _shaped_meshes(person: CharacterModel) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	if person.skeleton == null:
		return found
	for child: Node in person.skeleton.get_children():
		var mesh_node: MeshInstance3D = child as MeshInstance3D
		var shaped: bool = mesh_node != null and mesh_node.mesh is ArrayMesh
		if shaped and mesh_node.get_blend_shape_count() > 0:
			found.append(mesh_node)
	return found


static func _face_point(person: CharacterModel) -> Vector3:
	var rig: Skeleton3D = person.skeleton
	if rig == null:
		return person.global_position + Vector3(0.0, 1.1, 0.0)
	var head: int = rig.find_bone(&"Head")
	if head < 0:
		return person.global_position + Vector3(0.0, 1.1, 0.0)
	# Between the eyes, on a rig that has eye bones; else a little above the
	# head bone, which sits at the top of the neck.
	var eye: int = rig.find_bone(&"LeftEye")
	if eye >= 0:
		var between: Vector3 = rig.get_bone_global_rest(eye).origin
		between.x = 0.0
		return rig.to_global(between) - Vector3(0.0, 0.02, 0.0) * rig.global_basis.get_scale().y
	return rig.to_global(rig.get_bone_global_rest(head).origin) + Vector3(0.0, 0.07, 0.0)


func _photograph(folder: String, faces: Dictionary[String, Dictionary],
		clips: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	for index: int in _people.size():
		_show(index)
		var person: CharacterModel = _people[index]
		var tag: String = _names[index]
		person.hold(&"Idle", 0.5)
		for view: String in VIEWS:
			for side: String in SIDES:
				_view = view
				_side = SIDES[side]
				set_face(person, {})
				await _settle()
				await _save(folder, "%s_%s_%s_neutral" % [tag, view, side])
				if shape_names(person).is_empty():
					continue
				for face: String in faces:
					set_face(person, faces[face])
					await _settle()
					await _save(folder, "%s_%s_%s_%s" % [tag, view, side, face])
		set_face(person, {})
		_view = "play"
		_side = SIDES["angle"]
		for clip: String in clips:
			for at: float in [0.2, 0.6]:
				if not person.hold(StringName(clip), at):
					push_warning("CharacterCompare: %s has no %s" % [tag, clip])
					continue
				await _settle()
				await _save(folder, "%s_move_%s_%d" % [tag, clip, roundi(at * 100.0)])


# The join, the gaze and the turned head: once each, on the neutral face.
func _photograph_joins(folder: String, looks: Dictionary[String, Vector2], turn: float) -> void:
	for index: int in _people.size():
		_show(index)
		var person: CharacterModel = _people[index]
		var tag: String = _names[index]
		person.hold(&"Idle", 0.5)
		set_face(person, {})
		_view = "close"
		for join: String in JOINS:
			_side = JOINS[join].x
			_drop = JOINS[join].y
			await _settle()
			await _save(folder, "%s_join_%s" % [tag, join])
		_drop = 0.0
		_side = 0.0
		for look: String in looks:
			if not set_gaze(person, looks[look].x, looks[look].y):
				break
			await _settle()
			await _save(folder, "%s_look_%s" % [tag, look])
		set_gaze(person, 0.0, 0.0)
		if turn != 0.0 and turn_bone(person, &"Head", turn, 0.0):
			for side: String in SIDES:
				_side = SIDES[side]
				await _settle()
				await _save(folder, "%s_turn_%s" % [tag, side])
			turn_bone(person, &"Head", 0.0, 0.0)


func _show(index: int) -> void:
	_shown = index
	for other: int in _people.size():
		_people[other].position = Vector3.ZERO if other == index else FAR_OFF


func _settle() -> void:
	for frame: int in SETTLE:
		await get_tree().process_frame


func _save(folder: String, called: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, called])


func _aim_camera() -> void:
	var view: Vector3 = VIEWS.get(_view, VIEWS["close"])
	var face: Vector3 = _face_point(_people[_shown])
	if _people[_shown].position != Vector3.ZERO:
		# The row: look at the middle of it.
		face = Vector3(0.0, face.y, 0.0)
	_camera.fov = view.y
	_camera.global_position = face + Vector3(sin(_side), 0.03, -cos(_side)) * view.x \
			+ Vector3(0.0, 0.05 - _drop, 0.0)
	_camera.look_at(face - Vector3(0.0, view.z, 0.0))


# A floor, a sky and a warm key light: the face demo's stage.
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
	sun.shadow_enabled = not OS.get_cmdline_user_args().has("--no-shadow")
	add_child(sun)
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	floor_mesh.mesh = plane
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = Color(0.55, 0.5, 0.44)
	floor_mesh.material_override = paint
	add_child(floor_mesh)
