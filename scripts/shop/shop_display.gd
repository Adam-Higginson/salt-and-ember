class_name ShopDisplay
extends CanvasLayer
## A shop counter seen from the customer's side (#448 for Tom's fish, #843 for
## every shop): the view moves to the counter, and the player looks along the
## real things on it, picks one up, reads what it is and costs, then buys it or
## puts it back, each with a button of its own. The Sell button puts what they
## carry that the shop wants on the counter instead. The shopkeeper can be
## chosen, to talk.
##
## Every [ShopCounter] makes one of these: there is no other shop window. The
## things are the [ShopGood]s on its shopfront. The rules are all in
## [ShopSession]; a thing stays where it stood until it's bought, and the gap it
## leaves is saved.

const LIFT_TIME: float = 0.32
## How far off a thing is held, for each metre of its longest side.
const HELD_AWAY: float = 1.34
## The most of the screen's height it fills, and how far down it may reach: the
## writing is under it.
const HELD_TALL: float = 0.36
const HELD_FOOT: float = 0.59
## The render layer of what is in the hand, so that it alone gets [constant HAND_LIGHT].
const IN_HAND: int = 1 << 18
const HAND_LIGHT: Color = Color(1.0, 0.86, 0.7)
const HAND_ENERGY: float = 1.15

var _counter: ShopCounter
var _state: DialogueState = null
var _places: Array[ShopGood] = []
var _goods: Array[ShopGood] = []
var _keeper: Crewmate
var _hud: Hud3D
var _actor: Node3D
var _had_controls: bool
var _had_physics: bool
var _rig_mode: Node.ProcessMode
var _show_actor: bool
var _show_hud: bool
var _hidden_chips: Array[CanvasLayer] = []
var _previous: Camera3D
var _mouse: Input.MouseMode
var _camera: Camera3D
var _session: ShopSession
var _selected: Node3D
var _stick: Vector2 = Vector2.ZERO
var _stick_held: bool = false
var _glow: StandardMaterial3D = StandardMaterial3D.new()
var _marker: Polygon2D = Polygon2D.new()
var _shade: TextureRect = TextureRect.new()
var _lines: VBoxContainer = VBoxContainer.new()
var _caption: Label = Label.new()
var _name: Label = Label.new()
var _actions: Label = Label.new()
var _purse: Label = Label.new()
# Buy or sell what's in hand, put it back, and change between buying and selling.
# Clicks are matched to them in _input, which takes every event at the counter.
var _buttons: HBoxContainer = HBoxContainer.new()
var _accept: Button = Button.new()
var _decline: Button = Button.new()
var _sell: Button = Button.new()
var _selling: bool = false
# What's in the hand has a light of its own, and the sun leaves it alone: a low sun behind
# the customer bleached pale things white, and the stall's shadows turned the rest black.
var _hand_light: OmniLight3D = OmniLight3D.new()
# The parts of what's held, and the layers and shadow they go back to.
var _lit_parts: Dictionary[GeometryInstance3D, Vector2i] = {}
var _suns: Array[DirectionalLight3D] = []
var _home: Transform3D
var _interpolation: Node.PhysicsInterpolationMode
var _lifted: Transform3D
var _amount: float = 0.0
var _inspecting: bool = false
var _returning: bool = false
var _traded: bool = false


func _ready() -> void:
	add_to_group(InputGlyphs.USERS)
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = Color(1.0, 0.77, 0.27, 0.45)
	_hand_light.light_color = HAND_LIGHT
	_hand_light.light_cull_mask = IN_HAND
	_hand_light.light_specular = 0.15
	_hand_light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_hand_light.hide()
	add_child(_hand_light)
	layer = 15
	hide()
	_dress()
	InputGlyphs.smooth(self)


