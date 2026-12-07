class_name CastInspector
extends Node
## Watching characters move in the rehearsal room (#422): the Cast browser's "Watch them move".
## The room ([code]character_compare.gd[/code]) puts the characters in a row, with the reference
## artwork beside them, and hands them to this. You can turn them (drag), come closer (scroll,
## or the Face and Body buttons), and make every one of them do the same thing at once: an
## expression, look somewhere, blink, idle or walk. It drives each face through its
## [FacePerformer] exactly as the rehearsal script does, so what you see is what the game does.

const MOOD_SECONDS: float = 0.25
const MIN_DISTANCE: float = 0.35
const MAX_DISTANCE: float = 8.0
const SPACING: float = 0.9
## Where the camera looks when the whole body is in view.
const BODY_HEIGHT: float = 0.8
const PANEL_SCALE: float = 0.55
## How far ahead of the face a gaze is aimed, and how far aside or up.
const GAZES: Dictionary[String, Vector2] = {
	"left": Vector2(1.0, 0.0), "right": Vector2(-1.0, 0.0),
	"up": Vector2(0.0, 0.8), "down": Vector2(0.0, -0.8),
}

## A point a character's eyes follow, kept in front of its face as it moves.
class GazeTarget extends Marker3D:
	var person: CharacterModel
	var aim: Vector2 = Vector2.ZERO


var _people: Array[CharacterModel] = []
var _performers: Array[FacePerformer] = []
var _camera: Camera3D = null
var _yaw: float = 0.0
var _pitch: float = 0.05
var _distance: float = 3.0
var _target: Vector3 = Vector3(0.0, BODY_HEIGHT, 0.0)
var _targets: Array[GazeTarget] = []
var _status: Label = null


## Puts [param people] in a row (with [param artwork] first, if there is any) and builds the
## controls. [param performers] has each one's face, or null where it has none.
func setup(root: Node3D, camera: Camera3D, people: Array[CharacterModel],
		performers: Array[FacePerformer], labels: PackedStringArray, artwork: Texture2D) -> void:
	_camera = camera
	_camera.fov = 45.0
	_people = people
	_performers = performers
	var slots: int = people.size() + (1 if artwork != null else 0)
	var slot: int = 0
	if artwork != null:
		var picture: Sprite3D = Sprite3D.new()
		picture.texture = artwork
		picture.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		picture.pixel_size = 1.7 / maxf(artwork.get_height(), 1.0)
		picture.position = Vector3(_slot_x(slot, slots), 0.85, 0.0)
		picture.shaded = false
		root.add_child(picture)
		root.add_child(_caption("Reference artwork", Vector3(_slot_x(slot, slots), 1.82, 0.0)))
		slot += 1
	for index: int in people.size():
		people[index].position = Vector3(_slot_x(slot, slots), 0.0, 0.0)
		var called: String = labels[index] if index < labels.size() else ""
		root.add_child(_caption(called, Vector3(_slot_x(slot, slots), 1.82, 0.0)))
		slot += 1
	_make_controls(root)
	frame(false)


func _process(_delta: float) -> void:
	for target: GazeTarget in _targets:
		if is_instance_valid(target.person):
			target.global_position = _gaze_point(target.person, target.aim)


func _unhandled_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		if motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_yaw -= motion.relative.x * 0.0049
			_pitch = clampf(_pitch + motion.relative.y * 0.0035, -1.2, 1.2)
			_aim()
		elif motion.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			_target.y = clampf(_target.y + motion.relative.y * 0.003 * _distance, 0.0, 2.2)
			_aim()
		return
	var wheel: InputEventMouseButton = event as InputEventMouseButton
	if wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP,
			MOUSE_BUTTON_WHEEL_DOWN]:
		_distance = clampf(_distance * (0.9 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP
				else 1.1), MIN_DISTANCE, MAX_DISTANCE)
		_aim()


## Every face does [param mood] (a name from [FaceMoods]).
func set_mood(mood: StringName) -> void:
	for performer: FacePerformer in _performers:
		if performer != null:
			performer.set_mood(mood, 1.0, MOOD_SECONDS)
	_say("Expression: %s%s" % [mood, _unsupported()])


func look(where: String) -> void:
	for index: int in _people.size():
		var performer: FacePerformer = _performers[index]
		if performer == null:
			continue
		if where == "ahead":
			performer.gaze_ahead(MOOD_SECONDS)
			continue
		var target: GazeTarget = GazeTarget.new()
		target.person = _people[index]
		target.aim = GAZES[where]
		add_child(target)
		_targets.append(target)
		target.global_position = _gaze_point(_people[index], GAZES[where])
		performer.gaze_at(target, MOOD_SECONDS)
	_say("Looking %s" % where)


func blink() -> void:
	for performer: FacePerformer in _performers:
		if performer != null:
			performer.blink()
	_say("Blink")


## Everyone plays [param clip] ("Idle" or "Walk") and keeps playing it.
func move(clip: StringName) -> void:
	var played: bool = true
	for person: CharacterModel in _people:
		played = person.direct(clip, &"loop") and played
	_say("%s%s" % [clip, "" if played else " (a character has no such move)"])


