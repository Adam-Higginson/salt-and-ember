class_name AnimationLab
extends Node3D
## The Animation Lab (#286): a stage for judging a character's animation
## without playing the game. Pick the boy or the girl, pick a clip (their own
## library, plus any imported into meshy/motion_tests, marked +), then play,
## pause, scrub, slow it down and orbit round it. Props to judge it against,
## hand IK on or off, and the rowing before the clip (#278, the old code
## rowing) beside the chosen clip or the game's own rowing.
##
## Run scenes/tools/animation_lab.tscn. Everything after the lone "--" is
## the lab's (all optional, and given, they set the lab up and so can
## photograph it with no one at the keys):
##   --kid=boy|girl   --clip=<name>   --prop=none|rowboat|board|pot
##   --compare        --ik=on|off     --camera=front|side|quarter|gameplay
##   --hide-ui        --speed=<0.1 to 2>   --at=<seconds into the clip>
##   --shot=<file.png>                 one picture, then quit
##   --sheet=<file.png> [--frames=8] [--columns=4]
##                                     a contact sheet across the clip, then quit
## Not headless: a headless run draws nothing. See tools/capture/lab_sheet.sh.
## Video is Godot's own Movie Maker, e.g.
##   godot --path . --write-movie lab.avi --fixed-fps 30 --quit-after 270
##       scenes/tools/animation_lab.tscn -- --clip=R1_swift --prop=rowboat --hide-ui

enum Prop { NONE, ROWBOAT, BOARD, POT }

## The game's own rowing, not a file: the boat's stroke playing the rowing
## clip, the hands held by IK (#291).
const CODE_ROWING: StringName = &"(game rowing)"
## The rowing before the clip (#278): a sitting clip bent by code, at the old
## stroke's pace. Only to compare; it goes once the clip has been judged.
const OLD_ROWING: StringName = &"(old code rowing)"
const OLD_STROKE: StrokeData = preload("res://data/rowing/code_stroke.tres")
const LIBRARY: String = "moves"
const BOAT: PackedScene = preload("res://scenes/prototype/intro/rowboat.tscn")
const BOY: CharacterParts = preload("res://data/characters/kid_boy.tres")
const GIRL: CharacterParts = preload("res://data/characters/kid_girl.tres")
const BOARD_MODEL: String = "res://assets/third_party/meshy/chopping_board/model/model.glb"
const KNIFE_MODEL: String = "res://assets/third_party/meshy/kitchen_knife/model/model.glb"
const POT_MODEL: String = "res://assets/third_party/meshy/cooking_pot/model/model.glb"
## Where the rowing camera sits behind the boat and how high, and what it
## looks at: FollowCamera's own settings (scripts/camera/follow_camera.gd).
const GAMEPLAY_BACK: float = 6.5
const GAMEPLAY_HEIGHT: float = 2.6
const GAMEPLAY_LOOK_HEIGHT: float = 0.6
const GAMEPLAY_FOV: float = 60.0
const BOAT_SPACING: float = 2.6
## Frames to wait for a pose to settle before a photograph.
const SETTLE: int = 4
const PROP_NAMES: PackedStringArray = ["none", "rowboat", "board", "pot"]


## One character on the stage and what drives it.
class Subject:
	var kid: CharacterModel
	var animator: AnimationPlayer
	## The rower and boat, when it sits in a rowboat.
	var rower: RowerFigure
	var boat: Rowboat
	## Whether the game's own code drives it (rowing), not a clip.
	var driven: bool = false
	## Whether it rows the old way (#278).
	var old: bool = false

	func _init(figure: CharacterModel) -> void:
		kid = figure


var kid_index: int = 0
var prop: Prop = Prop.NONE
var compare: bool = false
var ik: bool = true
var clip: StringName = &""
var playback: LabPlayback = LabPlayback.new()

var _subjects: Array[Subject] = []
var _clips: Array[StringName] = []
var _imported: Dictionary[StringName, String] = {}
var _stage: Node3D = null
var _camera: Camera3D = null
var _focus: Vector3 = Vector3(0.0, 0.8, 0.0)
var _yaw: float = PI
var _pitch: float = 0.1
var _distance: float = 4.0
var _fov: float = 40.0
var _orbiting: bool = false
var _floor: MeshInstance3D = null
var _ui: CanvasLayer = null
var _kid_pick: OptionButton = null
var _clip_pick: OptionButton = null
var _prop_pick: OptionButton = null
var _play_button: Button = null
var _scrub_slider: HSlider = null
var _time_label: Label = null
var _speed_slider: HSlider = null
var _ik_check: CheckButton = null
var _compare_check: CheckButton = null
var _status: Label = null
var _held_stroke: bool = false