## Lays out what [param counter] has left to sell, remembered in
## [param state]. Only the first call does anything.
func set_out(counter: ShopCounter, state: DialogueState) -> void:
	if _counter != null:
		return
	_counter = counter
	_state = state
	_camera = counter.view()
	for row: ShopStock in counter.shop.stock:
		if row != null:
			_places.append_array(_lay_out(counter.goods_for(row.item, false), row.stock_count))
	for want: ShopWant in counter.shop.wants:
		if want != null:
			_places.append_array(counter.goods_for(want.item, true))
	_state.restored.connect(_on_restored)
	_state.flag_changed.connect(_on_flag_changed)
	_stock()


# A counter can be dressed fuller than its stock (#840). Lay out only what there
# is to sell, spread along it, so nothing on show is something you can't buy.
func _lay_out(places: Array[ShopGood], count: int) -> Array[ShopGood]:
	if count <= 0 or count >= places.size():
		return places
	var kept: Array[ShopGood] = []
	for i: int in count:
		kept.append(places[(2 * i + 1) * places.size() / (2 * count)])
	for good: ShopGood in places:
		good.visible = good in kept
	return kept


func _on_restored() -> void:
	if _session != null:
		close()
	_stock()


# Something can come onto the shelf while nobody is at the counter.
func _on_flag_changed(_flag: StringName, _value: int) -> void:
	if _session == null:
		_stock()


# Shows what is there now: what's left to sell, and what the player could.
func _stock() -> void:
	_goods.clear()
	for row: ShopStock in _counter.shop.stock:
		if row == null:
			continue
		var there: bool = DialogueCondition.holds(row.requires, _state)
		var places: Array[ShopGood] = _places_for(row.item, false)
		var gaps: int = _gaps(row, places.size())
		for i: int in places.size():
			_put_out(places[i], there and (gaps & (1 << i)) == 0)
	for want: ShopWant in _counter.shop.wants:
		if want == null:
			continue
		var carried: int = 0
		if _session != null:
			for bid: ShopSession.Bid in _session.bids():
				if bid.want == want:
					carried = bid.carried
		var places: Array[ShopGood] = _places_for(want.item, true)
		for i: int in places.size():
			_put_out(places[i], _selling and i < carried)
	# While you sell, only your own things can be chosen.
	if _selling:
		_goods = _goods.filter(func(good: ShopGood) -> bool: return good.from_player)


func _put_out(good: ShopGood, there: bool) -> void:
	good.visible = there
	if there:
		_goods.append(good)


func _places_for(item: StringName, from_player: bool) -> Array[ShopGood]:
	return _places.filter(func(good: ShopGood) -> bool:
		return good.item == item and good.from_player == from_player)


# Which places have been emptied, one bit each. A save from before gaps were
# kept counted sales alone: fill in any missing from the left.
func _gaps(row: ShopStock, places: int) -> int:
	if row.stock_count < 0:
		return 0
	var remaining: int = _state.value(Shop.sold_flag(_counter.shop.id, row.item))
	var saved: int = _state.value(Shop.gaps_flag(_counter.shop.id, row.item))
	var gaps: int = 0
	for i: int in places:
		if remaining > 0 and (saved & (1 << i)) != 0:
			gaps |= 1 << i
			remaining -= 1
	for i: int in places:
		if remaining > 0 and (gaps & (1 << i)) == 0:
			gaps |= 1 << i
			remaining -= 1
	return gaps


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
	_lines.add_child(_buttons)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override(&"separation", 10)
	for button: Button in [_accept, _decline, _sell]:
		_buttons.add_child(button)
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override(&"font_size", 13)
	add_child(_purse)
	HearthUI.caption(_purse)
	_purse.add_theme_color_override(&"font_color", HearthUI.GOLD)
	_purse.add_theme_constant_override(&"outline_size", 3)
	_purse.add_theme_color_override(&"font_outline_color", Color("251521"))
	_purse.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_purse.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_purse.offset_right = -10.0
	_purse.offset_top = 8.0
	_name.modulate = Color("ffdf86")
	_actions.modulate = Color("ffedbd")


## Keep the original camera, control mode and HUD for the return to the path.
func open(session: ShopSession) -> void:
	_session = session
	_selling = false
	_session.changed.connect(_count_purse)
	_count_purse()
	_keeper = _counter.keeper
	_selected = _keeper
	var player: Player3D = session.player
	_actor = player.get_node(^"Model") as Node3D
	_hud = _find_hud(player)
	_previous = get_viewport().get_camera_3d()
	_mouse = Input.mouse_mode
	_show_actor = _actor.visible
	_actor.hide()
	(player.get_node(^"InteractionDetector/FocusArrow") as Node3D).hide()
	if _hud != null:
		_show_hud = _hud.visible
		_hud.hide()
	# The purse is written on the counter's own screen while it's open.
	for node: Node in get_tree().get_nodes_in_group(PurseChip.GROUP):
		var chip: CanvasLayer = node as CanvasLayer
		if chip != null and chip.visible:
			chip.hide()
			_hidden_chips.append(chip)
	_camera.make_current()
	# Leave the island running. The normal camera reads the right stick
	# independently of player movement, even while another camera is current.
	_had_controls = player.controls_enabled
	_had_physics = player.is_physics_processing()
	player.controls_enabled = false
	player.reset_motion()
	player.set_physics_process(false)
	if player.camera_rig != null:
		_rig_mode = player.camera_rig.process_mode
		player.camera_rig.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	_browse()


func _find_hud(player: Player3D) -> Hud3D:
	for node: Node in get_tree().get_nodes_in_group(Hud3D.GROUP):
		var hud: Hud3D = node as Hud3D
		if hud != null and hud.player == player:
			return hud
	return null


func _count_purse() -> void:
	_purse.text = "Purse: %s" % _coins(_session.pockets.coins)


static func _coins(count: int) -> String:
	return "%d %s" % [count, "coin" if count == 1 else "coins"]


func _browse() -> void:
	_inspecting = false
	_returning = false
	_traded = false
	if _selling and _session.bids().is_empty():
		_selling = false
	_stock()
	# Left to right as the customer sees them.
	_goods.sort_custom(func(a: ShopGood, b: ShopGood) -> bool:
		return _camera.unproject_position(a.middle()).x \
				< _camera.unproject_position(b.middle()).x)
	_stick_held = false
	_stick = Vector2.ZERO
	_shade.modulate.a = 0.64
	_lines.anchor_top = 0.83
	_name.hide()
	_caption.hide()
	_marker.show()
	if _selected == null or (_selected != _keeper and _selected not in _goods):
		_selected = _keeper if _goods.is_empty() else _goods[_goods.size() >> 1]
	if _selected == null and not _goods.is_empty():
		_selected = _goods[_goods.size() >> 1]
	_select(_selected)


func _select(target: Node3D) -> void:
	_highlight(false)
	_selected = target
	_highlight(true)
	var leave: String = "%s Leave" % _back_name()
	var good: ShopGood = _selected as ShopGood
	var verb: String = ""
	_marker.visible = _selected != null
	if good != null:
		_marker.position = _camera.unproject_position(good.above() + Vector3.UP * 0.05)
		verb = "Look at the %s" % good.item_file().display_name.to_lower()
	elif _selected != null:
		_marker.position = _camera.unproject_position(
				_keeper.global_position + Vector3.UP * 1.78)
		verb = _keeper.prompt()
	_actions.text = leave
	if not verb.is_empty():
		var press: String = InputGlyphs.name_of(&"interact", true)
		if not InputGlyphs.on_pad():
			press += " / " + InputGlyphs.mouse_button_name(MOUSE_BUTTON_LEFT)
		_actions.text = "%s %s     %s" % [press, verb, leave]
	if _goods.is_empty():
		_actions.text = "Sold out     " + _actions.text
	_show_buttons()


## Lays the player's own things on the counter to sell, or goes back to the
## shop's. Does nothing with nothing to sell, or with something in hand.
func set_selling(on: bool) -> void:
	if _session == null or _inspecting or on == _selling:
		return
	if on and _session.bids().is_empty():
		return
	_highlight(false)
	_selling = on
	_selected = null
	_browse()


