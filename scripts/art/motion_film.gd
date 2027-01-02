class_name MotionFilm
extends Node3D
## Photographs a character's clips so the acting can be judged (#1006), for
## `tools/anim/motion.py`. Six cameras at once: the whole body from the front and from the
## side, and close to each hand and each foot. Not headless: a headless run draws nothing.
## [br][code]godot_console.exe --path . res://scenes/tools/motion_film.tscn --
## res://data/characters/cast/ada.tres OUT_FOLDER Clip,Clip [options][/code]
## [br]Each clip becomes CLIP.png: a row for each camera, a column for each moment.
## [br][code]--at=SECONDS[/code] every frame round that moment, instead of the whole clip;
## [br][code]--every[/code] each frame of the clip as its own picture, CLIP/0000.png, front
## beside side: `motion.py video` makes a film of them;
## [br][code]--close=LeftHand,RightHand[/code] with [code]--every[/code], those two up close
## in place of the front and the side;
## [br][code]--thing=LeftHand:0.086,0.06:1,-0.25,-0.1:0.05,0.13[/code] a plain round thing in that
## hand, so a grip can be judged: its middle along the hand and out from the palm, the way its
## foot points, its radius and its height, in metres;
## [br][code]--hands=LeftHand:1.2,RightHand:0.4[/code] each of those hands at that moment,
## large, square on to its back, its palm and its thumb's side, whichever way it is turned.
## [br][code]--faces[/code] their face in the clip's first moment: at rest, shut-eyed, speaking
## and in each mood, from the front and from beside.

const COLUMNS: int = 8
const CELL: Vector2i = Vector2i(240, 300)
## The pictures of [code]--every[/code], one camera's half: tall, for a phone.
const HALF: Vector2i = Vector2i(540, 960)
## [code]--hands[/code]: the size of each picture, and how many sides of a hand there are.
const HAND_CELL: Vector2i = Vector2i(420, 420)
const FACE_CELL: int = 420
const HAND_SIDES: int = 3
## How far in front of a hand's middle still belongs to the hand, in metres.
const HAND_ROOM: float = 0.09
## Frames a pose is given to reach the picture.
const SETTLE: int = 3
## How high the head's bone is on somebody the cameras frame as they are, in metres.
const CHILD_HEAD: float = 1.15
const CLOSE: PackedStringArray = ["LeftHand", "RightHand", "LeftFoot", "RightFoot"]

var _person: CharacterModel = null
var _eyes: Array[Camera3D] = []
var _sun: DirectionalLight3D = null
var _close: PackedStringArray = PackedStringArray()
var _views: Array[SubViewport] = []
# How far back the body cameras stand, so that a tall person's head and lifted arms are in the picture.
var _size: float = 1.0
# The way they face as the clip starts, which the body cameras keep to.
var _ahead: Vector3 = Vector3.BACK


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var parts: CharacterParts = load(args[0]) as CharacterParts if args.size() > 2 else null
	if parts == null or not parts.is_whole():
		push_error("motion_film: needs PARTS OUT_FOLDER CLIPS, for a whole character with its art")
		get_tree().quit(2)
		return
	var every: bool = args.has("--every")
	var around: float = -1.0
	for option: String in args:
		if option.begins_with("--at="):
			around = option.trim_prefix("--at=").to_float()
	var hands: PackedStringArray = PackedStringArray()
	for option: String in args:
		if option.begins_with("--hands="):
			hands = option.trim_prefix("--hands=").split(",", false)
		elif option.begins_with("--close="):
			_close = option.trim_prefix("--close=").split(",", false)
	_sun = MotionStage.build(self)
	_person = CharacterModel.new()
	_person.parts_override = parts
	add_child(_person)
	for view: int in 2 if every else HAND_SIDES if not hands.is_empty() else 2 + CLOSE.size():
		_add_view(HALF if every else HAND_CELL if not hands.is_empty() else CELL)
	for frame: int in 20:
		await get_tree().process_frame
	for option: String in args:
		if option.begins_with("--thing="):
			_put_in_hand(option.trim_prefix("--thing=").split(":"))
	for clip: String in args[2].split(",", false):
		var length: float = _person.clip_length(StringName(clip))
		if length <= 0.0:
			push_warning("motion_film: no clip %s" % clip)
			continue
		_person.hold(StringName(clip), 0.0)
		await get_tree().process_frame
		_size = maxf(1.0, _head_height() / CHILD_HEAD)
		_ahead = _facing()
		# Over the front camera's shoulder.
		_sun.rotation = Vector3(deg_to_rad(-40.0), atan2(_ahead.x, _ahead.z) + 0.5, 0.0)
		if args.has("--faces"):
			await _faces(args[1].path_join("faces.png"), StringName(clip))
		elif not hands.is_empty():
			await _hands(args[1].path_join(clip + "_hands.png"), StringName(clip), hands, length)
		elif every:
			await _film_all(args[1].path_join(clip), StringName(clip), length)
		else:
			await _sheet(args[1].path_join(clip + ".png"), StringName(clip),
					moments(length, around))
	get_tree().quit()