func _ready() -> void:
	_imported = LabClips.imported()
	_build_world()
	_build_ui()
	var options: Dictionary[String, String] = _read_options()
	_apply_options(options)
	_rebuild()
	_apply_late_options(options)
	if options.has("shot") or options.has("sheet"):
		await _capture(options)


func _exit_tree() -> void:
	_hold_stroke(false)


func _process(delta: float) -> void:
	playback.advance(delta)
	_apply_clip()
	_update_ui()


func _physics_process(_delta: float) -> void:
	# Rowing drives the boat forward: hold it where it is.
	for subject: Subject in _subjects:
		if subject.boat != null:
			subject.boat.position = Vector3(subject.boat.position.x, 0.0, 0.0)
			subject.boat.velocity = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_LEFT:
			_orbiting = button.pressed
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(_distance * 0.9, 0.8)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(_distance * 1.1, 30.0)
		_place_camera()
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _orbiting:
		_yaw -= motion.relative.x * 0.008
		_pitch = clampf(_pitch + motion.relative.y * 0.006, -0.3, 1.4)
		_place_camera()


## Shows the boy (0) or the girl (1).
func select_kid(index: int) -> void:
	kid_index = clampi(index, 0, 1)
	_rebuild()


## Shows [param next] with the character, or with the boat for rowing.
func select_prop(next: Prop) -> void:
	prop = next
	if prop != Prop.ROWBOAT:
		compare = false
		if is_driving(clip):
			clip = &""
	_rebuild()
	set_camera(&"front")


## Puts the second copy beside the first (needs the rowboat): the old code
## rowing on the left, the chosen clip (or the game's rowing) on the right.
func set_compare(on: bool) -> void:
	compare = on
	if on:
		prop = Prop.ROWBOAT
	_rebuild()
	set_camera(&"front")


## Plays the clip [param clip_name] (or [constant CODE_ROWING]). Returns
## whether there is such a clip.
func select_clip(clip_name: StringName) -> bool:
	if not _clips.has(clip_name):
		return false
	var was: StringName = clip
	clip = clip_name
	if clip != was and (is_driving(clip) or is_driving(was)) and prop == Prop.ROWBOAT:
		_rebuild()
		return true
	_start_clips()
	return true


## Moves to [param seconds] into the clip, and holds there.
func scrub(seconds: float) -> void:
	playback.playing = false
	playback.scrub(seconds)
	_apply_clip()


## Hands on the props on or off (the procedural IK).
func set_ik(on: bool) -> void:
	ik = on
	for subject: Subject in _subjects:
		var rig: RowingRig = subject.rower.rig() if subject.rower != null else null
		if rig != null:
			rig.active = on
		else:
			subject.kid.grip = 1.0 if on else 0.0


## Whether [param clip_name] is rowing the game drives, not a clip.
static func is_driving(clip_name: StringName) -> bool:
	return clip_name == CODE_ROWING or clip_name == OLD_ROWING


## Plays or pauses.
func set_playing(on: bool) -> void:
	playback.playing = on
	for subject: Subject in _subjects:
		if subject.driven and subject.boat != null:
			subject.boat.process_mode = Node.PROCESS_MODE_INHERIT if on \
					else Node.PROCESS_MODE_DISABLED


## The clips on offer, in order.
func clip_names() -> Array[StringName]:
	return _clips


## The characters on the stage (two when comparing).
func kids() -> Array[CharacterModel]:
	var found: Array[CharacterModel] = []
	for subject: Subject in _subjects:
		found.append(subject.kid)
	return found


## Gives the first character this animation player to play (a test's
## stand-in for the art's), and lists its clips.
func attach_animator(animator: AnimationPlayer) -> void:
	if _subjects.is_empty():
		return
	_subjects[_subjects.size() - 1].animator = animator
	_list_clips()
	_start_clips()