func refresh_glyphs() -> void:
	# A thing on its way back may already be off the shelf's list, as the one spice
	# is once bought. Browsing names the buttons afresh when it lands.
	if _session == null or (_inspecting and _returning):
		return
	if _inspecting:
		# What was just said about the trade stays.
		var said: String = _actions.text
		if _selected is ShopGood:
			_describe(_selected as ShopGood)
		_actions.text = said
	elif is_instance_valid(_selected):
		_select(_selected)


# The key or button that steps back: Esc, or the right-hand face button.
func _back_name() -> String:
	return InputGlyphs.name_of(&"back")


func _show_buttons() -> void:
	_accept.visible = _inspecting
	_decline.visible = _inspecting
	_sell.visible = not _inspecting and not _session.shop.wants.is_empty()
	_decline.text = "%s Put back" % _back_name()
	var nothing: bool = _session.bids().is_empty()
	_sell.disabled = nothing
	var sell: String = InputGlyphs.pad_name(JOY_BUTTON_Y) if InputGlyphs.on_pad() \
			else InputGlyphs.name_of(&"use_tool", true)
	_sell.text = "You have nothing to sell here" if nothing else "%s %s" % [
			sell, "Back to the shop's goods" if _selling else "Sell"]


static func _hit(button: Button, at: Vector2) -> bool:
	return button.is_visible_in_tree() and not button.disabled \
			and button.get_global_rect().has_point(at)


func _highlight(on: bool) -> void:
	if _selected == null or _selected == _keeper:
		return
	for node: Node in _selected.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = _glow if on else null


func _point(at: Vector2) -> void:
	var nearest: Node3D = _keeper
	var best: float = INF
	if _keeper != null:
		best = _camera.unproject_position(
				_keeper.global_position + Vector3.UP * 1.25).distance_squared_to(at)
	for good: ShopGood in _goods:
		var distance: float = _camera.unproject_position(good.middle()).distance_squared_to(at)
		if distance < best:
			best = distance
			nearest = good
	_select(nearest)


## Move along the counter, or up to the shopkeeper.
func move_selection(direction: Vector2) -> void:
	if _session == null or _inspecting:
		return
	if _goods.is_empty() or (direction.y < -0.5 and _keeper != null):
		_select(_keeper)
		return
	var index: int = _goods.find(_selected as ShopGood)
	if index < 0:
		index = _goods.size() >> 1
	_select(_goods[posmod(index + roundi(direction.x), _goods.size())])


func _input(event: InputEvent) -> void:
	if _session == null:
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	var pad: InputEventJoypadButton = event as InputEventJoypadButton
	# The project reserves ui_cancel for Escape.
	var back: bool = pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B
	if back or event.is_action_pressed("ui_cancel"):
		_go_back()
	elif event is InputEventMouseMotion and not _inspecting:
		_point((event as InputEventMouseMotion).position)
	elif click != null:
		# Only the left button does anything here. The right one is Interact
		# elsewhere, and used to buy whatever was in hand.
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_click(click.position)
	elif (pad != null and pad.pressed and pad.button_index == JOY_BUTTON_Y) \
			or (event is InputEventKey and PadPress.pressed(event, &"use_tool")):
		set_selling(not _selling)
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


# One step back: put it down, stop selling, or leave.
func _go_back() -> void:
	if _inspecting:
		_returning = true
	elif _selling:
		set_selling(false)
	else:
		close()


func _click(at: Vector2) -> void:
	if _inspecting:
		# A click anywhere else must never buy.
		if _hit(_accept, at):
			confirm()
		elif _hit(_decline, at):
			_go_back()
	elif _hit(_sell, at):
		set_selling(not _selling)
	elif not (_sell.is_visible_in_tree() and _sell.get_global_rect().has_point(at)):
		_point(at)
		confirm()


