extends Node3D
## Somebody outside the twins' bedroom on the storm night (#834): the shut door,
## their steps along the landing, their light coming in underneath, and the door
## opening. It is only Nell, and nothing here says so.

const NightStage = preload("res://scripts/night/night_stage.gd")
const CREAK: AudioStream = preload("res://assets/audio/ui/wood.wav")
const BOARD: AudioStream = preload("res://assets/audio/combat/impactWood_light_004.ogg")
const CATCH: AudioStream = preload("res://assets/audio/ui/click_002.wav")
const GLOW: Shader = preload("res://shaders/door_glow.gdshader")
## The foot of the shut door, in the middle, on the room's side.
const DOORWAY: Vector3 = Vector3(-1.58, 3.645, -1.2)
const WIDTH: float = 1.29
## The stairs, the head of them and the last board before the door.
const STEPS: Array[Vector3] = [
	Vector3(-3.0, 2.6, 2.6), Vector3(-1.9, 3.6, 2.6), Vector3(-1.6, 3.6, 0.9),
]

var stage: NightStage
var _door: Node3D
var _ring: Node3D
var _open: float
var _glows: Array[ShaderMaterial] = []
var _panes: Array[MeshInstance3D] = []


## Shuts the bedroom door in [param house].
func shut(house: Node3D, on: NightStage) -> void:
	stage = on
	house.add_child(self)
	_door = house.get_node(^"Upstairs/TwinsDoor") as Node3D
	_ring = _door.get_node(^"Leaf/InnerRing") as Node3D
	_open = _door.rotation.y
	# Nobody leaves the lanterns burning up here at night.
	var upstairs: Node = house.get_node(^"Upstairs")
	for lantern: Node in upstairs.find_children("*", "Lantern", true, false):
		(lantern as Lantern).set_glow(0.0)
	for flame: Node in upstairs.get_node(^"Practicals").get_children():
		if flame.name.contains("LanternFlame") or flame.name.contains("LanternCore"):
			(flame as Node3D).hide()
	_door.rotation.y = 0.0
	# Over the floor, and up the far side of the door, where it shows through
	# the gaps between the planks.
	_pane(Vector2(WIDTH, 1.5), DOORWAY + Vector3(0, 0.03, -0.75), Vector3(-PI / 2, 0, 0))
	_pane(Vector2(WIDTH, 1.9), DOORWAY + Vector3(0, 0.95, 0.16), Vector3(0, 0, PI))


func _pane(size: Vector2, at: Vector3, turned: Vector3) -> void:
	var sheet: QuadMesh = QuadMesh.new()
	sheet.size = size
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = GLOW
	sheet.material = paint
	var pane: MeshInstance3D = MeshInstance3D.new()
	pane.mesh = sheet
	pane.position = at
	pane.rotation = turned
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	_glows.append(paint)
	_panes.append(pane)


## One step on a board that gives, [param which] of [constant STEPS] along.
func step(which: int, db: float) -> void:
	_sound(BOARD, STEPS[which], db - 7.0, randf_range(0.4, 0.46))
	await _wait(0.16)
	_sound(CREAK, STEPS[which], db, randf_range(0.4, 0.5))


## The light comes along the landing, and stops.
func light_comes(seconds: float) -> void:
	var come: Tween = create_tween().set_parallel()
	come.tween_method(_shine, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)
	come.tween_method(_lamp_at, 0.12, 0.5, seconds).set_trans(Tween.TRANS_SINE)
	await come.finished


## Two feet stop outside, one and then the other.
func feet_stop() -> void:
	for glow: ShaderMaterial in _glows:
		glow.set_shader_parameter(&"feet", Vector2(0.41, 0.41))
	create_tween().tween_method(_stand, 0.0, 1.0, 0.22)
	_sound(BOARD, STEPS[2], -9.0, 0.5)
	await _wait(0.75)
	create_tween().tween_method(func(at: float) -> void:
		for glow: ShaderMaterial in _glows:
			glow.set_shader_parameter(&"feet", Vector2(0.41, at)), 0.41, 0.6, 0.3)
	_sound(BOARD, STEPS[2], -11.0, 0.46)
	await _wait(0.3)


## The ring turns over by itself, and the catch lifts.
func turn_ring() -> void:
	var turn: Tween = create_tween()
	turn.tween_property(_ring, "rotation:z", 0.5, 0.9).set_trans(Tween.TRANS_SINE)
	turn.tween_interval(0.35)
	turn.tween_property(_ring, "rotation:z", 1.05, 0.5).set_trans(Tween.TRANS_SINE)
	_sound(CREAK, DOORWAY + Vector3.UP, -13.0, 0.8)
	await turn.finished
	_sound(CATCH, DOORWAY + Vector3.UP, -2.0, 0.55)


## The door goes back into the dark of the landing, slower than anyone opens one.
func open(seconds: float) -> void:
	var dim: Tween = create_tween()
	dim.tween_method(_shine, 1.0, 0.0, 0.5)
	dim.tween_callback(_hide_panes)
	var swing: Tween = create_tween()
	swing.tween_property(_door, "rotation:y", _open * 0.16, seconds * 0.3) \
			.set_trans(Tween.TRANS_SINE)
	swing.tween_interval(seconds * 0.12)
	swing.tween_property(_door, "rotation:y", _open, seconds * 0.58).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(_ring, "rotation:z", 0.0, 0.3)
	for part: float in [0.02, 0.2, 0.46, 0.62, 0.8]:
		get_tree().create_timer(seconds * part, false).timeout.connect(
				_sound.bind(CREAK, DOORWAY + Vector3.UP, -5.0, randf_range(0.34, 0.5)))
	await swing.finished


## Whoever it is has no colours until they lift the lamp: a shape, and that's all.
func in_shadow(who: Node3D) -> StandardMaterial3D:
	var dark: StandardMaterial3D = StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color = Color(0.01, 0.012, 0.025, 0.93)
	for part: Node in who.find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).material_overlay = dark
	return dark


## Takes [method in_shadow] off again.
func out_of_shadow(who: Node3D, dark: StandardMaterial3D, seconds: float) -> void:
	var lift: Tween = create_tween()
	lift.tween_property(dark, "albedo_color:a", 0.0, seconds)
	await lift.finished
	for part: Node in who.find_children("*", "GeometryInstance3D", true, false):
		var drawn: GeometryInstance3D = part as GeometryInstance3D
		if drawn.material_overlay == dark:
			drawn.material_overlay = null


func _exit_tree() -> void:
	if is_instance_valid(_door):
		_door.rotation.y = _open


func _hide_panes() -> void:
	for pane: MeshInstance3D in _panes:
		pane.hide()


func _shine(much: float) -> void:
	for i: int in _glows.size():
		_glows[i].set_shader_parameter(&"light", much * (1.7 if i == 0 else 1.6))


func _lamp_at(across: float) -> void:
	for glow: ShaderMaterial in _glows:
		glow.set_shader_parameter(&"lamp", across)


func _stand(much: float) -> void:
	for glow: ShaderMaterial in _glows:
		glow.set_shader_parameter(&"standing", much)


func _sound(clip: AudioStream, at: Vector3, db: float, pitch: float) -> void:
	stage.sound_at(clip, at, db, pitch)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout
