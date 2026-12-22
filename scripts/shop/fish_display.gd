extends CanvasLayer
## Tom's counter seen from the customer's side. The fish stay in their
## original places until bought. The shop's sale count governs availability.

const ITEM: StringName = &"herring"
const HERRING: Item = preload("res://data/items/herring.tres")
const LIFT_TIME: float = 0.32

const GAPS: StringName = &"home_herring_gaps"

var _places: Array[Node3D] = []
var _gaps: int = 0
var _goods: Array[Node3D] = []
var _stall: Node3D
var _tom: Crewmate
var _hud: Hud3D
var _actor: Node3D
var _arrow: Node3D
var _had_controls: bool
var _had_physics: bool
var _rig_mode: Node.ProcessMode
var _show_actor: bool
var _show_hud: bool
var _previous: Camera3D
var _mouse: Input.MouseMode
var _camera: Camera3D = Camera3D.new()
var _session: ShopSession
var _selected: Node3D
var _pad: bool = false
var _stick: Vector2 = Vector2.ZERO
var _stick_held: bool = false
var _glow: StandardMaterial3D = StandardMaterial3D.new()
var _marker: Polygon2D = Polygon2D.new()
var _shade: TextureRect = TextureRect.new()
var _lines: VBoxContainer = VBoxContainer.new()
var _caption: Label = Label.new()
var _name: Label = Label.new()
var _actions: Label = Label.new()
var _home: Transform3D
var _interpolation: Node.PhysicsInterpolationMode
var _lifted: Transform3D
var _amount: float = 0.0
var _inspecting: bool = false
var _returning: bool = false
var _bought: bool = false


## Bind the two dressed trays to the same counter and conversation.
func setup(stall: Node3D, tom: Crewmate, hud: Hud3D) -> void:
	_stall = stall
	_tom = tom
	_hud = hud
	_arrow = hud.player.get_node(^"InteractionDetector/FocusArrow") as Node3D
	_actor = hud.player.get_node(^"Model") as Node3D
	for fish: Node in stall.find_children("Herring*", "Node3D", true, false):
		if fish is ThirdPartyModel:
			var prop: ThirdPartyModel = fish as ThirdPartyModel
			if prop.model == null:
				prop.add_child(ItemModel.food(HERRING, 0.14))
			_places.append(prop)
	_lay_out(Shop.load_shop(&"fishmonger").row_for(ITEM).stock_count)
	Game.dialogue.restored.connect(_restore_trays)
	_restore_trays()
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = Color(1.0, 0.77, 0.27, 0.45)
	layer = 15
	hide()
	add_child(_camera)
	_camera.fov = 55.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_dress()


# The trays are dressed fuller than Tom's catch (#840). Lay out only what he has
# to sell, spread along them, so no fish on show is one you can't buy.
func _lay_out(count: int) -> void:
	if count <= 0 or count >= _places.size():
		return
	var kept: Array[Node3D] = []
	for i: int in count:
		kept.append(_places[(2 * i + 1) * _places.size() / (2 * count)])
	for prop: Node3D in _places:
		prop.visible = prop in kept
	_places = kept


func _restore_trays() -> void:
	if _session != null:
		close()
	_stock(Game.dialogue, Shop.sold_flag(&"fishmonger", ITEM))


func _stock(state: DialogueState, sold_flag: StringName) -> void:
	# Older saves tracked sales alone. Fill in any missing gaps from the left.
	var remaining: int = state.value(sold_flag)
	var saved: int = state.value(GAPS)
	_gaps = 0
	_goods.clear()
	for i: int in _places.size():
		if remaining > 0 and (saved & (1 << i)) != 0:
			_gaps |= 1 << i
			remaining -= 1
	for i: int in _places.size():
		if remaining > 0 and (_gaps & (1 << i)) == 0:
			_gaps |= 1 << i
			remaining -= 1
		_places[i].visible = (_gaps & (1 << i)) == 0
		if _places[i].visible:
			_goods.append(_places[i])


func _dress() -> void:
	var wash: GradientTexture2D = GradientTexture2D.new()
	wash.gradient = Gradient.new()
	wash.gradient.colors = PackedColorArray([Color("160d1c00"), Color("160d1ccc")])
	wash.fill_from = Vector2(0.5, 0.48)
	wash.fill_to = Vector2(0.5, 0.9)
	_shade.texture = wash
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_marker)
	_marker.polygon = PackedVector2Array([Vector2(-7, -10), Vector2(7, -10), Vector2.ZERO])
	_marker.color = Color("ffdb68")
	add_child(_lines)
	_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lines.alignment = BoxContainer.ALIGNMENT_CENTER
	for label: Label in [_name, _caption, _actions]:
		_lines.add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.theme_type_variation = &"HudLabel"
		label.add_theme_constant_override(&"outline_size", 3)
		label.add_theme_color_override(&"font_outline_color", Color("251521"))
		label.add_theme_font_size_override(&"font_size", 18 if label == _name else 13)
	_name.modulate = Color("ffdf86")
	_actions.modulate = Color("ffedbd")