## Talk to the shopkeeper, pick up the thing chosen, or trade the one in hand.
func confirm() -> void:
	if _session == null or _returning:
		return
	if _inspecting:
		if _amount >= 1.0:
			trade()
	elif _selected == null:
		close()
	elif _selected == _keeper:
		var player: Player3D = _session.player
		_end_browsing()
		var conversation: Conversation = Conversation.find(self)
		if _keeper.start_talking(player) and conversation.is_active():
			conversation.ended.connect(_finish_talk, CONNECT_ONE_SHOT)
		else:
			_finish_talk(&"")
	else:
		_inspect()


func _finish_talk(_tree_id: StringName) -> void:
	_restore_view()


func _inspect() -> void:
	var good: ShopGood = _selected as ShopGood
	_inspecting = true
	_highlight(false)
	_marker.hide()
	_home = good.global_transform
	var size: Vector3 = _home.basis.get_scale()
	var bounds: AABB = good.box()
	var held: Vector3 = bounds.size * size
	# How much of the world, top to bottom, the camera sees a metre away.
	var seen: float = 2.0 * tan(deg_to_rad(_camera.fov) * 0.5)
	var away: float = maxf(held[held.max_axis_index()] * HELD_AWAY, held.y / (HELD_TALL * seen)) / good.held_size
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var down: float = minf(0.5, HELD_FOOT - held.y / (away * seen) * 0.5)
	var at: Vector3 = _camera.project_position(screen * Vector2(0.5, down), away)
	var facing: Basis = _camera.global_basis.orthonormalized() \
			* Basis(Vector3.RIGHT, deg_to_rad(good.held_tilt)) \
			* Basis(Vector3.UP, deg_to_rad(good.held_turn)) * Basis.from_scale(size)
	_lifted = Transform3D(facing, at - facing * bounds.get_center())
	_interpolation = good.physics_interpolation_mode
	good.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_amount = 0.0
	_light_hand(good, at, away)
	_describe(good)
	_lines.anchor_top = 0.51
	_shade.modulate.a = 1.0
	_name.show()
	_caption.show()


func _describe(good: ShopGood) -> void:
	var item: Item = good.item_file()
	_caption.text = item.lore
	var button: String = "%s " % InputGlyphs.name_of(&"interact", true)
	_actions.text = ""
	_accept.disabled = false
	if good.from_player:
		var pays: int = _session.shop.want_for(good.item).pays
		_name.text = "%s    ·    you have %d" % [item.display_name, _carried(good.item)]
		_accept.text = "%sSell for %s" % [button, _coins(pays)]
	else:
		var offer: ShopSession.Offer = _offer(good.item)
		_name.text = "%s    ·    %s" % [item.display_name, _coins(offer.row.price)]
		var free: bool = offer.prepaid or offer.price == 0
		if offer.prepaid:
			_name.text += "  (already paid)"
		elif free:
			_name.text += "  (on the slate)"
		elif offer.price < offer.row.price:
			_name.text += "  (%s will do)" % _coins(offer.price)
		_accept.text = button + ("Take it" if free else "Buy for %s" % _coins(offer.price))
		_accept.disabled = not offer.affordable
		if offer.sold_out():
			_actions.text = "Sold out"
		elif not offer.affordable:
			_actions.text = _session.describe(ShopSession.Result.TOO_POOR, good.item)
	_show_buttons()


func _offer(item: StringName) -> ShopSession.Offer:
	for offer: ShopSession.Offer in _session.offers():
		if offer.row.item == item:
			return offer
	return null


func _carried(item: StringName) -> int:
	for bid: ShopSession.Bid in _session.bids():
		if bid.want.item == item:
			return bid.carried
	return 0


## Buy the thing in hand, or sell it if it's the player's own. The session
## keeps the stock, coin and toolbar rules, and refuses what can't be paid for.
func trade() -> ShopSession.Result:
	if _session == null or _returning or not _inspecting:
		return ShopSession.Result.NOT_FOR_SALE
	var good: ShopGood = _selected as ShopGood
	var result: ShopSession.Result = _session.sell(good.item) if good.from_player \
			else _session.buy(good.item)
	if result == ShopSession.Result.BOUGHT:
		_leave_gap(good)
	if result in [ShopSession.Result.BOUGHT, ShopSession.Result.SOLD]:
		_actions.text = _session.describe(result, good.item)
		_accept.hide()
		_decline.hide()
		_traded = true
		_returning = true
	return result


