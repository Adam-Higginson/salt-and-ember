extends Node3D
## A seated view. Keep the player's real position for saving and for standing up.
signal left()
signal serve_requested()
signal changed()

enum Focus { POT, JUG, SALT, BOARD, TRAY, BOOK }
const DESTINATIONS: Array[StringName] = [&"pot", &"", &"", &"board", &"tray", &""]
const SIZES: Array[Vector2] = [Vector2(0.31, 0.21), Vector2(0.15, 0.18), Vector2(0.125, 0.086),
		Vector2(0.45, 0.14), Vector2(0.34, 0.134), Vector2(0.484, 0.307)]
const EYE := Vector3(-0.05, 1.395, 2.14)
const AIM := Vector3(-0.11, 0.838, 0.39)

const Gesture = preload("res://scripts/first_voyage/cook_gesture.gd")
const Card = preload("res://scripts/first_voyage/broth_card.gd")
const Board = preload("res://scripts/first_voyage/fire_board.gd")
const Session = preload("res://scripts/cooking/cooking_session.gd")
const WOOD: AudioStream = preload("res://assets/audio/ui/wood.wav")

var journal := preload("res://scripts/first_voyage/fireside_book.gd").new()
var board := Board.new()
var meal: Session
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
var focus: int = Focus.POT
var _sliding: Node3D
var _feedback: String = ""
var _hint_left: float = 0.0
var _mouse_mode: Input.MouseMode
var _reading: bool = false
var _held: Item
var _dragging: bool = false
var _pressed: bool = false
var _start_cursor: Vector2
var _cursor: Vector2
var _targets: Array[Label] = []
var _lens := CameraAttributesPractical.new()
var _name_tag := Label.new()
var _stick_held: bool = false
var _trigger_held: bool = false
var _chopping: bool = false
var _slide_start: Vector3
var _served: bool = false
var _stroke: int = 0
var _slide: float = 0.0
var _ladle: float = 0.0
var _swing: float = 0.0
var _pouring: bool = false
var gesture := Gesture.new()
var fire: Array[Node3D] = []
var _pressure: float = 0.0
var _splash_delay: float = 0.0
var _blowing: bool = false
var _close_cut: bool = false
var _strike_x: float = 0.0
var _taste: float = 0.0
var _exited: bool = false


func begin(hero: Player3D, food: Session, discoveries: Array[StringName], pages: DayPages) -> void:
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
	board.build(meal)
	position -= basis * Board.PIT
	position.y += Board.RISE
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
	camera.fov = 44
	camera.attributes = _lens
	_lens.dof_blur_far_enabled = true
	_lens.dof_blur_far_distance = 2.57
	_lens.dof_blur_far_transition = 3.5
	_lens.dof_blur_amount = 0.165
	camera.position = EYE if meal.setup == null else meal.setup.eye
	camera.look_at(to_global(AIM if meal.setup == null else meal.setup.aim))
	camera.make_current()
	add_child(_voice)
	_layer.layer = 96
	add_child(_layer)
	_layer.add_child(journal)
	journal.mount(board.stand)
	journal.open(meal, discoveries, pages)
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
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i: int in _count():
		var tag := Label.new()
		_layer.add_child(tag)
		_targets.append(tag)
		tag.add_theme_stylebox_override("normal", card)
		tag.add_theme_font_size_override("font_size", 11)
		tag.add_theme_color_override("font_color", Color("fff2cd"))
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.hide()
	_layer.add_child(_name_tag)
	_name_tag.add_theme_font_size_override("font_size", 13)
	_name_tag.add_theme_color_override("font_color", Color("ffe6a1"))
	_name_tag.add_theme_stylebox_override("normal", card)
	var pointer := Polygon2D.new()
	pointer.polygon = PackedVector2Array([Vector2(-5, 0), Vector2(5, 0), Vector2(0, 6)])
	pointer.color = Color("ffcf64")
	_name_tag.add_child(pointer)
	_name_tag.resized.connect(func() -> void:
			pointer.position = _name_tag.size * Vector2(0.5, 1))
	_name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_step()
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
			or not _chopping or not _player.visible or not is_instance_valid(_grip) or not _grip.is_inside_tree():
		return
	var wrist: Vector3 = _rig.global_transform * _rig.get_bone_global_pose(_wrist).origin
	var lie: Basis = _grip.global_basis.orthonormalized()
	var palm: Vector3 = wrist + lie.y * 0.075 + lie.z * 0.03
	board.knife.position = _blade_home + global_basis.inverse() * (palm - _grip.global_position)


