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
## [br][code]--turn=40[/code] also photographs the head turned that far;
## [br][code]--strip=Clip:8[/code] photographs the whole body at that many moments across a
## clip, for a clip's contact sheet (#426);
## [br][code]--watch[/code] shows the characters of --parts with the Cast inspector's controls
## (and starts playing the first of --clips), as the Cast page's "Watch them move" does.
## [br][code]--rehearse=<folder>[/code] the rehearsal room (#415): plays the
## fixed sequence of [RehearsalScript] on each character and saves its
## pictures, a report of what each face could do, and a list of frames for
## the strip (tools/rehearsal/rehearse.sh runs it all, with a fixed frame
## rate so pictures repeat); [code]--view=close|talk|play[/code] and
## [code]--every=<frames>[/code] and [code]--steps=idle,walk[/code] choose its
## distance, its pace and its steps.
## Without --shots it shows the characters in a row to look at.

## The three distances: how far in front of the face, the lens, and how far
## below the face the camera looks.
const VIEWS: Dictionary[String, Vector3] = {
	"close": Vector3(0.62, 30.0, 0.0),
	"talk": Vector3(1.5, 40.0, 0.12),
	"play": Vector3(3.0, 60.0, 0.45),
}
## The whole body, for a clip's contact sheet; not one of the [constant VIEWS] every build photographs.
const BODY_VIEW: Vector3 = Vector3(3.4, 32.0, 0.8)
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
## Whether the camera follows the head as it moves, so every rehearsal
## picture frames the face the same way (#415).
var _tracking: bool = false
## The watching mode's controls, when the Cast browser asked to watch (#422).
var _inspector: CastInspector = null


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
	var rehearse: String = ""
	var rehearsal_view: String = "close"
	var every: int = 4
	var steps: PackedStringArray = PackedStringArray()
	var strip: String = ""
	var watching: bool = false
	for option: String in OS.get_cmdline_user_args():
		if option == "--watch":
			watching = true
		if option.begins_with("--strip="):
			strip = option.trim_prefix("--strip=")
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
		if option.begins_with("--rehearse="):
			rehearse = option.trim_prefix("--rehearse=")
		if option.begins_with("--view="):
			rehearsal_view = option.trim_prefix("--view=")
		if option.begins_with("--every="):
			every = maxi(option.trim_prefix("--every=").to_int(), 1)
		if option.begins_with("--steps="):
			steps = option.trim_prefix("--steps=").split(",", false)
		if option.begins_with("--turn="):
			turn = option.trim_prefix("--turn=").to_float()
	# The Cast browser's "Watch them move" (#422): a note naming whom to show.
	var watch: CastRequest = CastRequest.take(CastRequest.PATH, EngineDebugger.is_active(),
			Time.get_unix_time_from_system())
	var watch_labels: PackedStringArray = PackedStringArray()
	if watch != null:
		paths = watch.parts
		rehearse = ""
		shots = ""
	if watching and watch == null:
		watch = CastRequest.make(paths, PackedStringArray())
		shots = ""
		rehearse = ""
	_build_stage()
	for path: String in paths:
		var parts: CharacterParts = load(path) as CharacterParts
		if parts == null or not parts.is_whole():
			push_warning("CharacterCompare: %s isn't a whole character with its art" % path)
			continue
		if not rehearse.is_empty():
			parts = _with_face_model(parts, path.get_file().get_basename())
		var person: CharacterModel = CharacterModel.new()
		person.parts_override = parts
		add_child(person)
		_people.append(person)
		_names.append(path.get_file().get_basename())
		if watch != null:
			watch_labels.append(watch.labels[paths.find(path)] if paths.find(path) < watch.labels.size()
					else path.get_file().get_basename())
	_camera = Camera3D.new()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.make_current()
	for frame: int in 30:
		await get_tree().process_frame
	for index: int in _people.size():
		print("COMPARE %s: face at %.3f m, blend shapes %d" % [_names[index],
				face_height(_people[index]), shape_names(_people[index]).size()])
	if watch != null:
		_inspect(watch, watch_labels)
		if watching and not clips.is_empty():
			_inspector.move(StringName(clips[0]))
		return
	if not strip.is_empty() and not _people.is_empty():
		await _photograph_strip(shots, strip)
		get_tree().quit()
		return
	if rehearse.is_empty():
		# The manual captures set blend shapes and eye bones themselves: a face
		# that works by itself would overwrite them every frame.
		for person: CharacterModel in _people:
			var automatic: FacePerformer = FacePerformer.of(person)
			if automatic != null:
				automatic.set_process(false)
	if not rehearse.is_empty():
		await _rehearse(rehearse, rehearsal_view, every, steps)
		get_tree().quit()
		return
	if shots.is_empty():
		for index: int in _people.size():
			_people[index].position = Vector3((index - (_people.size() - 1) * 0.5) * 0.8, 0.0, 0.0)
		_view = "talk"
		return
	await _photograph(shots, faces, clips)
	await _photograph_joins(shots, looks, turn)
	get_tree().quit()