func _leave_gap(good: ShopGood) -> void:
	var row: ShopStock = _session.shop.row_for(good.item)
	if row.stock_count < 0:
		return
	var places: Array[ShopGood] = _places_for(good.item, false)
	var flag: StringName = Shop.gaps_flag(_session.shop.id, good.item)
	# What was already empty, before this sale was counted.
	var gaps: int = 0
	for i: int in places.size():
		if places[i] == good or places[i] not in _goods:
			gaps |= 1 << i
	_state.set_flag(flag, gaps)


func _process(delta: float) -> void:
	if _session == null or not _inspecting:
		return
	_amount = move_toward(_amount, 0.0 if _returning else 1.0, delta / LIFT_TIME)
	var t: float = smoothstep(0.0, 1.0, _amount)
	var pose: Transform3D = _home.interpolate_with(_lifted, t)
	if _traded:
		pose = _lifted.scaled_local(Vector3.ONE * maxf(0.001, t))
		pose.origin.y -= (1.0 - t) * 0.32
	_selected.global_transform = pose
	_hand_light.light_energy = HAND_ENERGY * t
	if _returning and _amount <= 0.0:
		_put_back()
		_browse()


func _put_back() -> void:
	_unlight_hand()
	_selected.global_transform = _home
	_selected.physics_interpolation_mode = _interpolation
	_selected.reset_physics_interpolation()
	_inspecting = false
	if _traded:
		_selected = null
		_stock()


# Lights what's held from over the customer's left shoulder, and nothing else.
func _light_hand(good: ShopGood, at: Vector3, away: float) -> void:
	for node: Node in good.find_children("*", "GeometryInstance3D", true, false):
		var part: GeometryInstance3D = node as GeometryInstance3D
		_lit_parts[part] = Vector2i(part.layers, part.cast_shadow)
		part.layers = IN_HAND
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for node: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var sun: DirectionalLight3D = node as DirectionalLight3D
		if sun.light_cull_mask & IN_HAND:
			sun.light_cull_mask &= ~IN_HAND
			_suns.append(sun)
	var facing: Basis = _camera.global_basis.orthonormalized()
	_hand_light.global_position = at + facing * (Vector3(-0.55, 0.6, 0.9) * away)
	_hand_light.omni_range = away * 4.0
	_hand_light.light_energy = 0.0
	_hand_light.show()


func _unlight_hand() -> void:
	_hand_light.hide()
	for part: GeometryInstance3D in _lit_parts:
		if is_instance_valid(part):
			part.layers = _lit_parts[part].x
			part.cast_shadow = _lit_parts[part].y as GeometryInstance3D.ShadowCastingSetting
	_lit_parts.clear()
	for sun: DirectionalLight3D in _suns:
		if is_instance_valid(sun):
			sun.light_cull_mask |= IN_HAND
	_suns.clear()


## Leave the counter, putting back anything still in hand.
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
		if player.camera_rig != null:
			player.camera_rig.process_mode = _rig_mode
	_selling = false
	_session.changed.disconnect(_count_purse)
	_session.close()
	_session = null
	# The player's own things leave the counter with them.
	_stock()
	hide()
	for chip: CanvasLayer in _hidden_chips:
		if is_instance_valid(chip):
			chip.show()
	_hidden_chips.clear()
	if is_instance_valid(_hud):
		_hud.visible = _show_hud
	Input.mouse_mode = _mouse


func _restore_view() -> void:
	_selected = null
	if is_instance_valid(_previous):
		_previous.make_current()
	if is_instance_valid(_actor):
		_actor.visible = _show_actor


func _exit_tree() -> void:
	_unlight_hand()
	if _session != null:
		_end_browsing()