func _exit_tree() -> void:
	if not _exited and meal != null:
		Input.mouse_mode = _mouse_mode


func stand_up() -> void:
	if _exited:
		return
	_exited = true
	Input.mouse_mode = _mouse_mode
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


func _count() -> int:
	return Focus.size() + meal.solids.size()


func slot_for(item: Item) -> int:
	return Focus.size() + meal.solids.find(item)


func _ingredient(item: int) -> Item:
	if item >= Focus.size():
		return meal.solids[item - Focus.size()]
	if item == Focus.SALT:
		return Session.SALT
	if item == Focus.JUG:
		return meal.liquid
	return null


func _destination(item: int) -> StringName:
	return DESTINATIONS[item] if item < Focus.size() else _ingredient(item).id


func _available(item: int) -> bool:
	if _held != null:
		return meal.accepts(_held, _destination(item))
	if item == Focus.BOOK:
		return true
	if item == Focus.POT:
		return meal.heating or meal.ready()
	var thing: Item = _ingredient(item)
	return thing != null and meal.available(thing)


func _next_step() -> void:
	_chopping = false
	if meal.setup != null and meal.on_board != null and not meal.ready():
		focus = slot_for(meal.on_board)
		return
	if meal.ready() or (meal.heating and meal.pan.get_contents().size() > 1):
		focus = Focus.POT
		return
	for item: Item in meal.solids:
		if meal.available(item) and (meal.accepts(item, &"pot") or meal.accepts(item, &"board")):
			focus = slot_for(item)
			return
	focus = Focus.JUG if meal.available(meal.liquid) else Focus.POT


func _choose(item: int) -> void:
	if item == focus or not _available(item):
		return
	focus = item
	_chopping = false
	_taste = 0.0


func _cycle(direction: int) -> void:
	for step: int in _count():
		var target := posmod(focus + direction * (step + 1), _count())
		if _available(target):
			_choose(target)
			return


func _centre(item: int) -> Vector3:
	match item:
		Focus.BOOK: return Board.BOOK
		Focus.BOARD: return Board.CHOP
		Focus.TRAY: return Board.TRAY + Vector3.UP * 0.045
		Focus.SALT: return Board.SALT + Vector3.UP * 0.05
		Focus.JUG:
			return Board.JUG + Vector3.UP * 0.145
	if item >= Focus.size():
		return board.centre(meal, _ingredient(item))
	return Board.PIT + Vector3.UP * 0.59


func _pick(cursor: Vector2) -> bool:
	var best: float = 1.0
	var chosen: int = focus
	for i: int in _count():
		var item := i
		if not _available(item):
			continue
		if _targets[i].visible and _targets[i].get_global_rect().has_point(cursor):
			_choose(item)
			return true
		var centre: Vector3 = to_global(_centre(item))
		if camera.is_position_behind(centre):
			continue
		var distance: Vector2 = cursor - camera.unproject_position(centre)
		var size: Vector2 = SIZES[i] if i < Focus.size() else Vector2(0.123, 0.081)
		if i >= Focus.size() and meal.setup == null and i == Focus.size():
			size.x = 0.29
		var pixels: float = camera.unproject_position(centre + camera.global_basis.x).distance_to(
				camera.unproject_position(centre))
		var score: float = (distance / (size * pixels)).length_squared()
		if score < best:
			best = score
			chosen = item
	_choose(chosen)
	return best < 1.0


func read_journal() -> void:
	_reading = true


func reading() -> bool:
	return _reading


func _busy() -> bool:
	return gesture.tool != Gesture.Tool.NONE or _ladle > 0 or _swing > 0 or _slide > 0 or _pouring or board.pinch > 0