func _process(_delta: float) -> void:
	if _inspector == null and _camera != null and not _people.is_empty():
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


# Where the face is this moment: between the eyes, or just above the head
# bone, from the pose rather than from rest, so a walk or a nod doesn't carry
# the face out of the picture.
static func _face_point_now(person: CharacterModel) -> Vector3:
	var rig: Skeleton3D = person.skeleton
	if rig == null:
		return _face_point(person)
	var left: int = rig.find_bone(&"LeftEye")
	var right: int = rig.find_bone(&"RightEye")
	if left >= 0 and right >= 0:
		var between: Vector3 = (rig.get_bone_global_pose(left).origin \
				+ rig.get_bone_global_pose(right).origin) * 0.5
		return rig.to_global(between) - Vector3(0.0, 0.02, 0.0) * rig.global_basis.get_scale().y
	var head: int = rig.find_bone(&"Head")
	if head < 0:
		return _face_point(person)
	return rig.to_global(rig.get_bone_global_pose(head).origin) \
			+ Vector3(0.0, 0.07, 0.0) * rig.global_basis.get_scale().y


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


# A clip's whole body at "Clip:N" moments across it, from the front-angle play view, for its
# contact sheet: the last character's clip (the one with the candidate on it).
func _photograph_strip(folder: String, spec: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var halves: PackedStringArray = spec.split(":")
	var clip: StringName = StringName(halves[0])
	var moments: int = maxi(halves[1].to_int() if halves.size() > 1 else 8, 2)
	var index: int = _people.size() - 1
	_show(index)
	var person: CharacterModel = _people[index]
	var full: StringName = StringName("%s/%s" % [CharacterModel.LIBRARY, clip])
	var length: float = 0.0
	for found: Node in person.find_children("*", "AnimationPlayer", true, false):
		if (found as AnimationPlayer).has_animation(full):
			length = (found as AnimationPlayer).get_animation(full).length
	_view = "body"
	_side = SIDES["angle"]
	for moment: int in moments:
		if not person.hold(clip, length * float(moment) / float(moments)):
			push_warning("CharacterCompare: no clip %s" % clip)
			return
		await _settle()
		await _save(folder, "strip_%02d" % moment)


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
	var view: Vector3 = BODY_VIEW if _view == "body" else VIEWS.get(_view, VIEWS["close"])
	var face: Vector3 = _people[_shown].global_position + _shared_face()
	if _tracking:
		face = _face_point_now(_people[_shown])
	if _people[_shown].position != Vector3.ZERO:
		# The row: look at the middle of it.
		face = Vector3(0.0, face.y, 0.0)
	_camera.fov = view.y
	_camera.global_position = face + Vector3(sin(_side), 0.03, -cos(_side)) * view.x \
			+ Vector3(0.0, 0.05 - _drop, 0.0)
	_camera.look_at(face - Vector3(0.0, view.z, 0.0))


# Where the comparison photographs aim, measured from a character's feet: the
# same for everyone, so the original and the candidate are framed alike and
# their pictures can be laid over each other. It is the face of the first
# character whose eyes are known (eye bones); a body without them only gives a
# guess from its head bone.
func _shared_face() -> Vector3:
	for person: CharacterModel in _people:
		if person.skeleton != null and person.skeleton.find_bone(&"LeftEye") >= 0:
			return _face_point(person) - person.global_position
	return _face_point(_people[_shown]) - _people[_shown].global_position


# Watching mode (#422): the characters stand in a row, faces working, to be turned and played with.
func _inspect(watch: CastRequest, labels: PackedStringArray) -> void:
	var performers: Array[FacePerformer] = []
	for index: int in _people.size():
		performers.append(_performer_for(_people[index], _names[index]))
	var artwork: Texture2D = null
	if not watch.reference.is_empty() and FileAccess.file_exists(watch.reference):
		var picture: Image = Image.load_from_file(ProjectSettings.globalize_path(watch.reference))
		artwork = ImageTexture.create_from_image(picture) if picture != null else null
	_inspector = CastInspector.new()
	add_child(_inspector)
	_inspector.setup(self, _camera, _people, performers, labels, artwork)


# A floor, a sky and a warm key light: the face demo's stage.
func _build_stage() -> void:
	var rehearsing: bool = false
	for option: String in OS.get_cmdline_user_args():
		rehearsing = rehearsing or option.begins_with("--rehearse=")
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
	if rehearsing:
		# The same three lights for every rehearsal: the key above, a cool
		# fill from the other side, and a rim from behind to lift the hair.
		_add_light(Vector3(-20.0, 40.0, 0.0), 0.45, Color(0.8, 0.88, 1.0))
		_add_light(Vector3(-25.0, 10.0, 0.0), 0.6, Color(1.0, 0.9, 0.78))
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	floor_mesh.mesh = plane
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = Color(0.55, 0.5, 0.44)
	floor_mesh.material_override = paint
	add_child(floor_mesh)


func _add_light(angles: Vector3, energy: float, tint: Color) -> void:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_energy = energy
	light.light_color = tint
	add_child(light)


# ---- the rehearsal room (#415) ----------------------------------------------

# Plays [RehearsalScript] on each character, from [param view]: pictures,
# a report of what each face could do, and the frames in order (for the strip).
# Then the dialogue and gameplay distances, once each, of the neutral face
# and one smile.
func _rehearse(folder: String, view: String, every: int, only: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	_tracking = true
	var all: Array[RehearsalScript.Step] = RehearsalScript.only(RehearsalScript.steps(every), only)
	for index: int in _people.size():
		_show(index)
		var person: CharacterModel = _people[index]
		var tag: String = _names[index]
		var performer: FacePerformer = _performer_for(person, tag)
		var report: PackedStringArray = PackedStringArray()
		var frames: PackedStringArray = PackedStringArray()
		report.append("%s: %s face" % [tag, "no" if performer == null
				else ("painted" if performer.kind() == FaceMoods.Kind.PAINT else "blend-shape")])
		_view = view
		_side = SIDES["angle"]
		_drop = 0.0
		await _settle()
		for at: int in all.size():
			var step: RehearsalScript.Step = all[at]
			var line: String = await _play_step(folder, tag, at, step, performer, frames)
			report.append("%02d %s: %s" % [at, step.called, line])
		for distance: String in ["talk", "play"]:
			_view = distance
			for mood: String in ["neutral", "smile"]:
				if performer != null:
					performer.set_mood(StringName(mood), 1.0, 0.0)
				await _settle()
				var called: String = "%s_view_%s_%s" % [tag, distance, mood]
				await _save(folder, called)
				frames.append(called)
		var written: FileAccess = FileAccess.open("%s/rehearsal_%s.txt" % [folder, tag],
				FileAccess.WRITE)
		written.store_string("\n".join(report) + "\n")
		var listed: FileAccess = FileAccess.open("%s/frames_%s.txt" % [folder, tag],
				FileAccess.WRITE)
		listed.store_string("\n".join(frames) + "\n")
		print("REHEARSAL %s: %d pictures" % [tag, frames.size()])


# Plays one step and saves its pictures; says how the face answered.
func _play_step(folder: String, tag: String, at: int, step: RehearsalScript.Step,
		performer: FacePerformer, frames: PackedStringArray) -> String:
	var person: CharacterModel = _people[_shown]
	var kind: FaceMoods.Kind = performer.kind() if performer != null else FaceMoods.Kind.PAINT
	var answer: String = RehearsalScript.answer(kind, step) if performer != null \
			else ("ok" if step.act in [RehearsalScript.Act.IDLE, RehearsalScript.Act.WALK] \
			else "n/a (no face)")
	if performer != null:
		performer.set_mood(&"neutral", 0.0, 0.0)
		performer.gaze_ahead(0.0)
		set_face(person, {})
	var played: bool = true
	if not step.act in [RehearsalScript.Act.IDLE, RehearsalScript.Act.WALK]:
		# A face step is judged on a still body, so every picture frames the
		# face the same way.
		person.hold(&"Idle", 0.5)
	match step.act:
		RehearsalScript.Act.IDLE:
			played = person.direct(&"Idle", &"loop")
		RehearsalScript.Act.WALK:
			played = person.direct(&"Walk", &"loop")
		RehearsalScript.Act.MOOD:
			if performer != null:
				performer.set_mood(step.mood, step.intensity, 0.0)
		RehearsalScript.Act.BLINK:
			pass
		RehearsalScript.Act.GAZE:
			if performer != null:
				performer.gaze_at(_gaze_target(person, RehearsalScript.GAZES[step.which]), 0.0)
		RehearsalScript.Act.MOUTH:
			if performer != null and performer.kind() == FaceMoods.Kind.SHAPES:
				set_face(person, {String(RehearsalScript.MOUTHS[step.which]): 1.0})
		RehearsalScript.Act.TRANSITION:
			if performer != null:
				performer.set_mood(step.mood, 1.0, 0.0)
	if not played:
		answer = "n/a (no %s clip)" % ("Idle" if step.act == RehearsalScript.Act.IDLE else "Walk")
	await _settle()
	if step.act == RehearsalScript.Act.BLINK and performer != null:
		# After settling: a blink is over in a quarter of a second.
		performer.blink()
	if step.act == RehearsalScript.Act.TRANSITION and performer != null:
		performer.set_mood(RehearsalScript.TO_MOOD, 1.0, RehearsalScript.TRANSITION_SECONDS)
	for picture: int in step.frames:
		var called: String = RehearsalScript.frame_name(tag, at, step, picture)
		await _save(folder, called)
		frames.append(called)
		for tick: int in step.every:
			await get_tree().process_frame
	return answer


# A painted character drawn from the model its face spec needs (the one with
# the face plate's UVs), as the face demo does; unchanged without a spec.
func _with_face_model(parts: CharacterParts, tag: String) -> CharacterParts:
	var path: String = "res://data/characters/faces/%s.tres" % tag
	var spec: FaceSpec = load(path) as FaceSpec if ResourceLoader.exists(path) else null
	if spec == null or not spec.has_art() or parts.whole_outfit == null:
		return parts
	var with_face: CharacterParts = parts.duplicate() as CharacterParts
	var everyday: CharacterOutfit = parts.whole_outfit.duplicate() as CharacterOutfit
	everyday.model = spec.model
	with_face.whole_outfit = everyday
	with_face.whole_wardrobe = {}
	return with_face


# The face a character answers to: its own if it has one, else a painted one
# from data/characters/faces when the character has a spec there.
func _performer_for(person: CharacterModel, tag: String) -> FacePerformer:
	var found: FacePerformer = FacePerformer.of(person)
	if found != null:
		return found
	var path: String = "res://data/characters/faces/%s.tres" % tag
	var spec: FaceSpec = load(path) as FaceSpec if ResourceLoader.exists(path) else null
	if spec == null or not spec.has_art():
		return null
	var rig: FaceRig = FaceRig.new()
	rig.spec = spec
	rig.model = person
	rig.blinks = false
	rig.wanders = false
	person.add_child(rig)
	return rig


# A point 2 m in front of the character's face, [param aim] metres to its
# left and up. The room's characters face -Z, so their left is -X.
func _gaze_target(person: CharacterModel, aim: Vector2) -> Node3D:
	var target: Node3D = get_node_or_null("GazeTarget") as Node3D
	if target == null:
		target = Marker3D.new()
		target.name = "GazeTarget"
		add_child(target)
	target.global_position = _face_point(person) + Vector3(-aim.x, aim.y, -2.0)
	return target
