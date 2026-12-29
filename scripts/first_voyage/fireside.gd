extends Node3D
## A seated view. Keep the player's real position for saving and for standing up.
signal left()
signal serve_requested()
signal changed()

const Board = preload("res://scripts/first_voyage/fire_board.gd")
const Broth = preload("res://scripts/first_voyage/camp_broth.gd")
const WOOD: AudioStream = preload("res://assets/audio/ui/wood.wav")

var board := Board.new()
var meal: Broth
var heat: float = 1.0
var camera := Camera3D.new()
var _hands := HandCooking.new()
var _body: Node3D
var _rest: Transform3D
var _left := Marker3D.new()
var _right := Marker3D.new()
var _rig: Skeleton3D
var _grip: Marker3D
var _wrist: int = -1
var _blade_home: Vector3 = Board.KNIFE
var _edging: float = 0.0
var _back: Camera3D
var _player: Player3D
var _hud: CanvasLayer
var _layer := CanvasLayer.new()
var _label := Label.new()
var _voice := AudioStreamPlayer.new()
var _close: bool = false
var _served: bool = false
var _stroke: int = 0
var _slide: float = 0.0
var _ladle: float = 0.0
var _swing: float = 0.0
var _pouring: bool = false
var _stir: float = 0.0
var _taste: float = 0.0
var _beat: float = 0.0
var _exited: bool = false


func begin(hero: Player3D, food: Broth) -> void:
	meal = food
	_player = hero
	_back = get_viewport().get_camera_3d()
	_player.controls_enabled = false
	_player.camera_rig.set_process_unhandled_input(false)
	_player.hide()
	_hud = _player.get_parent().get_node_or_null("Hud3D") as CanvasLayer
	if _hud != null:
		_hud.hide()
	add_child(board)
	board.build()
	_body = hero.get_node(^"Model") as Node3D
	_rest = _body.transform
	add_child(_hands)
	add_child(_left)
	add_child(_right)
	_hands._hold(hero, true, _left, Vector3.ZERO, Vector3.FORWARD, Vector3.DOWN, Vector3(14, 15, 10))
	_grip = _hands._hold(hero, false, _right, Vector3.ZERO,
			Vector3(0, -0.48, -0.877), Vector3.LEFT, HandHold.FIST)
	if _grip != null:
		var model := hero.get_node(^"Model/Character") as CharacterModel
		_rig = model.skeleton
		_wrist = _rig.find_bone(model.bone_name("hand_r"))
		_rig.skeleton_updated.connect(_follow_hand)
	board.knife.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.near = 0.025
	camera.fov = 48
	camera.position = Vector3(-0.25, 1.119, 1.68)
	camera.look_at(to_global(Vector3(0, 0.81, 0.26)))
	camera.make_current()
	add_child(_voice)
	_layer.layer = 96
	add_child(_layer)
	_layer.add_child(_label)
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.offset_top = -38
	_label.offset_bottom = -13
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color("fff1c9"))
	var card := StyleBoxFlat.new()
	card.bg_color = Color("351f18e6")
	card.set_corner_radius_all(12)
	card.content_margin_left = 14
	card.content_margin_right = 14
	card.content_margin_top = 4
	card.content_margin_bottom = 4
	_label.add_theme_stylebox_override("normal", card)
	_close = meal.cuts > 0
	_process(0.0)


func _sound(clip: AudioStream, pitch: float = 1.0) -> void:
	_voice.stream = clip
	_voice.volume_db = -9
	_voice.pitch_scale = pitch
	_voice.play()


# The rendered wrist can fall short of its target. Keep the handle in the
# palm after the skeleton has applied the reach, as HandCooking does for a pan.
func _follow_hand() -> void:
	if _wrist < 0 or not is_inside_tree() or not _rig.is_inside_tree() \
			or not _player.visible or not is_instance_valid(_grip) or not _grip.is_inside_tree():
		return
	var wrist: Vector3 = _rig.global_transform * _rig.get_bone_global_pose(_wrist).origin
	var lie: Basis = _grip.global_basis.orthonormalized()
	var palm: Vector3 = wrist + lie.y * 0.075 + lie.z * 0.03
	board.knife.position = _blade_home + global_basis.inverse() * (palm - _grip.global_position)