## Looks at the stage from the front, the side, three-quarters or the way the
## game's rowing camera does.
func set_camera(view: StringName) -> void:
	var front: float = 0.0 if prop == Prop.ROWBOAT else PI
	_fov = 40.0
	match view:
		&"front":
			_yaw = front
			_pitch = 0.1
		&"side":
			_yaw = front + PI / 2.0
			_pitch = 0.05
		&"quarter":
			_yaw = front + 0.7
			_pitch = 0.2
		&"gameplay":
			_yaw = 0.0
			_pitch = atan2(GAMEPLAY_HEIGHT - GAMEPLAY_LOOK_HEIGHT, GAMEPLAY_BACK)
			_distance = Vector2(GAMEPLAY_BACK, GAMEPLAY_HEIGHT - GAMEPLAY_LOOK_HEIGHT).length()
			_fov = GAMEPLAY_FOV
			_focus = Vector3(0.0, GAMEPLAY_LOOK_HEIGHT, 0.0)
			_place_camera()
			return
	_distance = _default_distance()
	_focus = _default_focus()
	_place_camera()


## The picture as it is now (the panel too, if it's showing).
func capture_picture() -> Image:
	for settle: int in SETTLE:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


## A contact sheet of [param frames] pictures across the clip, in
## [param columns] columns, saved to [param path] (a PNG). Rowing driven by
## the game's own code is sampled across one stroke in real time.
func save_sheet(path: String, frames: int = 8, columns: int = 4) -> void:
	var pictures: Array[Image] = []
	var times: PackedFloat32Array = []
	var was_playing: bool = playback.playing
	var panel_was: bool = _ui.visible
	_ui.visible = false
	var step_wait: float = _stroke_seconds() / frames if _any_driven() else 0.0
	var boat_modes: Dictionary[Rowboat, Node.ProcessMode] = _wake_driven_boats()
	for index: int in frames:
		var at: float = playback.length * index / frames
		scrub(at)
		if step_wait > 0.0:
			await get_tree().create_timer(step_wait).timeout
		pictures.append(await capture_picture())
		times.append(at)
	playback.playing = was_playing
	_restore_boats(boat_modes)
	_ui.visible = panel_was
	var sheet: Image = build_sheet(pictures, times, columns, _title())
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	sheet.save_png(path)
	print("LAB: ", path)


## A sheet of [param pictures] (each a frame at the matching time in
## [param times]) in [param columns] columns under [param title].
static func build_sheet(pictures: Array[Image], times: PackedFloat32Array, columns: int,
		title: String) -> Image:
	var cell_width: int = 480
	var gap: int = 8
	var head: int = 36
	var first: Image = pictures[0]
	var cell_height: int = int(float(cell_width) * first.get_height() / first.get_width())
	var cols: int = clampi(columns, 1, pictures.size())
	var rows: int = ceili(float(pictures.size()) / cols)
	var sheet: Image = Image.create(gap + cols * (cell_width + gap),
			head + rows * (cell_height + gap), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.11, 0.11, 0.13))
	CaptureFont.draw(sheet, title, Vector2i(gap, 10), 3, Color(0.93, 0.93, 0.9))
	for index: int in pictures.size():
		var cell: Image = pictures[index].duplicate() as Image
		cell.resize(cell_width, cell_height, Image.INTERPOLATE_BILINEAR)
		cell.convert(Image.FORMAT_RGBA8)
		var corner: Vector2i = Vector2i(gap + (index % cols) * (cell_width + gap),
				head + (index / cols) * (cell_height + gap))
		CaptureFont.draw(cell, "%.2f S" % times[index], Vector2i(8, 8), 3,
				Color(1.0, 0.95, 0.5))
		sheet.blit_rect(cell, Rect2i(0, 0, cell_width, cell_height), corner)
	return sheet


# --- The stage ------------------------------------------------------------------------


func _build_world() -> void:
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
	_floor = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(30.0, 30.0)
	_floor.mesh = plane
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = Color(0.55, 0.5, 0.44)
	_floor.material_override = paint
	add_child(_floor)
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.make_current()


