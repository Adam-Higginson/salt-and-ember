class_name CreatureFilm
extends Node3D
## Films and measures anything that moves and isn't a person (#1006): the crab, the gulls, the
## briarthorn, the captain, the Hollow. For `tools/anim/motion.py creature`. A window is needed.
## [br][code]godot_console.exe --path . res://scenes/tools/creature_film.tscn --
## BODY OUT_FOLDER MOVES[,MOVES] [Clip,Clip] [options][/code]
## [br]BODY is the scene or model it is seen in, MOVES the files its clips are in (often the
## same one). Each clip becomes CLIP.png, a row each from the front, the side and between them,
## and all of them motion.json and motion.bin as [MotionSampler] writes them.
## [br][code]--every[/code] each frame as its own picture, CLIP/0000.png, front beside side.
## [br][code]--turn=DEGREES[/code] for a model that doesn't face +Z.
## [br][code]--set=NAME:NUMBER[/code] sets something of the body's own first: the Hollow is
## folded away until [code]--set=unfolding:4[/code].
## [br]A body that draws itself (a [code]staged[/code] clip and a [code]staged_at[/code] time)
## is asked to; the bones measured are then those of its moves.

const COLUMNS: int = 8
const CELL: Vector2i = Vector2i(300, 300)
const HALF: Vector2i = Vector2i(540, 960)
const SETTLE: int = 3

var _body: Node3D = null
var _staged: bool = false
var _rig: Skeleton3D = null
var _clips: Dictionary[StringName, Animation] = {}
var _eyes: Array[Camera3D] = []
var _views: Array[SubViewport] = []
var _turn: float = 0.0


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 3 or not ResourceLoader.exists(args[0]):
		push_error("creature_film: needs BODY OUT_FOLDER MOVES, and the body's art")
		get_tree().quit(2)
		return
	var every: bool = args.has("--every")
	var wanted: PackedStringArray = PackedStringArray()
	for option: String in args.slice(3):
		if option.begins_with("--turn="):
			_turn = deg_to_rad(option.trim_prefix("--turn=").to_float())
		elif not option.begins_with("--"):
			wanted = option.split(",", false)
	MotionStage.build(self)
	_body = (load(args[0]) as PackedScene).instantiate() as Node3D
	add_child(_body)
	# The stage's floor is only a picture of one: a body that falls would go through it.
	_body.set_physics_process(false)
	_staged = &"staged" in _body
	for option: String in args:
		if option.begins_with("--set="):
			var said: PackedStringArray = option.trim_prefix("--set=").split(":")
			_body.set(StringName(said[0]), said[1].to_float())
	for file: String in args[2].split(",", false):
		_read(file)
	if _staged:
		_give_moves()
	else:
		_rig = _found(_body, "Skeleton3D") as Skeleton3D
		var own: AnimationPlayer = _found(_body, "AnimationPlayer") as AnimationPlayer
		if own != null:
			own.active = false
	if _rig == null or _clips.is_empty():
		push_error("creature_film: no skeleton, or no clips, in what it was given")
		get_tree().quit(2)
		return
	for view: int in 2 if every else 3:
		_add_view(HALF if every else CELL)
	for frame: int in 20:
		await get_tree().process_frame
	var numbers: PackedFloat32Array = PackedFloat32Array()
	var said: Array[Dictionary] = []
	for clip: StringName in _clips:
		if not wanted.is_empty() and not wanted.has(String(clip)):
			continue
		var length: float = _clips[clip].length
		var frames: int = roundi(length * MotionSampler.FPS) + 1
		said.append({"clip": clip, "found": true, "length": length, "frames": frames,
				"start": numbers.size(), "loops": _clips[clip].loop_mode != Animation.LOOP_NONE})
		var room: AABB = AABB()
		for frame: int in frames:
			_put(clip, minf(frame / MotionSampler.FPS, length))
			numbers.append_array(MotionSampler.pose_of(_rig))
			for bone: int in _rig.get_bone_count():
				var at: Vector3 = _rig.global_transform * _rig.get_bone_global_pose(bone).origin
				room = room.expand(at) if room.has_volume() or frame + bone > 0 else AABB(at, Vector3.ZERO)
		_aim(room, every)
		if every:
			await _film(args[1].path_join(clip), clip, frames)
		else:
			await _sheet(args[1].path_join(String(clip) + ".png"), clip, length)
	_write(args[1], numbers, said)
	get_tree().quit()