func _input(event: InputEvent) -> void:
	if _exited or meal == null or get_tree().paused:
		return
	if event.is_echo():
		return
	if gesture.tool != Gesture.Tool.NONE:
		_gesture_input(event)
		get_viewport().set_input_as_handled()
		return
	if _reading:
		get_viewport().set_input_as_handled()
		if event.is_action_pressed(&"journal") or event.is_action_pressed(&"ui_cancel") \
				or event.is_action_pressed(&"menu_back"):
			_reading = false
		elif event.is_action_pressed(&"journal_recipes"):
			journal.turn(0)
		elif event.is_action_pressed(&"page_next") or event.is_action_pressed(&"ui_right") \
				or event.is_action_pressed(&"ui_page_down"):
			journal.turn(1)
		elif event.is_action_pressed(&"page_previous") or event.is_action_pressed(&"ui_left") \
				or event.is_action_pressed(&"ui_page_up"):
			journal.turn(-1)
		elif event is InputEventMouseButton and event.is_pressed():
			var click := event as InputEventMouseButton
			if click.button_index == MOUSE_BUTTON_RIGHT:
				_reading = false
			elif click.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
				journal.turn(1 if click.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			else:
				journal.turn(1 if click.position.x > get_viewport().get_visible_rect().size.x * 0.5 else -1)
		elif event.is_action_pressed(&"interact"):
			_reading = false
		return
	if not _busy() and not _served and event.is_action_pressed(&"journal"):
		_cancel_pick()
		_reading = true
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		_cursor = (event as InputEventMouseMotion).position
		if _pressed and _start_cursor.distance_to(_cursor) > 4:
			_dragging = true
		if not _busy() and not _served and board.tilt <= 0:
			_pick(_cursor)
		return
	if event is InputEventMouseButton and not event.is_pressed() and _pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_pressed = false
		if _dragging:
			_dragging = false
			if _pick((event as InputEventMouseButton).position):
				use()
			else:
				_feedback = meal.guidance(_held)
				_hint_left = 2.0 if not _feedback.is_empty() else 0.0
				_cancel_pick()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if event.is_action(&"use_tool"):
			if event.is_action_released(&"use_tool"):
				_trigger_held = false
			elif _trigger_held:
				return
			else:
				_trigger_held = true
		if motion.axis == JOY_AXIS_LEFT_X or motion.axis == JOY_AXIS_LEFT_Y:
			var stick := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
			if stick.length() < 0.28:
				_stick_held = false
			elif stick.length() > 0.6 and not _stick_held and not _busy() and not _served:
				_stick_held = true
				_cycle(1 if stick.x - stick.y > 0 else -1)
			return
	if not event.is_pressed():
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_back"):
		if _held != null:
			_cancel_pick()
		elif _chopping and _swing <= 0:
			_chopping = false
		else:
			stand_up()
		return
	if _busy() or board.tilt > 0:
		return
	if _served:
		if event.is_action_pressed(&"interact") or event.is_action_pressed(&"use_tool"):
			stand_up()
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_cycle(1 if mouse.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			return
		if mouse.button_index == MOUSE_BUTTON_RIGHT and _held != null:
			_cancel_pick()
			return
		if not _pick(mouse.position):
			if _held != null and not meal.guidance(_held).is_empty():
				_feedback = meal.guidance(_held)
				_hint_left = 2.0
				_cancel_pick()
			return
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			var was_free: bool = _held == null
			use()
			if was_free and _held != null:
				_start_cursor = mouse.position
				_cursor = mouse.position
				_pressed = true
		elif mouse.button_index == MOUSE_BUTTON_RIGHT:
			_tool()
		return
	if event.is_action_pressed(&"move_left") or event.is_action_pressed(&"move_down") \
			or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_down"):
		_cycle(-1)
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"move_up") \
			or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_up"):
		_cycle(1)
	elif event.is_action_pressed(&"interact"):
		use()
	elif event.is_action_pressed(&"use_tool"):
		_tool()
	elif focus == Focus.POT and event.is_action_pressed(&"jump"):
		if meal.ready() and not meal.off_heat and meal.setup != null:
			meal.lift()
			changed.emit()
			return
		_taste = 1.8
		_sound(HandCooking.PLOP, 1.3)


func _cancel_pick() -> void:
	var previous: Item = _held
	_held = null
	_pressed = false
	_dragging = false
	_chopping = false
	if previous != null:
		for i: int in _count():
			if _ingredient(i) == previous:
				focus = i
				return


func _can_chop() -> bool:
	return _held == null and meal.can_slice(_ingredient(focus))


func _tool() -> void:
	if _held != null:
		_cancel_pick()
		return
	if focus == Focus.POT and meal.heating:
		gesture.start(Gesture.Tool.LADLE)
		gesture.angle = board.ladle_angle
		_sound(HandCooking.PLOP)
	elif _can_chop():
		_stroke = meal.strokes(_ingredient(focus))
		gesture.start(Gesture.Tool.KNIFE)
		_chopping = true


func _relative_to_pot(point: Vector2) -> Vector2:
	var centre: Vector2 = camera.unproject_position(to_global(Board.PIT + Vector3.UP * 0.674))
	return (point - centre) / get_viewport().get_visible_rect().size.y


func _gesture_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_back"):
		_finish_gesture()
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		gesture.move(motion.relative / get_viewport().get_visible_rect().size.y, _relative_to_pot(motion.position))
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_RIGHT and mouse.pressed:
			_finish_gesture()
		elif mouse.button_index == MOUSE_BUTTON_LEFT:
			if mouse.pressed:
				gesture.press(_relative_to_pot(mouse.position))
			else:
				_release_tool()
		return
	if event.is_action(&"use_tool") or event.is_action(&"interact"):
		if event is InputEventJoypadMotion:
			_pressure = event.get_action_strength(&"use_tool")
		if event.is_action_pressed(&"use_tool") or event.is_action_pressed(&"interact"):
			gesture.press(Vector2.ZERO)
		elif gesture.down:
			_release_tool()


func _release_tool() -> void:
	gesture.down = false
	_pressure = 0
	if gesture.tool == Gesture.Tool.LADLE:
		_taste = 1.2
	if gesture.tool == Gesture.Tool.JUG:
		board.flow_rate = 0.0
		changed.emit()


func _finish_gesture() -> void:
	gesture.start(Gesture.Tool.NONE)
	_pressure = 0.0
	_trigger_held = false
	_pouring = false
	_chopping = false
	_taste = 0
	_blowing = false
	board.kindling.hide()
	board.stir_speed = 0
	board.pour_angle = 0
	board.flow_rate = 0
	board.lift = 0
	changed.emit()
	_next_step()


func _work(delta: float) -> void:
	var stick := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	gesture.advance(delta, stick, _pressure)
	var blow: bool = false
	_splash_delay = maxf(0, _splash_delay - delta)
	match gesture.tool:
		Gesture.Tool.KNIFE:
			if gesture.stroke >= 1.0 and _edging > 0.95:
				_close_cut = absf(gesture.aim) < 0.4 and gesture.moved
				_strike_x = gesture.aim
				_swing = 0.255
				gesture.start(Gesture.Tool.NONE)
		Gesture.Tool.JUG:
			board.pour_angle = lerpf(board.pour_angle, gesture.tilt, minf(0.14, 1.0 - exp(-delta * 6.5)))
			if board.flow_rate > 0 and gesture.down:
				if not _voice.playing or _voice.stream != HandCooking.TRICKLE:
					_sound(HandCooking.TRICKLE)
				meal.pour(delta * board.flow_rate * 0.95, board.flow_rate < 0.73)
				if meal.water >= 1.0:
					_finish_gesture()
			elif _voice.stream == HandCooking.TRICKLE:
				_voice.stop()
		Gesture.Tool.SALT:
			if gesture.rubbed >= 1.0:
				if meal.place(Session.SALT, gesture.target):
					_sound(WOOD, 1.6)
				_finish_gesture()
		Gesture.Tool.LADLE:
			board.ladle_angle = gesture.angle
			board.stir_speed = gesture.speed
			board.lift = move_toward(board.lift, 1.0 if _taste > 0 and not gesture.down else 0.0, delta * 4.0)
			if gesture.down:
				_taste = 0
				meal.stir(gesture.speed * delta, absf(gesture.speed))
				if absf(gesture.speed) > 6.0 and _splash_delay <= 0:
					_sound(preload("res://assets/audio/reef/splash_2.wav"), 1.45)
					_splash_delay = 0.55
		Gesture.Tool.FIRE:
			var feed: float = clampf(-gesture.travel.x * 5.0, 0.0, 1.0) if gesture.down else 0.0
			board.kindling.visible = not gesture.fed
			board.kindling.position = Board.PIT + Vector3(0.56 - feed * 0.5, 0.34 - feed * 0.06, -0.19 + feed * 0.2)
			board.kindling.rotation = Vector3(0, 0.7 - feed * 0.5, 0.16 + feed * 0.22)
			if gesture.committed and not gesture.fed:
				gesture.fed = true
				meal.fuel = 1.0
				_sound(WOOD, 0.72)
				changed.emit()
			blow = gesture.down and not gesture.fed and gesture.held > 0.16 and feed < 0.12
			if blow and not _blowing:
				_sound(preload("res://assets/audio/briar/blow.wav"))
			if meal.ready() or not meal.heating:
				_finish_gesture()
	_blowing = blow
	if not _reading:
		heat = meal.tending(delta, blow)
		if meal.golden() and gesture.tool != Gesture.Tool.NONE:
			heat = 0.15
	board.boiling = clampf(heat - 1, 0, 1)
	for node: Node3D in fire:
		if node is OmniLight3D:
			(node as OmniLight3D).light_energy = 1.6 + 0.85 * board.boiling
		elif node is MeshInstance3D:
			node.scale.y = 1.0 + board.boiling * 0.68
			node.scale.x = 1.0 + meal.draft * 0.45


func use() -> void:
	if _exited or _busy():
		return
	if _served:
		stand_up()
		return
	if _held != null:
		var item: Item = _held
		var destination: StringName = _destination(focus)
		if not meal.accepts(item, destination):
			return
		var target: Vector3 = _centre(focus)
		_cancel_pick()
		if item.liquid:
			board.jug_from = board.jug.position
			gesture.start(Gesture.Tool.JUG)
			_pouring = true
			return
		if item.seasoning:
			gesture.start(Gesture.Tool.SALT)
			gesture.target = destination
			gesture.centre = target + Vector3.UP * (0.09 if destination == &"pot" else 0.032)
			return
		var moving: Node3D = board.model(meal, item)
		if not meal.place(item, destination):
			return
		if destination == &"pot":
			if moving == board.sprig or moving == board.pieces:
				board.toss_thyme()
			else:
				_sliding = moving
				_slide_start = moving.position
				_slide = 0.65
			_sound(HandCooking.PLOP)
			_next_step()
		else:
			_sound(WOOD, 1.3)
		changed.emit()
		return
	if focus == Focus.BOOK:
		_reading = true
		return
	if focus == Focus.POT:
		if meal.ready():
			if not Session.can_pack(_player.toolbar):
				meal.lift()
				_feedback = "Make room for a flask. Your meal will keep."
				_hint_left = 3.0
				return
			_ladle = 1.6
			_served = true
			board.fill_bowls(meal)
			serve_requested.emit()
		else:
			gesture.start(Gesture.Tool.FIRE)
			_sound(preload("res://assets/audio/reef/bubbles_2.wav"))
		return
	_held = _ingredient(focus)
	_chopping = false
	if _held != null:
		for candidate: int in [Focus.BOARD, Focus.POT, Focus.TRAY]:
			if _available(candidate):
				focus = candidate
				return
		_feedback = meal.guidance(_held)
		_hint_left = 2.2
		_cancel_pick()


func _process(delta: float) -> void:
	if _exited or meal == null:
		return
	_hint_left = maxf(0.0, _hint_left - delta)
	_work(delta)
	_taste = maxf(0, _taste - delta)
	if _ladle > 0.0 and _ladle <= delta:
		board.stream.clear()
		var result := Card.new()
		_layer.add_child(result)
		result.reveal(meal)
	_ladle = maxf(0.0, _ladle - delta)
	_slide = maxf(0.0, _slide - delta)
	var high: bool = _pouring or board.tilt > 0 or _slide > 0 or _ladle > 0
	var eye: Vector3 = EYE if meal.setup == null else meal.setup.eye
	var aim: Vector3 = AIM if meal.setup == null else meal.setup.aim
	if _chopping or high:
		eye = Vector3(0, 2.10, 1.03) if high else Vector3(-0.06, 1.145, 1.306)
		aim = Vector3(0, 0.68, 0.104) if high else Vector3(-0.05, 0.742, 0.46)
		if not high and meal.setup != null:
			eye = meal.setup.knife_eye
			aim = meal.setup.knife_aim
		if _ladle > 0:
			eye = Vector3(0.17, 2.05, 1.14)
			aim = Vector3(0.19, 0.697, 0.324)
	if gesture.tool == Gesture.Tool.JUG:
		eye = Vector3(0.41, 1.73, 0.69)
		aim = Vector3(-0.03, 1.025, -0.11)
	elif gesture.tool == Gesture.Tool.FIRE:
		eye = Vector3(1.44, 0.86, 0.14)
		aim = Board.PIT + Vector3(0.12, 0.37, 0.06)
	elif gesture.tool == Gesture.Tool.LADLE:
		eye = Vector3(0.02, 1.77, 0.31)
		aim = Board.PIT + Vector3.UP * 0.65
	elif gesture.tool == Gesture.Tool.SALT:
		aim = gesture.centre + Vector3.UP * 0.08
		eye = aim + Vector3(0.02, 0.64, 0.59)
	var weight: float = 1.0 - exp(-delta * 5.6)
	if _reading:
		aim = Board.BOOK
		eye = aim + board.stand.basis.z * 1.006
	journal.refresh(_reading and camera.position.distance_to(eye) < 0.06)
	_lens.dof_blur_far_distance = lerpf(_lens.dof_blur_far_distance, 1.23 if _reading else 2.57, weight)
	if _chopping and gesture.tool != Gesture.Tool.KNIFE and _swing <= 0 and _edging >= 0.99:
		_chopping = false
	camera.position = camera.position.lerp(eye, weight)
	var target: Basis = Basis.looking_at(aim - eye)
	camera.basis = camera.basis.slerp(target, weight)
	if _swing > 0:
		var last: float = _swing
		_swing = maxf(0, _swing - delta)
		if last > 0.19 and _swing <= 0.19:
			meal.slice(_ingredient(focus))
			meal.even_cut = meal.even_cut or _close_cut
			_sound(WOOD, 0.85 + meal.strokes(_ingredient(focus)) * 0.11)
			changed.emit()
	# The knife stays over the board until we reach for the jug.
	var raised: float = 0.0
	if _swing > 0.19 and _swing <= 0.55:
		raised = sin(PI * (0.55 - _swing) / 0.36)
	var cutting: bool = _chopping and not high and not _served
	_edging = move_toward(_edging, 1.0 if cutting else 0.0, delta * 2.8)
	var across: float = smoothstep(0.0, 1.0, _edging)
	var lining_up: bool = gesture.tool == Gesture.Tool.KNIFE
	var offset: float = gesture.aim if lining_up else _strike_x
	var point := Vector3(0.045 - 0.06 * _stroke + offset * 0.06, 0.656, 0.66)
	var height: float = 0.085 * raised * raised + 0.032 * (1.0 - smoothstep(0.0, 0.19, _swing))
	if _swing > 0.36:
		height += 0.032 * smoothstep(0.36, 0.55, _swing)
	if lining_up:
		height = 0.102 - 0.076 * pow(gesture.stroke, 0.65)
	_blade_home = _blade_home.lerp(Board.KNIFE.lerp(point, across), 1.0 - exp(-delta * 14))
	_blade_home.y = lerpf(Board.KNIFE.y, point.y + height, across)
	board.knife.position = _blade_home
	board.knife.rotation = Vector3(-1.5 * (1.0 - across), -1.61, 0)
	_player.visible = cutting and camera.position.distance_to(eye) < 0.037
	_body.global_transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.04, -0.393, 1.07))
	_left.position = Vector3(-0.32, 0.665, 0.653) if meal.setup == null else meal.setup.steady_hand
	_right.rotation = Vector3(0.31, 0.45, 0.0)
	_right.position = board.knife.position + (Vector3(-0.019, 0.021, 0.088) if meal.setup == null else meal.setup.knife_grip)
	camera.near = 0.562 if _player.visible else 0.025
	if not _pouring and _voice.stream == HandCooking.TRICKLE:
		_voice.stop()
	board.set_board(meal, delta)
	board.arrange(meal, delta, _pouring, gesture.tool == Gesture.Tool.LADLE, _served, gesture.down)
	if gesture.tool == Gesture.Tool.SALT:
		board.rub(gesture.centre, gesture.rubbed, clampf(gesture.travel.x, -0.07, 0.07))
	_move_held()
	_contact(eye)
	if _slide > 0:
		var fillet: Node3D = _sliding
		var t: float = 1.0 - _slide / 0.65
		fillet.show()
		fillet.position = _slide_start.lerp(Board.PIT + Vector3(0, 0.598, 0), t)
		fillet.position.y += 0.315 * sin(PI * t)
		fillet.scale = Vector3.ONE * (1.0 - 0.42 * smoothstep(0.49, 1.0, t))
	if _ladle > 0:
		var portion: int = 0 if _ladle > 0.8 else 1
		var phase: float = (1.6 - _ladle) / 0.8 - portion
		board.serve_portion(portion, phase, delta)
	_highlight()
	_label.text = _words()
	_label.visible = _ladle <= 0 and _slide <= 0 and not _label.text.is_empty()
	var points: int = 12
	var width: float = get_viewport().get_visible_rect().size.x - 8.0
	while points > 8 and _label.get_theme_font("font").get_string_size(_label.text, 0, -1, points).x + 28 > width:
		points -= 1
	if _label.get_theme_font_size("font_size") != points:
		_label.add_theme_font_size_override("font_size", points)
	_label.reset_size()
	var shift: float = 0.0
	if _served:
		shift = get_viewport().get_visible_rect().size.x * 0.085
	_label.offset_left = shift - _label.size.x * 0.5
	_label.offset_right = shift + _label.size.x * 0.5