# Clears the stage and sets it up again from what's chosen.
func _rebuild() -> void:
	_hold_stroke(false)
	if _stage != null:
		remove_child(_stage)
		_stage.free()
	_stage = Node3D.new()
	_stage.name = "Stage"
	add_child(_stage)
	_subjects.clear()
	_floor.position.y = -0.55 if prop == Prop.ROWBOAT else 0.0
	match prop:
		Prop.ROWBOAT:
			_build_boats()
		Prop.BOARD:
			_build_board()
		Prop.POT:
			_build_pot()
		_:
			_add_subject(_new_kid(), Vector3.ZERO)
	_find_animators()
	_list_clips()
	# The list may have fallen back to the code rowing (no clip chosen, or one
	# that isn't there): the boat was built without it, so build again.
	if prop == Prop.ROWBOAT and not compare and is_driving(clip) != _any_driven():
		_rebuild()
		return
	_start_clips()
	set_ik(ik)
	set_playing(playback.playing)
	_refresh_ui()


func _default_focus() -> Vector3:
	return Vector3(0.0, 0.4, 0.0) if prop == Prop.ROWBOAT else Vector3(0.0, 0.8, 0.0)


func _default_distance() -> float:
	if prop == Prop.ROWBOAT:
		return 6.0 if compare else 4.5
	return 4.0


func _place_camera() -> void:
	var around: Vector3 = Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	_camera.fov = _fov
	_camera.position = _focus + around * _distance
	_camera.look_at(_focus)


# The kid's parts, with every imported clip added to what it can play.
func _parts() -> CharacterParts:
	var base: CharacterParts = GIRL if kid_index == 1 else BOY
	var parts: CharacterParts = base.duplicate() as CharacterParts
	var clips: Dictionary[StringName, String] = {}
	for key: StringName in base.whole_clips:
		clips[key] = base.whole_clips[key]
	for key: StringName in _imported:
		clips[key] = _imported[key]
	parts.whole_clips = clips
	return parts


func _new_kid() -> CharacterModel:
	var kid: CharacterModel = CharacterModel.new()
	kid.parts_override = _parts()
	return kid


func _add_subject(kid: CharacterModel, at: Vector3) -> Subject:
	kid.position = at
	_stage.add_child(kid)
	var subject: Subject = Subject.new(kid)
	_subjects.append(subject)
	return subject


# One boat, or two to compare: the old code rowing, and the chosen clip or
# the game's rowing.
func _build_boats() -> void:
	var wanted: Array[StringName] = [clip]
	if compare:
		wanted = [OLD_ROWING, clip]
	for index: int in wanted.size():
		var boat: Rowboat = BOAT.instantiate() as Rowboat
		var rower: RowerFigure = boat.get_node("Rower") as RowerFigure
		var kid: CharacterModel = boat.get_node("Rower/Character") as CharacterModel
		kid.parts_override = _parts()
		var old: bool = wanted[index] == OLD_ROWING
		rower.code_rowing = old
		if old:
			boat.stroke = OLD_STROKE
		boat.controls_enabled = is_driving(wanted[index])
		boat.position = Vector3(BOAT_SPACING * (index * 2 - 1) if compare else 0.0, 0.0, 0.0)
		_stage.add_child(boat)
		var subject: Subject = Subject.new(kid)
		subject.boat = boat
		subject.rower = rower
		subject.driven = is_driving(wanted[index])
		subject.old = old
		_subjects.append(subject)
	_hold_stroke(_any_driven())


func _any_driven() -> bool:
	for subject: Subject in _subjects:
		if subject.driven:
			return true
	return false


# The longest stroke on the stage (the old rowing's is shorter than the
# clip's), so a sheet of the driven rowing covers a whole stroke of each.
func _stroke_seconds() -> float:
	var longest: float = 0.0
	for subject: Subject in _subjects:
		if subject.boat != null:
			longest = maxf(longest, subject.boat.stroke.length)
	return longest if longest > 0.0 else 1.3


# A paused lab has the driven boats switched off: switch them on for sampling,
# and return what they were.
func _wake_driven_boats() -> Dictionary[Rowboat, Node.ProcessMode]:
	var modes: Dictionary[Rowboat, Node.ProcessMode] = {}
	for subject: Subject in _subjects:
		if subject.driven and subject.boat != null:
			modes[subject.boat] = subject.boat.process_mode
			subject.boat.process_mode = Node.PROCESS_MODE_INHERIT
	return modes