func _read(file: String) -> void:
	var source: Node3D = (load(file) as PackedScene).instantiate() as Node3D
	var player: AnimationPlayer = _found(source, "AnimationPlayer") as AnimationPlayer
	if player == null:
		push_warning("creature_film: no clips in %s" % file)
		source.free()
		return
	var names: PackedStringArray = player.get_animation_list()
	for clip: String in names:
		# A file of one clip often calls it something its maker didn't choose.
		var called: String = clip if names.size() > 1 else file.get_file().get_basename()
		_clips[StringName(called)] = player.get_animation(clip)
	if _staged and _rig == null:
		player.active = false
		source.visible = false
		add_child(source)
		_rig = _found(source, "Skeleton3D") as Skeleton3D
	else:
		source.free()


# Puts the moves it was given in place of the body's own, so new ones can be judged on it.
func _give_moves() -> void:
	var own: AnimationPlayer = _found(_body, "AnimationPlayer") as AnimationPlayer
	if own == null:
		push_warning("creature_film: the body keeps its moves to itself: these are its own")
		return
	var library: AnimationLibrary = own.get_animation_library(&"")
	for clip: StringName in _clips:
		if library.has_animation(clip):
			library.remove_animation(clip)
		library.add_animation(clip, _clips[clip])


func _put(clip: StringName, at: float) -> void:
	if _staged:
		_body.set(&"staged", clip)
		_body.set(&"staged_at", at)
	var shot: Animation = _clips[clip]
	for track: int in shot.get_track_count():
		var bone: int = _rig.find_bone(shot.track_get_path(track).get_concatenated_subnames())
		if bone < 0:
			continue
		match shot.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				_rig.set_bone_pose_rotation(bone, shot.rotation_track_interpolate(track, at))
			Animation.TYPE_POSITION_3D:
				_rig.set_bone_pose_position(bone, shot.position_track_interpolate(track, at) \
						* _rig.motion_scale)
			Animation.TYPE_SCALE_3D:
				_rig.set_bone_pose_scale(bone, shot.scale_track_interpolate(track, at))


func _aim(room: AABB, tall: bool) -> void:
	var middle: Vector3 = room.get_center()
	# Skin goes further than the bones do.
	var far: float = (room.size.length() * 0.5 + 0.12) * (3.0 if not tall else 4.6)
	for view: int in _eyes.size():
		var round_: float = _turn + [0.0, PI / 2.0, PI / 4.0][view]
		_eyes[view].look_at_from_position(middle + Vector3(sin(round_), 0.22, cos(round_)) * far, middle)


func _show(clip: StringName, at: float) -> void:
	_put(clip, at)
	for frame: int in SETTLE:
		await RenderingServer.frame_post_draw


func _sheet(path: String, clip: StringName, length: float) -> void:
	var sheet: Image = Image.create_empty(CELL.x * COLUMNS, CELL.y * _views.size(), false,
			Image.FORMAT_RGB8)
	for column: int in COLUMNS:
		await _show(clip, length * column / float(COLUMNS - 1))
		for row: int in _views.size():
			sheet.blit_rect(_picture(row), Rect2i(Vector2i.ZERO, CELL), Vector2i(column, row) * CELL)
	sheet.save_png(path)


func _film(folder: String, clip: StringName, frames: int) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	for frame: int in frames:
		await _show(clip, minf(frame / MotionSampler.FPS, _clips[clip].length))
		var both: Image = Image.create_empty(HALF.x * 2, HALF.y, false, Image.FORMAT_RGB8)
		for half: int in 2:
			both.blit_rect(_picture(half), Rect2i(Vector2i.ZERO, HALF), Vector2i(half * HALF.x, 0))
		both.save_png(folder.path_join("%04d.png" % frame))


func _picture(view: int) -> Image:
	var shot: Image = _views[view].get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	return shot


func _write(folder: String, numbers: PackedFloat32Array, clips: Array[Dictionary]) -> void:
	var words: FileAccess = FileAccess.open(folder.path_join("motion.json"), FileAccess.WRITE)
	var data: FileAccess = FileAccess.open(folder.path_join("motion.bin"), FileAccess.WRITE)
	if words == null or data == null:
		push_error("creature_film: can't write in %s" % folder)
		return
	words.store_string(JSON.stringify({"fps": MotionSampler.FPS,
			"bones": MotionSampler.bones_of(_rig), "clips": clips}))
	data.store_buffer(numbers.to_byte_array())


func _add_view(size: Vector2i) -> void:
	var view: SubViewport = SubViewport.new()
	var eye: Camera3D = MotionStage.eye_in(view, size)
	add_child(view)
	eye.make_current()
	_views.append(view)
	_eyes.append(eye)


static func _found(under: Node, type: String) -> Node:
	var all: Array[Node] = under.find_children("*", type, true, false)
	return all[0] if not all.is_empty() else null