## Keep the original camera, control mode and HUD for the return to the path.
func open(session: ShopSession) -> void:
	_selected = _tom
	_session = session
	_stock(session.dialogue, Shop.sold_flag(session.shop.id, ITEM))
	_previous = get_viewport().get_camera_3d()
	_mouse = Input.mouse_mode
	_show_actor = _actor.visible
	_show_hud = _hud.visible
	_actor.hide()
	_arrow.hide()
	_hud.hide()
	_camera.global_position = _stall.to_global(Vector3(0, 1.62, 1.66))
	_camera.look_at(_stall.to_global(Vector3(0, 1.32, 0)))
	_camera.make_current()
	# Leave the island running. The normal camera reads the right stick
	# independently of player movement, even while another camera is current.
	var player: Player3D = session.player
	_had_controls = player.controls_enabled
	_had_physics = player.is_physics_processing()
	_rig_mode = player.camera_rig.process_mode
	player.controls_enabled = false
	player.reset_motion()
	player.set_physics_process(false)
	player.camera_rig.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	_browse()


func _browse() -> void:
	_inspecting = false
	_returning = false
	_bought = false
	_stick_held = false
	_stick = Vector2.ZERO
	_shade.modulate.a = 0.64
	_lines.anchor_top = 0.83
	_name.hide()
	_caption.hide()
	_marker.show()
	if _selected == null:
		_selected = _tom if _goods.is_empty() else _goods[_goods.size() >> 1]
	_select(_selected)


func _select(target: Node3D) -> void:
	_highlight(false)
	_selected = target
	_highlight(true)
	var point: Vector3 = _selected.to_global(Vector3.UP * 0.065) + Vector3.UP * 0.16
	var verb: String = "Inspect herring"
	if _selected == _tom:
		point = _tom.global_position + Vector3.UP * 1.78
		verb = _tom.prompt()
	_marker.position = _camera.unproject_position(point)
	var hint: String = "[X] %s     [B] Leave" if _pad else "[E / Click] %s     [Esc] Leave"
	_actions.text = hint % verb
	if _goods.is_empty():
		_actions.text = "Sold out     " + _actions.text


func _highlight(on: bool) -> void:
	if _selected == null or _selected == _tom:
		return
	for node: Node in _selected.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = _glow if on else null


func _point(at: Vector2) -> void:
	var nearest: Node3D = _tom
	var head: Vector2 = _camera.unproject_position(_tom.global_position + Vector3.UP * 1.25)
	var best: float = head.distance_squared_to(at)
	for fish: Node3D in _goods:
		var point: Vector2 = _camera.unproject_position(fish.to_global(Vector3.UP * 0.065))
		var distance: float = point.distance_squared_to(at)
		if distance < best:
			best = distance
			nearest = fish
	_select(nearest)


## Move across the trays, or up to the shopkeeper.
func move_selection(direction: Vector2) -> void:
	if _session == null or _inspecting:
		return
	if _goods.is_empty() or direction.y < -0.5:
		_select(_tom)
		return
	var index: int = _goods.find(_selected)
	if index < 0:
		index = _goods.size() >> 1
	_select(_goods[posmod(index + roundi(direction.x), _goods.size())])


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_pad = true
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		_pad = false
	if _session == null:
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	var pad: InputEventJoypadButton = event as InputEventJoypadButton
	# The project reserves ui_cancel for Escape.
	var back: bool = pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B
	if back or event.is_action_pressed("ui_cancel"):
		if _inspecting:
			_returning = true
		else:
			close()
	elif event is InputEventMouseMotion and not _inspecting:
		_point((event as InputEventMouseMotion).position)
	elif click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if not _inspecting:
			_point(click.position)
		confirm()
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		confirm()
	elif not _inspecting and event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
		if motion.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		_stick[motion.axis] = motion.axis_value
		if _stick.length() < 0.35:
			_stick_held = false
		elif _stick.length() > 0.65 and not _stick_held:
			_pad = true
			_stick_held = true
			move_selection(_stick)
	elif not _inspecting:
		var x: int = int(event.is_action_pressed("ui_right")) \
				- int(event.is_action_pressed("ui_left"))
		var y: int = int(event.is_action_pressed("ui_down")) \
				- int(event.is_action_pressed("ui_up"))
		if x == 0 and y == 0:
			return
		move_selection(Vector2(x, y))
	else:
		return
	get_viewport().set_input_as_handled()