func _restore_boats(modes: Dictionary[Rowboat, Node.ProcessMode]) -> void:
	for boat: Rowboat in modes:
		if is_instance_valid(boat):
			boat.process_mode = modes[boat]


# The boat rows for as long as the rowing control is held.
func _hold_stroke(on: bool) -> void:
	if on == _held_stroke:
		return
	_held_stroke = on
	if on:
		Input.action_press(&"move_up")
	else:
		Input.action_release(&"move_up")


# A counter with a board and a knife on it, the hands going to the knife and
# the board's edge.
func _build_board() -> void:
	_add_counter()
	var board: ThirdPartyModel = _model(BOARD_MODEL, Vector3(0.5, 10.0, 0.4))
	board.position = Vector3(0.0, 0.9, -0.55)
	_stage.add_child(board)
	var knife: ThirdPartyModel = _model(KNIFE_MODEL, Vector3(10.0, 10.0, 0.4))
	knife.position = Vector3(0.12, 0.94, -0.52)
	_stage.add_child(knife)
	var subject: Subject = _add_subject(_new_kid(), Vector3(0.0, 0.0, 0.1))
	subject.kid.grip_right = _marker(Vector3(0.12, 0.96, -0.46))
	subject.kid.grip_left = _marker(Vector3(-0.2, 0.93, -0.56))


# A hob with a pot on it and a spoon in the pot.
func _build_pot() -> void:
	_add_counter()
	var pot: ThirdPartyModel = _model(POT_MODEL, Vector3(0.4, 10.0, 10.0))
	pot.position = Vector3(0.0, 0.9, -0.55)
	_stage.add_child(pot)
	var spoon: MeshInstance3D = MeshInstance3D.new()
	var shaft: CylinderMesh = CylinderMesh.new()
	shaft.top_radius = 0.012
	shaft.bottom_radius = 0.012
	shaft.height = 0.45
	spoon.mesh = shaft
	spoon.position = Vector3(0.05, 1.12, -0.55)
	spoon.rotation_degrees = Vector3(20.0, 0.0, -25.0)
	_stage.add_child(spoon)
	var subject: Subject = _add_subject(_new_kid(), Vector3(0.0, 0.0, 0.1))
	subject.kid.grip_right = _marker(Vector3(0.12, 1.28, -0.5))
	subject.kid.grip_left = _marker(Vector3(-0.22, 1.0, -0.55))


func _add_counter() -> void:
	var counter: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1.2, 0.9, 0.6)
	counter.mesh = box
	counter.position = Vector3(0.0, 0.45, -0.55)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = Color(0.38, 0.27, 0.19)
	counter.material_override = paint
	_stage.add_child(counter)


func _model(path: String, fit: Vector3) -> ThirdPartyModel:
	var model: ThirdPartyModel = ThirdPartyModel.new()
	model.path = path
	model.fit_size = fit
	return model


func _marker(at: Vector3) -> Marker3D:
	var marker: Marker3D = Marker3D.new()
	marker.position = at
	_stage.add_child(marker)
	return marker


# --- Playing --------------------------------------------------------------------------


func _find_animators() -> void:
	for subject: Subject in _subjects:
		var found: Array[Node] = subject.kid.find_children("*", "AnimationPlayer", true, false)
		subject.animator = null
		# The one the character made (it has the moves), not the model's own.
		for node: Node in found:
			var player: AnimationPlayer = node as AnimationPlayer
			if player.has_animation_library(LIBRARY):
				subject.animator = player


# Lists the clips of the last character's animation player (the one that
# plays the chosen clip).
func _list_clips() -> void:
	_clips.clear()
	var first: AnimationPlayer = _subjects[_subjects.size() - 1].animator \
			if not _subjects.is_empty() else null
	if prop == Prop.ROWBOAT:
		_clips.append(CODE_ROWING)
		_clips.append(OLD_ROWING)
	if first != null and first.has_animation_library(LIBRARY):
		var names: PackedStringArray = first.get_animation_library(LIBRARY).get_animation_list()
		var plain: Array[StringName] = []
		for name_in_library: StringName in names:
			if name_in_library != &"RESET":
				plain.append(name_in_library)
		# Imported clips first, then the kid's own.
		for name_in_library: StringName in plain:
			if _imported.has(name_in_library):
				_clips.append(name_in_library)
		for name_in_library: StringName in plain:
			if not _imported.has(name_in_library):
				_clips.append(name_in_library)
	if not _clips.has(clip):
		clip = _clips[0] if not _clips.is_empty() else &""
	_fill_clip_pick()