func stand_up() -> void:
	if _exited:
		return
	_exited = true
	if _rig != null:
		_rig.skeleton_updated.disconnect(_follow_hand)
	_hands._let_go()
	_body.transform = _rest
	_body.reset_physics_interpolation()
	_back.make_current()
	_player.show()
	_player.camera_rig.set_process_unhandled_input(true)
	_player.controls_enabled = true
	if _hud != null:
		_hud.show()
	left.emit()


func _input(event: InputEvent) -> void:
	if _exited or event is InputEventMouseMotion or get_tree().paused:
		return
	if event.is_action_released(&"interact") and _pouring:
		_pouring = false
		changed.emit()
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_back"):
		stand_up()
	elif event.is_action_pressed(&"interact"):
		use()
	elif _close and not _served and event.is_action_pressed(&"use_tool"):
		if meal.heating:
			_stir = 1.1
			_sound(HandCooking.PLOP)
		elif not meal.seasoned:
			meal.seasoned = true
			_sound(WOOD, 1.5)
			changed.emit()
	elif meal.heating and event.is_action_pressed(&"jump"):
		_taste = 1.5
		_sound(HandCooking.PLOP, 1.3)
	get_viewport().set_input_as_handled()


func use() -> void:
	if _exited or _ladle > 0 or _swing > 0 or _slide > 0:
		return
	if _served:
		stand_up()
	elif not _close:
		_close = true
	elif not meal.prepared():
		_stroke = meal.cuts
		_swing = 0.55
	elif meal.water < 1.0:
		_pouring = true
	elif not meal.heating:
		_slide = 0.65
		meal.slide_in()
		_sound(HandCooking.PLOP)
		changed.emit()
	elif not meal.ready():
		_beat = 1.8
		_sound(preload("res://assets/audio/reef/bubbles_2.wav"))
	else:
		_ladle = 1.6
		_served = true
		serve_requested.emit()