## The moves to offer: Idle and Walk, then every clip any of [param people] has from a clip
## file made for it (under [code]characters/NAME/clips/[/code], candidate or approved: the
## animation artist's, #426), so a new clip can be watched before it is approved.
static func moves_of(people: Array[CharacterModel]) -> PackedStringArray:
	var words: PackedStringArray = PackedStringArray(["Idle", "Walk"])
	for person: CharacterModel in people:
		if person.parts_override == null:
			continue
		for clip: StringName in person.parts_override.whole_clips:
			var path: String = person.parts_override.whole_clips[clip]
			if "/clips/" in path and not words.has(String(clip)):
				words.append(String(clip))
	return words


## The camera close on the faces, or back for the whole body.
func frame(close: bool) -> void:
	var height: float = 0.0
	for person: CharacterModel in _people:
		height = maxf(height, _head_y(person))
	_target.y = height if close else BODY_HEIGHT
	_distance = _close_distance() if close else maxf(2.6, _fit_distance() * 1.2)
	_aim()


## Near enough for faces, but never so near that a character at the edge falls off screen.
func _close_distance() -> float:
	return maxf(1.0, _fit_distance())


## How far back the camera must be for every slot to be in view side to side.
func _fit_distance() -> float:
	var size: Vector2 = _camera.get_viewport().get_visible_rect().size
	var aspect: float = size.x / maxf(size.y, 1.0)
	var half_span: float = (_people.size() * 0.5) * SPACING + 0.4
	return half_span / (tan(deg_to_rad(_camera.fov) * 0.5) * aspect)


func _aim() -> void:
	var offset: Vector3 = Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch))
	_camera.global_position = _target + offset * _distance
	_camera.look_at(_target)


func _make_controls(root: Node3D) -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	root.add_child(layer)
	var panel: PanelContainer = PanelContainer.new()
	layer.scale = Vector2(PANEL_SCALE, PANEL_SCALE)
	layer.add_child(panel)
	_dock_at_bottom.call_deferred(panel)
	var column: VBoxContainer = VBoxContainer.new()
	panel.add_child(column)
	_status = Label.new()
	_status.text = "Drag to turn · scroll to zoom · right-drag to raise or lower"
	column.add_child(_status)
	_row(column, "Expression", FaceMoods.NAMES, func(word: String) -> void:
			set_mood(StringName(word)))
	_row(column, "Look", PackedStringArray(["ahead", "left", "right", "up", "down"]),
			func(word: String) -> void: look(word))
	_row(column, "Move", moves_of(_people), func(word: String) -> void:
			move(StringName(word)))
	var more: HBoxContainer = HBoxContainer.new()
	column.add_child(more)
	_button(more, "Blink", blink)
	_button(more, "Face", frame.bind(true))
	_button(more, "Body", frame.bind(false))
	_button(more, "Close", get_tree().quit)


# Along the bottom, clear of the faces; the layer's scale is why the size is divided.
func _dock_at_bottom(panel: Control) -> void:
	var size: Vector2 = panel.get_viewport().get_visible_rect().size / PANEL_SCALE
	panel.position = Vector2(8.0, size.y - panel.size.y - 8.0)


func _button(into: Container, title: String, action: Callable) -> void:
	var button: Button = Button.new()
	button.text = title
	button.pressed.connect(action)
	into.add_child(button)


func _row(column: VBoxContainer, title: String, words: PackedStringArray, action: Callable) -> void:
	var line: HBoxContainer = HBoxContainer.new()
	column.add_child(line)
	var heading: Label = Label.new()
	heading.text = title
	heading.custom_minimum_size.x = 80.0
	line.add_child(heading)
	for word: String in words:
		var button: Button = Button.new()
		button.text = word
		button.pressed.connect(action.bind(word))
		line.add_child(button)


func _say(text: String) -> void:
	if _status != null:
		_status.text = text


# Which characters can't do the expression asked, for the status line.
func _unsupported() -> String:
	var none: PackedStringArray = PackedStringArray()
	for index: int in _people.size():
		if _performers[index] == null:
			none.append("a character has no face to move")
			break
	return "" if none.is_empty() else " (%s)" % ", ".join(none)


func _gaze_point(person: CharacterModel, aim: Vector2) -> Vector3:
	return Vector3(person.global_position.x - aim.x, _head_y(person) + aim.y, person.global_position.z - 2.0)


func _head_y(person: CharacterModel) -> float:
	var rig: Skeleton3D = person.skeleton
	var head: int = rig.find_bone(&"Head") if rig != null else -1
	if head < 0:
		return 1.5
	return rig.to_global(rig.get_bone_global_pose(head).origin).y + 0.07


func _slot_x(slot: int, slots: int) -> float:
	# The camera looks from the front, so the row runs the other way to read left to right.
	return -(slot - (slots - 1) * 0.5) * SPACING


func _caption(text: String, where: Vector3) -> Label3D:
	var label: Label3D = Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.0011
	label.no_depth_test = true
	label.outline_size = 8
	label.position = where
	return label