## Select Tom, lift the highlighted fish, or pay for the fish already in hand.
func confirm() -> void:
	if _session == null or _returning:
		return
	if _inspecting:
		if _amount >= 1.0 and _session.offers()[0].affordable:
			buy()
	elif _selected == _tom:
		var player: Player3D = _session.player
		_end_browsing()
		var conversation: Conversation = Conversation.find(self)
		if _tom.start_talking(player) and conversation.is_active():
			conversation.ended.connect(_finish_talk, CONNECT_ONE_SHOT)
		else:
			_finish_talk(&"")
	else:
		_inspect()


func _finish_talk(_tree_id: StringName) -> void:
	_restore_view()


func _inspect() -> void:
	_inspecting = true
	_highlight(false)
	_marker.hide()
	_home = _selected.global_transform
	var centre: Vector2 = get_viewport().get_visible_rect().get_center()
	var at: Vector3 = _camera.project_position(centre, 0.67)
	var facing: Basis = _camera.global_basis * Basis(Vector3.UP, PI * 0.5)
	_lifted = Transform3D(facing, at - facing.y * 0.066)
	_interpolation = _selected.physics_interpolation_mode
	_selected.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_amount = 0.0
	var offer: ShopSession.Offer = _session.offers()[0]
	var price: int = offer.row.price
	var unit: String = "coin" if price == 1 else "coins"
	_name.text = "%s    ·    %d %s" % [offer.item.display_name, price, unit]
	if offer.prepaid:
		_name.text += "  (Nell's account)"
	_caption.text = offer.item.lore
	var back: String = "[B] Put back" if _pad else "[Esc] Put back"
	var take: String = "[X] Buy" if _pad else "[E / Click] Buy"
	if offer.sold_out():
		take = "Sold out"
	elif not offer.affordable:
		take = _session.describe(ShopSession.Result.TOO_POOR, ITEM)
	_actions.text = take + "       " + back
	_lines.anchor_top = 0.51
	_shade.modulate.a = 1.0
	_name.show()
	_caption.show()


## Apply the existing stock, coin and toolbar rules to the inspected fish.
func buy() -> ShopSession.Result:
	if _session == null or _returning or not _inspecting:
		return ShopSession.Result.NOT_FOR_SALE
	var result: ShopSession.Result = _session.buy(ITEM)
	if result == ShopSession.Result.BOUGHT:
		_gaps |= 1 << _places.find(_selected)
		_session.dialogue.set_flag(GAPS, _gaps)
		_actions.text = _session.describe(result, ITEM)
		_bought = true
		_returning = true
	return result


func _process(delta: float) -> void:
	if _session == null or not _inspecting:
		return
	_amount = move_toward(_amount, 0.0 if _returning else 1.0, delta / LIFT_TIME)
	var t: float = smoothstep(0.0, 1.0, _amount)
	var pose: Transform3D = _home.interpolate_with(_lifted, t)
	if _bought:
		pose = _lifted.scaled_local(Vector3.ONE * maxf(0.001, t))
		pose.origin.y -= (1.0 - t) * 0.32
	_selected.global_transform = pose
	if _returning and _amount <= 0.0:
		_put_back()
		_browse()


func _put_back() -> void:
	_selected.global_transform = _home
	_selected.physics_interpolation_mode = _interpolation
	_selected.reset_physics_interpolation()
	if _bought:
		_selected.hide()
		_goods.erase(_selected)
		_selected = null
	_inspecting = false


## Leave the counter, restoring any fish still being inspected.
func close() -> void:
	if _session == null:
		return
	if _inspecting:
		_put_back()
	_highlight(false)
	_selected = null
	_end_browsing()
	_restore_view()


func _end_browsing() -> void:
	var player: Player3D = _session.player
	if is_instance_valid(player):
		player.controls_enabled = _had_controls
		player.set_physics_process(_had_physics)
		player.camera_rig.process_mode = _rig_mode
	_session.close()
	_session = null
	hide()
	if is_instance_valid(_hud):
		_hud.visible = _show_hud
	Input.mouse_mode = _mouse


func _restore_view() -> void:
	_selected = null
	if is_instance_valid(_previous):
		_previous.make_current()
	_actor.visible = _show_actor


func _exit_tree() -> void:
	if _session != null:
		_end_browsing()