func _process(delta: float) -> void:
	if _exited or meal == null:
		return
	_stir = maxf(0, _stir - delta)
	_taste = maxf(0, _taste - delta)
	_beat = maxf(0, _beat - delta)
	heat = 1.85 if _beat > 0 and not meal.ready() else 1.0
	_ladle = maxf(0.0, _ladle - delta)
	_slide = maxf(0.0, _slide - delta)
	var high: bool = meal.heating or meal.water >= 1 or _pouring or board.tilt > 0
	var eye := Vector3(-0.25, 1.119, 1.68)
	var aim := Vector3(0, 0.81, 0.26)
	if _close and (not _served or _ladle > 0):
		eye = Vector3(0, 1.87, 0.85) if high else Vector3(-0.06, 1.145, 1.306)
		aim = Vector3(0, 0.61, 0.295) if high else Vector3(-0.05, 0.742, 0.46)
	var weight: float = 1.0 - exp(-delta * 5.6)
	camera.position = camera.position.lerp(eye, weight)
	var target: Basis = Basis.looking_at(aim - eye)
	camera.basis = camera.basis.slerp(target, weight)
	if _swing > 0:
		var last: float = _swing
		_swing = maxf(0, _swing - delta)
		if last > 0.19 and _swing <= 0.19:
			meal.cut()
			_sound(WOOD, 0.85 + meal.cuts * 0.11)
			changed.emit()
	# The knife stays over the board until we reach for the jug.
	var raised: float = sin(PI * (0.55 - _swing) / 0.36) if _swing > 0.19 else 0.0
	var cutting: bool = _close and not high and not _served
	_edging = move_toward(_edging, 1.0 if cutting else 0.0, delta * 2.8)
	var across: float = smoothstep(0.0, 1.0, _edging)
	var point := Vector3(0.045 - 0.06 * _stroke, 0.656, 0.66)
	var height: float = 0.085 * raised * raised + 0.032 * (1.0 - smoothstep(0.0, 0.19, _swing))
	if _swing > 0.36:
		height += 0.032 * smoothstep(0.36, 0.55, _swing)
	_blade_home = _blade_home.lerp(Board.KNIFE.lerp(point, across), 1.0 - exp(-delta * 14))
	_blade_home.y = lerpf(Board.KNIFE.y, point.y + height, across)
	board.knife.position = _blade_home
	board.knife.rotation = Vector3(-1.5 * (1.0 - across), -1.61, 0)
	_player.visible = cutting and camera.position.distance_to(eye) < 0.037
	_body.global_transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.04, -0.393, 1.07))
	_left.position = Vector3(-0.32, 0.665, 0.653)
	_right.rotation = Vector3(0.31, 0.45, 0.0)
	_right.position = board.knife.position + Vector3(-0.019, 0.021, 0.088)
	camera.near = 0.562 if _player.visible else 0.025
	if _pouring and board.tilt > 0.86:
		if not _voice.playing or _voice.stream != HandCooking.TRICKLE:
			_sound(HandCooking.TRICKLE)
		meal.pour(delta * 0.8)
		if meal.water >= 1.0:
			_pouring = false
			changed.emit()
	elif not _pouring and _voice.stream == HandCooking.TRICKLE:
		_voice.stop()
	board.arrange(meal, delta, _pouring, _stir > 0, _served)
	if _slide > 0:
		var fillet: Node3D = board.fish.back()
		var t: float = 1.0 - _slide / 0.65
		fillet.show()
		fillet.position = Vector3(-0.13, 0.607, 0.61).lerp(Vector3(0, 0.63, 0), t)
		fillet.position.y += 0.21 * sin(PI * t)
	if _ladle > 0:
		var portion: int = 0 if _ladle > 0.8 else 1
		var phase: float = (1.6 - _ladle) / 0.8 - portion
		board.spoon.show()
		board.liquid.show()
		var to_bowl: float = smoothstep(0.0, 0.63, phase) * (1.0 - smoothstep(0.7, 1.0, phase))
		board.spoon.position = Vector3(0.04, 0.62, 0).lerp(board.bowls[portion].position, to_bowl)
		board.spoon.position.y += 0.18 * sin(PI * phase)
		board.spoon.rotation.z = -to_bowl * 0.95
		board.bowls[portion].visible = phase > 0.65
		if portion == 0:
			board.bowls[1].hide()
	_label.visible = _ladle <= 0 and _slide <= 0
	_label.text = _words()
	_label.reset_size()
	_label.offset_left = -_label.size.x * 0.5
	_label.offset_right = -_label.offset_left


func _words() -> String:
	var use_key: String = InputGlyphs.name_of(&"interact")
	var other: String = InputGlyphs.name_of(&"use_tool")
	if _served:
		return "%s  Share with Clem" % use_key
	if not _close:
		return "%s  Prepare fish" % use_key
	if _taste > 0 and not meal.ready():
		return "Almost there…" if meal.progress() > 0.5 else "Still tastes like water…"
	if meal.ready():
		return "%s  Ladle while golden" % use_key if meal.golden() else "%s  Ladle the broth" % use_key
	if meal.heating:
		return "%s  Stoke     %s  Stir     %s  Taste" % [use_key, other, InputGlyphs.name_of(&"jump")]
	var action: String = "Cut" if not meal.prepared() else "Slide fish into pot"
	if meal.prepared() and meal.water < 1.0:
		action = "Hold to pour water"
	return "%s  %s" % [use_key, action] + ("" if meal.seasoned else "     %s  Add thyme" % other)