## The moments of a clip to photograph: spread across it, or, with [param around] in
## seconds, one frame apart with that moment in the middle.
static func moments(length: float, around: float = -1.0) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for column: int in COLUMNS:
		var at: float = length * column / float(COLUMNS - 1)
		if around >= 0.0:
			at = around + (column - COLUMNS / 2.0 + 1.0) / MotionSampler.FPS
		# A hair short of the end, or a clip that loops would show its start again.
		out.append(clampf(at, 0.0, length - 0.0001))
	return out


func _sheet(path: String, clip: StringName, when: PackedFloat32Array) -> void:
	var sheet: Image = Image.create_empty(CELL.x * when.size(), CELL.y * _views.size(), false,
			Image.FORMAT_RGB8)
	for column: int in when.size():
		await _show(clip, when[column])
		for row: int in _views.size():
			var shot: Image = _views[row].get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(column, row) * CELL)
	sheet.save_png(path)


# A row for each hand asked for: its back, its palm, its thumb's side.
func _hands(path: String, clip: StringName, asked: PackedStringArray, length: float) -> void:
	var sheet: Image = Image.create_empty(HAND_CELL.x * HAND_SIDES, HAND_CELL.y * asked.size(),
			false, Image.FORMAT_RGB8)
	for row: int in asked.size():
		var hand: String = asked[row].get_slice(":", 0)
		_person.hold(clip, clampf(asked[row].get_slice(":", 1).to_float(), 0.0, length - 0.0001))
		await get_tree().process_frame
		var side: String = hand.trim_suffix("Hand")
		var wrist: Vector3 = _place(hand)
		var along: Vector3 = _place(side + "MiddleProximal") - wrist
		var thumb: Vector3 = (_place(side + "IndexProximal") - _place(side + "LittleProximal")).normalized()
		var palm: Vector3 = along.cross(thumb).normalized() * (1.0 if side == "Left" else -1.0)
		var middle: Vector3 = wrist + along * 1.3
		var from: Array[Vector3] = [-palm, palm, thumb]
		for view: int in HAND_SIDES:
			_eyes[view].look_at_from_position(middle + from[view] * 0.42, middle, along.normalized())
			# Nothing nearer than the hand is drawn, so a leg or a pouch can't hide it.
			_eyes[view].near = 0.42 - HAND_ROOM
			_sun.look_at_from_position(Vector3.ZERO, -from[view] - along.normalized() * 0.5)
			for frame: int in SETTLE:
				await RenderingServer.frame_post_draw
			var shot: Image = _views[view].get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, HAND_CELL), Vector2i(view, row) * HAND_CELL)
	sheet.save_png(path)


# A column for each look the face has, front over three-quarter.
func _faces(path: String, clip: StringName) -> void:
	var looks: Array[StringName] = [&"", ShapeFace.BLINK_SHAPE, ShapeFace.SPEECH_SHAPE]
	looks.append_array(ShapeFace.MOODS.values())
	var sheet: Image = Image.create_empty(FACE_CELL * looks.size(), FACE_CELL * 2, false,
			Image.FORMAT_RGB8)
	_person.hold(clip, 0.0)
	await get_tree().process_frame
	var own: Node = _person.get_node_or_null("Face")
	if own != null:
		own.set_process(false)
	var middle: Vector3 = (_place("LeftEye") + _place("RightEye")) * 0.5 + Vector3.DOWN * 0.035
	for view: int in 2:
		_views[view].size = Vector2i(FACE_CELL, FACE_CELL)
		_eyes[view].near = 0.01
	_look(0, middle + _ahead * 0.52, middle)
	_look(1, middle + _ahead.rotated(Vector3.UP, 0.85) * 0.52, middle)
	for column: int in looks.size():
		for child: Node in _person.skeleton.get_children():
			var skin: MeshInstance3D = child as MeshInstance3D
			if skin == null:
				continue
			for look: StringName in looks:
				var at: int = skin.find_blend_shape_by_name(look) if look != &"" else -1
				if at >= 0:
					skin.set_blend_shape_value(at, 1.0 if look == looks[column] else 0.0)
		for frame: int in SETTLE:
			await RenderingServer.frame_post_draw
		for view: int in 2:
			var shot: Image = _views[view].get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i(0, 0, FACE_CELL, FACE_CELL), Vector2i(column, view) * FACE_CELL)
	sheet.save_png(path)