# Keep the working hand close to the tool. The existing kitchen grips own
# the fingers and reach. The other hand stays clear of the hot rim.
func _contact(eye: Vector3) -> void:
	if not _hands._holds.is_empty():
		_hands._holds[0].amount = _edging
	var offset := Vector3.ZERO
	var grip := Vector3.ZERO
	match gesture.tool:
		Gesture.Tool.SALT:
			offset = gesture.centre + Vector3(0.36, -0.77, 0.24)
			grip = gesture.centre + Vector3(clampf(gesture.travel.x, -0.07, 0.07) + 0.028, 0.246, 0.018)
		Gesture.Tool.LADLE:
			grip = Board.PIT + board.spoon.position + Vector3(0.148, 0.19, 0.084)
			offset = Vector3(0.46, 0.018, 0.154)
		Gesture.Tool.JUG:
			grip = board.jug.transform * Vector3(0.104, 0.193, 0.0)
			offset = Vector3(0.5, 0.32, 0.08)
		_:
			return
	_player.visible = _grip != null and camera.position.distance_to(eye) < 0.047
	_body.global_transform = global_transform * Transform3D(Basis(Vector3.UP, 1.25), offset)
	_right.position = grip
	_right.rotation = Vector3(0.64, 1.32, 0)
	_left.position = offset + Vector3(-0.13, 0.58, 0.21)
	camera.near = 0.2 if _player.visible else 0.025