# Puts every character that isn't driven by the game on the chosen clip.
func _start_clips() -> void:
	var length: float = 0.0
	for subject: Subject in _subjects:
		var driven: bool = subject.driven
		subject.kid.set_process(driven)
		if subject.rower != null:
			subject.rower.set_process(driven)
		if driven:
			length = maxf(length, _stroke_seconds())
			continue
		var full: StringName = StringName("%s/%s" % [LIBRARY, clip])
		if subject.animator != null and subject.animator.has_animation(full):
			subject.animator.play(full, 0.0)
			subject.animator.pause()
			length = subject.animator.get_animation(full).length
	playback.load_clip(length)
	_apply_clip()
	_refresh_ui()


# Shows each clip-driven character at the playback's time.
func _apply_clip() -> void:
	for subject: Subject in _subjects:
		if subject.driven or subject.animator == null:
			continue
		subject.animator.seek(playback.time, true)
		if prop != Prop.ROWBOAT:
			subject.kid.plant_feet()
		# The oars swing with the rowing clip, and rest for any other.
		if subject.boat != null:
			var stroke: StrokeData = subject.boat.stroke
			subject.boat.set_stroke_time(playback.time if clip == stroke.clip else stroke.rest)
		# Its own process, which would aim the hands, is off.
		var rig: RowingRig = subject.rower.rig() if subject.rower != null else null
		if rig != null:
			rig.place_targets()
		elif subject.kid.grip > 0.0:
			subject.kid._aim_grips()


# --- The panel ------------------------------------------------------------------------


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	# The game draws at 480x270 and scales up, which would make the panel huge.
	_ui.scale = Vector2(0.5, 0.5)
	add_child(_ui)
	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(12.0, 12.0)
	panel.custom_minimum_size = Vector2(260.0, 0.0)
	_ui.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	panel.add_child(column)
	_kid_pick = OptionButton.new()
	_kid_pick.add_item("Boy")
	_kid_pick.add_item("Girl")
	_kid_pick.item_selected.connect(func(index: int) -> void: select_kid(index))
	column.add_child(_labelled("Kid", _kid_pick))
	_clip_pick = OptionButton.new()
	_clip_pick.item_selected.connect(_on_clip_picked)
	column.add_child(_labelled("Clip", _clip_pick))
	_play_button = Button.new()
	_play_button.pressed.connect(func() -> void: set_playing(not playback.playing))
	column.add_child(_play_button)
	_scrub_slider = HSlider.new()
	_scrub_slider.step = 0.001
	_scrub_slider.custom_minimum_size = Vector2(0.0, 24.0)
	_scrub_slider.drag_started.connect(func() -> void: set_playing(false))
	_scrub_slider.value_changed.connect(func(value: float) -> void: scrub(value))
	column.add_child(_scrub_slider)
	_time_label = Label.new()
	column.add_child(_time_label)
	_speed_slider = HSlider.new()
	_speed_slider.min_value = LabPlayback.MIN_SPEED
	_speed_slider.max_value = LabPlayback.MAX_SPEED
	_speed_slider.step = 0.05
	_speed_slider.value = 1.0
	_speed_slider.value_changed.connect(func(value: float) -> void: playback.speed = value)
	column.add_child(_labelled("Speed", _speed_slider))
	_prop_pick = OptionButton.new()
	for label: String in ["No props", "Rowboat and oars", "Chopping board and knife",
			"Pot and spoon"]:
		_prop_pick.add_item(label)
	_prop_pick.item_selected.connect(func(index: int) -> void: select_prop(index as Prop))
	column.add_child(_labelled("Props", _prop_pick))
	_ik_check = CheckButton.new()
	_ik_check.text = "Hand IK"
	_ik_check.button_pressed = ik
	_ik_check.toggled.connect(func(on: bool) -> void: set_ik(on))
	column.add_child(_ik_check)
	_compare_check = CheckButton.new()
	_compare_check.text = "Side by side"
	_compare_check.toggled.connect(func(on: bool) -> void: set_compare(on))
	column.add_child(_compare_check)
	var views: HBoxContainer = HBoxContainer.new()
	for view: StringName in [&"front", &"side", &"quarter", &"gameplay"]:
		var button: Button = Button.new()
		button.text = String(view).capitalize()
		button.pressed.connect(set_camera.bind(view))
		views.add_child(button)
	column.add_child(views)
	var sheet_button: Button = Button.new()
	sheet_button.text = "Contact sheet (8 frames)"
	sheet_button.pressed.connect(_on_sheet_pressed)
	column.add_child(sheet_button)
	_status = Label.new()
	_status.text = "Drag to orbit, wheel to zoom."
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)