func _film_all(folder: String, clip: StringName, length: float) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	for frame: int in roundi(length * MotionSampler.FPS) + 1:
		await _show(clip, minf(frame / MotionSampler.FPS, length - 0.0001))
		var both: Image = Image.create_empty(HALF.x * 2, HALF.y, false, Image.FORMAT_RGB8)
		for half: int in 2:
			var shot: Image = _views[half].get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			both.blit_rect(shot, Rect2i(Vector2i.ZERO, HALF), Vector2i(half * HALF.x, 0))
		both.save_png(folder.path_join("%04d.png" % frame))


# How high the head's bone is when they stand straight.
func _head_height() -> float:
	var rig: Skeleton3D = _person.skeleton
	var head: int = rig.find_bone("Head")
	return (rig.global_transform * rig.get_bone_global_rest(head)).origin.y if head >= 0 else 0.0


func _show(clip: StringName, at: float) -> void:
	_person.hold(clip, at)
	var hips: Vector3 = _place("Hips")
	# The body cameras follow across the floor only, so a rise or a fall still shows.
	var body: Vector3 = Vector3(hips.x, 0.75 * _size, hips.z)
	_look(0, body + (_ahead * 3.3 + Vector3.UP * 0.25) * _size, body)
	_look(1, body + (_ahead.cross(Vector3.DOWN) * 3.3 + Vector3.UP * 0.25) * _size, body)
	for near: int in mini(_close.size(), 2):
		var side: float = 1.0 if _close[near].begins_with("Left") else -1.0
		var to: Vector3 = _place(_close[near])
		_look(near, to + _facing() * 0.75 + Vector3.UP.cross(_facing()) * 0.28 * side
				+ Vector3.UP * 0.12, to)
	var ahead: Vector3 = _facing()
	for near: int in _eyes.size() - 2:
		var joint: Vector3 = _place(CLOSE[near])
		var way: float = 1.0 if near % 2 == 0 else -1.0
		# From outside the body, so it never hides them; a foot from low down, where a gap shows.
		var out: Vector3 = Vector3.UP.cross(ahead) * way
		out = out * 0.55 + ahead * 0.4 + Vector3.UP * 0.12 if near < 2 \
				else out * 0.75 + ahead * 0.25 + Vector3.UP * 0.1
		_look(near + 2, joint + out, joint)
	for frame: int in SETTLE:
		await RenderingServer.frame_post_draw


# Something round for a hand to hold, said as the class's own words have it.
func _put_in_hand(said: PackedStringArray) -> void:
	var middle: PackedFloat64Array = said[1].split_floats(",")
	var foot: PackedFloat64Array = said[2].split_floats(",")
	var size: PackedFloat64Array = said[3].split_floats(",")
	var on: BoneAttachment3D = BoneAttachment3D.new()
	_person.skeleton.add_child(on)
	on.bone_name = said[0]
	var round_thing: CylinderMesh = CylinderMesh.new()
	round_thing.top_radius = size[0]
	round_thing.bottom_radius = size[0]
	round_thing.height = size[1]
	var leather: StandardMaterial3D = StandardMaterial3D.new()
	leather.albedo_color = Color(0.32, 0.42, 0.46)
	round_thing.material = leather
	var thing: MeshInstance3D = MeshInstance3D.new()
	thing.mesh = round_thing
	on.add_child(thing)
	var up: Vector3 = -Vector3(foot[0], foot[1], foot[2]).normalized()
	thing.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), Vector3(0.0, middle[0], middle[1]))


# The way the hips face, along the floor.
func _facing() -> Vector3:
	var across: Vector3 = _place("LeftUpperLeg") - _place("RightUpperLeg")
	across.y = 0.0
	return across.cross(Vector3.UP).normalized() if across.length() > 0.01 else Vector3.BACK


func _place(bone: String) -> Vector3:
	var rig: Skeleton3D = _person.skeleton
	var at: int = rig.find_bone(bone)
	return rig.global_transform * rig.get_bone_global_pose(at).origin if at >= 0 else Vector3.UP


func _look(view: int, from: Vector3, at: Vector3) -> void:
	_eyes[view].look_at_from_position(from, at)


func _add_view(size: Vector2i) -> void:
	var view: SubViewport = SubViewport.new()
	var eye: Camera3D = MotionStage.eye_in(view, size)
	add_child(view)
	eye.make_current()
	_views.append(view)
	_eyes.append(eye)