func _move_held() -> void:
	if _held == null:
		return
	if _held.liquid:
		if _dragging:
			board.jug.position = to_local(camera.project_position(_cursor, 1.35)) - Vector3.UP * 0.14
		else:
			board.jug.position.y += 0.056
		return
	if _held.seasoning:
		var handful: Vector3 = to_local(camera.project_position(_cursor, 1.35)) if _dragging else Board.SALT + Vector3.UP * 0.17
		for i: int in board.grains.size():
			board.grains[i].show()
			board.grains[i].position = handful + Vector3(cos(i * 2.4), sin(i * 2.4), 0) * sqrt(i) * 0.005
		return
	var node: Node3D = board.model(meal, _held)
	if _dragging:
		node.position = to_local(camera.project_position(_cursor, 1.35))
	else:
		node.position.y = 0.723
	if node == board.sprig:
		board.pieces.position = node.position


func _highlight() -> void:
	var selecting: bool = not _served and not _busy() and board.tilt == 0.0 and not _reading
	for i: int in _targets.size():
		var tag: Label = _targets[i]
		tag.visible = selecting and _held != null and _available(i)
		if not tag.visible:
			continue
		tag.text = ["Pot", "", "", "Board", "Tray", ""][i] if i < Focus.size() else _ingredient(i).display_name
		tag.add_theme_color_override("font_color", Color("ffcc63") if focus == i else Color("fff2cd"))
		tag.reset_size()
		tag.position = camera.unproject_position(to_global(_centre(i))) - tag.size * 0.5
	_name_tag.visible = selecting and _held == null and focus == Focus.POT
	if not selecting:
		board.outline(null)
		return
	var target: Node3D
	match focus:
		Focus.JUG:
			target = board.jug
			_name_tag.text = "Fresh water"
		Focus.POT:
			target = board.pot
			_name_tag.text = meal.dish_name()
		Focus.SALT:
			target = board.salt
			_name_tag.text = "Sea salt"
		Focus.BOARD: target = board.cutting_board
		Focus.TRAY: target = board.tray
		Focus.BOOK:
			_name_tag.text = "Journal"
	if focus >= Focus.size():
		target = board.model(meal, _ingredient(focus))
		_name_tag.text = meal.label(_ingredient(focus))
	board.outline(target)
	_name_tag.reset_size()
	var centre: Vector2 = camera.unproject_position(to_global(_centre(focus)))
	var rise: float = [0.15, 0.12, 0.052, 0.0, 0.0, 0.22][focus] if focus < Focus.size() else 0.04
	var view: Vector2 = get_viewport().get_visible_rect().size
	_name_tag.position = Vector2(clampf(centre.x - _name_tag.size.x * 0.5, 6.0,
			view.x - _name_tag.size.x - 6), maxf(6, centre.y - view.y * rise - _name_tag.size.y))