func _labelled(text: String, control: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(60.0, 0.0)
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _fill_clip_pick() -> void:
	if _clip_pick == null:
		return
	_clip_pick.clear()
	for clip_name: StringName in _clips:
		_clip_pick.add_item(LabClips.label(clip_name, _imported.has(clip_name)))
	var at: int = _clips.find(clip)
	if at >= 0:
		_clip_pick.select(at)


func _refresh_ui() -> void:
	if _kid_pick == null:
		return
	_kid_pick.select(kid_index)
	_prop_pick.select(prop)
	_compare_check.set_pressed_no_signal(compare)
	_ik_check.set_pressed_no_signal(ik)
	# Changing the range can move the slider, which mustn't count as a scrub.
	_scrub_slider.set_block_signals(true)
	_scrub_slider.max_value = maxf(playback.length, 0.001)
	_scrub_slider.set_block_signals(false)
	_scrub_slider.editable = not _any_driven() or compare


func _update_ui() -> void:
	if _play_button == null:
		return
	_play_button.text = "Pause" if playback.playing else "Play"
	_scrub_slider.set_value_no_signal(playback.time)
	_time_label.text = "%.2f / %.2f s   (%.1fx)" % [playback.time, playback.length,
			playback.speed]


func _on_clip_picked(index: int) -> void:
	select_clip(_clips[index])


func _on_sheet_pressed() -> void:
	var path: String = "user://lab/sheet_%s.png" % clip
	await save_sheet(path)
	_status.text = "Saved " + ProjectSettings.globalize_path(path)


# --- Command line ---------------------------------------------------------------------


func _read_options() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--"):
			continue
		var pair: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		found[pair[0]] = pair[1] if pair.size() > 1 else "on"
	return found


# What has to be settled before the stage is built.
func _apply_options(options: Dictionary[String, String]) -> void:
	kid_index = 1 if _option(options, "kid", "boy") == "girl" else 0
	match _option(options, "prop", "none"):
		"rowboat":
			prop = Prop.ROWBOAT
		"board":
			prop = Prop.BOARD
		"pot":
			prop = Prop.POT
	compare = options.has("compare")
	if compare:
		prop = Prop.ROWBOAT
	ik = _option(options, "ik", "on") != "off"
	if options.has("clip"):
		clip = StringName(options["clip"])
	if options.has("speed"):
		playback.speed = float(options["speed"])


func _option(options: Dictionary[String, String], key: String, fallback: String) -> String:
	return options[key] if options.has(key) else fallback


# What needs the stage built.
func _apply_late_options(options: Dictionary[String, String]) -> void:
	if options.has("clip") and not _clips.has(clip):
		push_warning("AnimationLab: no clip called %s" % options["clip"])
	set_camera(StringName(_option(options, "camera", "front")))
	if options.has("at"):
		scrub(float(options["at"]))
	_ui.visible = not options.has("hide-ui")


func _capture(options: Dictionary[String, String]) -> void:
	# Time for the models and the poses to settle.
	for settle: int in 30:
		await get_tree().process_frame
	if options.has("sheet"):
		await save_sheet(options["sheet"], int(_option(options, "frames", "8")),
				int(_option(options, "columns", "4")))
	if options.has("shot"):
		var picture: Image = await capture_picture()
		DirAccess.make_dir_recursive_absolute(String(options["shot"]).get_base_dir())
		picture.save_png(options["shot"])
		print("LAB: ", options["shot"])
	get_tree().quit()


func _title() -> String:
	return "%s  %s  %s%s" % ["girl" if kid_index == 1 else "boy", clip,
			PROP_NAMES[prop], "  compare" if compare else ""]