func _words() -> String:
	var use_key: String = InputGlyphs.name_of(&"interact")
	var other: String = InputGlyphs.name_of(&"use_tool")
	if not InputGlyphs.on_pad():
		var swap: String = use_key
		use_key = other
		other = swap
	if _served:
		return "%s  Pack away" % use_key
	if _reading:
		return "%s     %s  Pages     %s  Section     %s  Back" % [journal.place_label(), InputGlyphs.name_of(&"page_previous") +
				InputGlyphs.name_of(&"page_next"), InputGlyphs.name_of(&"journal_recipes"), InputGlyphs.name_of(&"journal")]
	if _taste > 0:
		return meal.taste()
	if gesture.tool != Gesture.Tool.NONE:
		return gesture.words(use_key, InputGlyphs.name_of(&"menu_back") if InputGlyphs.on_pad() else other)
	if _hint_left > 0 and _held == null:
		return _feedback
	if _held != null:
		var cue: String = meal.guidance(_held)
		if not cue.is_empty():
			var target: String = "Tray" if meal.on_board == _held else "Board"
			return "%s · %s     %s  %s     %s  Cancel" % [_held.display_name, cue, use_key, target, other]
		var verb: String = "Sprinkle" if _held.seasoning else ("Pour" if _held.liquid else "Place")
		var name_shown: String = "Water" if _held.liquid else _held.display_name
		return "%s     %s  %s     %s  Cancel" % [name_shown, use_key, verb, other]
	if _busy():
		return ""
	if focus == Focus.BOOK:
		return "%s  Read journal" % use_key
	if focus == Focus.POT and not _available(focus):
		return "Add the prepared ingredients"
	if focus == Focus.POT:
		var action: String = "Tend fire"
		if meal.ready():
			action = "Ladle while golden" if meal.golden() else "Ladle the soup"
			var extra: String = meal.follow_up()
			if meal.setup != null and not meal.off_heat:
				return "%s  Ladle%s     %s  Off heat" % [use_key, " or add " + extra.to_lower() if not extra.is_empty() else "", InputGlyphs.name_of(&"jump")]
			if not extra.is_empty():
				return "%s  Ladle   ·   Or add %s     %s  Stir" % [use_key, extra.to_lower(), other]
		return "%s  %s     %s  Stir     %s  Taste" % [use_key, action, other, InputGlyphs.name_of(&"jump")]
	var chop: String = "     %s  Chop" % other if _can_chop() else ""
	return "%s     %s  Pick up%s     %s  Journal" % [_name_tag.text, use_key, chop, InputGlyphs.name_of(&"journal")]
