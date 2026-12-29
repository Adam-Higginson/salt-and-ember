extends "res://scripts/first_voyage/supper_walk.gd"
## One question at a time, with the same clock, inventory and interactions as supper.
const Room = preload("res://scripts/first_voyage/chart_room.gd")
const Shoal = preload("res://scripts/first_voyage/lantern_shoal.gd")
const Parts = preload("res://scripts/first_voyage/repair/boat_parts.gd")
const Repairs = preload("res://scripts/first_voyage/repair/three_repairs.gd")
const Joinery = preload("res://scripts/first_voyage/bay_joinery.gd")
const GREEN := "res://assets/third_party/tripo/beehive/beehive_green.glb"
const YELLOW := "res://assets/third_party/tripo/beehive/beehive_yellow.glb"
const STORY := &"stranded_lantern"
enum Stage { CHART, HORN, SIGHTED, BEACH }
var stage := Stage.CHART
var room := Room.new()
var shoal := Shoal.new()
var parts := Parts.new()
var apiary := Joinery.new()
var hung: bool = false
var tinderbox: bool = false
var viewing: bool = false
var _return_camera: Camera3D
var _slot: int = 0
var _interest: int = -1
var _missed_at := Vector3.INF
var _gate_hint: bool = false
var _busy: bool = false
var _ashore: bool = false
var _at_chart: bool = false
var _turn_back := Vector3.INF
var _last_landing := Vector3.INF
var _close := Camera3D.new()
var _previous: Camera3D
var _on_wall: bool = false


func _opening_page() -> StringName:
	return DayPages.CHART


func _opening_time() -> int:
	return 9 * 60 + 15


func _home_time() -> bool:
	return false


func _grapple_available() -> bool:
	return false


func _discovered() -> bool:
	# The old one-patch drawing describes a different boat.
	return false


func _build_boat() -> void:
	super()
	hull.repairs = Repairs.new()
	hull.add_child(parts)
	parts.build()
	parts.refresh(0)
	rowing.west_berth_heading = 2.65


func begin_walk() -> void:
	var den := world.get_node(^"TwinsDen") as Hut.Den
	add_child(_close)
	_close.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	den.add_child(room)
	room.build()
	room.arrange(false, false)
	world.add_child(shoal)
	shoal.build()
	world.add_child(apiary)
	var terrain := world.get_node(^"Island/Terrain") as Terrain3D
	apiary.position = Vector3(-21, GroundSnap.height_at(terrain, -21, 93), 93)
	for i: int in [-1, 0, 1]:
		var x: float = apiary.position.x + i * 1.14
		var y: float = GroundSnap.height_at(terrain, x, 93) - apiary.position.y
		var at := Vector3(i * 1.14, y, 0)
		var hive := apiary.art(GREEN if i == 0 else YELLOW, at, Vector3(0.96, 1.15, 0.95), i * -0.14)
		if hive.model == null:
			apiary.box(at + Vector3.UP * 0.5, Vector3(0.8, 1, 0.8), apiary.oak)
		apiary.solid(at + Vector3.UP * 0.5, Vector3(0.87, 1, 0.87))
	_grow(terrain)
	super()
	_gate()


func _grow(terrain: Terrain3D) -> void:
	for i: int in 22:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var at := Vector3(side * (1.69 + 0.62 * sin(i * 1.57) + 0.68), 0, sin(i * 0.84) * 1.62)
		var point: Vector3 = apiary.to_global(at)
		at.y = GroundSnap.height_at(terrain, point.x, point.z) - apiary.global_position.y - 0.08
		var flora: String = [Planting.COW_PARSLEY, Planting.FOXGLOVE, Planting.FERN_BANK][i % 3]
		var shape := Vector3(0.64, 0.76 + 0.24 * cos(i), 0.64)
		if i % 3 == 2:
			shape = Vector3(1.65, 0.57, 1.34)
		apiary.art(flora, at, shape, i * 1.4)


func _gate() -> void:
	# The campaign's Boundary encloses the entire OLD wood, cutting across the
	# new path to the den. Only close the actual gate between the posts.
	var hinge := world.get_node(^"ShrineWood/WoodGate/Hinge") as StaticBody3D
	hinge.rotation.y = 0
	hinge.collision_layer = IslandPiece.SOLID_LAYER


func _afternoon() -> void:
	super()
	if stage < Stage.BEACH:
		days.clock.pause(self)


func _ramble(delta: float) -> void:
	if stage < Stage.BEACH:
		if not _at_chart and not _walker.is_walking:
			_at_chart = true
			var to_chart := PackedVector3Array()
			for p: Vector3 in [Vector3(-1.68, -0.96, 3.91), Vector3(-1.68, 0, 2.2),
					Vector3(-1.38, 0, -0.26), Vector3(0.05, 0, -0.64)]:
				to_chart.append(room.to_global(p))
			_travel(Leg.WOOD, to_chart)
			_walker.speed = 1.75
		elif not _walker.is_walking:
			clem.face_towards(player.global_position)
		return
	if not _aboard() and not rowing.at_island():
		super(delta)


func _within_den(here: Vector3) -> bool:
	var foot := room.to_local(here)
	if foot.y >= -2.6 and here.distance_to(_start) <= 16.5:
		if foot.y >= 1.3 or (foot.z >= -2.95 and foot.z <= 6.6 \
				and foot.x >= -6.25 and foot.x <= 3.95):
			return true
	# The winding ramp leaves the clearing on its last bend. Include the
	# actual collision path and room to jump, even at its outer handrail.
	var den := room.get_parent() as Hut.Den
	for tread: Vector3 in den.nest.stair_line:
		var d := foot - tread
		if d.y >= -0.6 and d.y <= 2.4 and Vector2(d.x, d.z).length() < Hut.Den.Nest.LAND + 0.4:
			return true
	return false


func _physics_process(delta: float) -> void:
	if viewing or _busy:
		return
	super(delta)
	if not _ready_to_play or not player.controls_enabled or talk.is_active() or notes.page.visible \
			or _presenting or _aboard() or pool.active or wood.active():
		return
	var here: Vector3 = player.global_position
	if stage < Stage.BEACH:
		if not _within_den(here):
			if stage == Stage.CHART:
				if not _turn_back.is_finite():
					notes.tell("Clem needs a hand with the chart on the table in our den.")
					_turn_back = here
				var landing := _last_landing if _last_landing.is_finite() else Hut.Den.ENTRY
				player.global_position = landing
				player.reset_motion()
				player.reset_physics_interpolation()
				safe = landing
				return
			if stage == Stage.SIGHTED:
				_suggest()
			elif not _missed_at.is_finite():
				_offer_glass()
			elif here.distance_to(_missed_at) > 3.0:
				_report()
		else:
			_missed_at = Vector3.INF
			if player.is_on_floor() and stage == Stage.CHART:
				if _turn_back.distance_to(here) > 1.5:
					_turn_back = Vector3.INF
				_last_landing = here
		return
	if _at_gate() and not _gate_hint:
		_gate_hint = true
		notes.tell("Tess’s latch is down. She opens up at the supper bell.")
	elif not _at_gate():
		_gate_hint = false
	if here.distance_to(wreck.bow.global_position) < 10 and not _ashore and here.distance_to(clem.global_position) < 9:
		_ashore = true
		clem.head.say_now("Past the wreck. See those white rocks? There’s our lantern.")
	if wreck.fed and here.distance_to(wreck.bow.global_position) < 3.5:
		_gather(&"timber")
	if reef.chest.is_opened():
		_gather(&"rowlock")


func _gather(part: StringName) -> void:
	if hull.repairs.gather(part):
		_slot = Repairs.PARTS.find(part)
		notes.tell("Kept a %s for our boat." % Repairs.LABELS[Repairs.PARTS.find(part)])
		_save()


func _sound_horn() -> void:
	if not hung or stage != Stage.CHART:
		return
	stage = Stage.HORN
	notes.tell("", 0)
	shoal.horn()
	clem.head.say_now("Seven! Wait… what’s that shining in the water?")
	_save()


func _say(section: StringName) -> int:
	clem.head.hush(true)
	var near: bool = player.global_position.distance_to(clem.global_position) < 4.6
	if not talk.preview(DialogueLibrary.find(STORY), player, clem if near else null,
			section, DialogueState.new()):
		return -1
	await talk.set_aside
	if _close.current:
		_release_detail()
	return talk.selected_choice()


func _offer_glass() -> void:
	_busy = true
	var choice: int = await _say(&"horn")
	_busy = false
	if choice == 0:
		_watch()
	elif choice == 1:
		_report(false)


func _report(explain: bool = true) -> void:
	if explain:
		_busy = true
		await _say(&"report")
		_busy = false
	shoal.settle(true)
	_sighted()
	_suggest()


func _watch() -> void:
	viewing = true
	_return_camera = get_viewport().get_camera_3d()
	player.controls_enabled = false
	player.camera_rig.set_process_unhandled_input(false)
	_hud.hide()
	notes.glass(true)
	notes.badge.hide()
	notes.talking = false
	notes.tell("", 0)
	shoal.begin(hut.lookout_eye(), stage >= Stage.SIGHTED)


func _sighted() -> void:
	if stage != Stage.HORN:
		return
	stage = Stage.SIGHTED
	_write(DayPages.ROCKS)


func _suggest() -> void:
	_busy = true
	await _say(&"found")
	stage = Stage.BEACH
	_busy = false
	_afternoon()
	_save()


func _process(delta: float) -> void:
	if not viewing:
		super(delta)
		if _ready_to_play and _aboard() and not notes.page.visible:
			notes.prompt.text = _hint()
		return
	shoal.advance(delta)
	# Credit the sighting on contact even if the player lowers the glass
	# while the second rim is still rocking into place.
	if shoal.lantern.touched:
		_sighted()
		notes.badge.hide()
	notes.prompt.text = ""
	if stage >= Stage.SIGHTED and shoal.elapsed >= Shoal.LENGTH:
		notes.prompt.text = "%s  Lower the glass" % InputGlyphs.name_of(&"back")


func _input(event: InputEvent) -> void:
	if not viewing:
		if not _busy:
			super(event)
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_back") \
			or event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		viewing = false
		_return_camera.make_current()
		shoal.settle(stage >= Stage.SIGHTED)
		notes.glass(false)
		_hud.show()
		player.camera_rig.set_process_unhandled_input(true)
		player.controls_enabled = true
		if stage == Stage.SIGHTED:
			_suggest()
		elif stage == Stage.HORN:
			_missed_at = player.global_position
			notes.tell("Clem’s still watching the white rocks. Ask for another look.")


func _local_action() -> String:
	if _ready_to_play and _aboard():
		return _boat_action()
	if not _ready_to_play or _busy or viewing or notes.page.visible or talk.is_active() \
			or not player.controls_enabled or wood.active() or _aboard():
		return ""
	var here: Vector3 = player.global_position
	var local: Vector3 = room.to_local(here)
	if absf(local.y) < 0.85:
		if not tinderbox and local.x < -0.58 and local.distance_to(Room.TIN) < 1.22:
			return "Pack the tinderbox"
		if not lunch.learned and local.x > 0.48 and local.distance_to(Room.RECIPE) < 1.22:
			return "Read Gran’s recipe"
	if stage == Stage.HORN and (_missed_at.is_finite() or here.distance_to(hut.lookout_station()) < 2.6 or \
			local.distance_to(Hut.Den.TABLE) < 2.1):
		return "Look for the glint in the water"
	if stage == Stage.SIGHTED:
		return "Talk to Clem about the lantern"
	if stage >= Stage.BEACH and here.distance_to(hut.lookout_station()) < 2.6:
		return "Look at Gull’s Rest"
	if absf(local.y) < 0.85:
		if not hung and local.distance_to(Room.DESK) < 2.0:
			return "Hang our chart with Clem"
	if stage < Stage.BEACH:
		return "Talk to Clem" if _beside_clem() else ""
	if here.distance_to(apiary.global_position) < 2.5 and not ((hull.repairs.loose | hull.repairs.fitted) & 2):
		return "Take a scrap of beeswax"
	if rowing.can_board() and not world.swimmer.is_under():
		if not hull.is_discovered():
			return "Try to launch our boat"
		if hull.is_repaired():
			return "Take the oars"
		var bit: int = 1 << _slot
		if hull.repairs.seen & hull.repairs.loose & bit:
			return "Fit the %s" % Repairs.LABELS[_slot]
		return "Inspect the boat with Clem"
	if hull.is_repaired() and rowing.can_recall():
		return "Call the boat over"
	if _at_gate():
		return "Check the wood gate"
	if finds.at_workbench(here):
		return "Check our repair supplies"
	return ""


func _action() -> String:
	if _aboard():
		return _boat_action()
	var local: String = _local_action()
	if not local.is_empty() or stage < Stage.BEACH or _busy:
		return local
	return super()


func _use() -> void:
	if _aboard():
		_use_boat()
		return
	var action: String = _local_action()
	match action:
		"Look for the glint in the water", "Look at Gull’s Rest":
			_watch()
		"Talk to Clem about the lantern":
			_suggest()
		"Pack the tinderbox":
			tinderbox = true
			room.arrange(hung, true)
			notes.tell("Tinderbox packed. Dry tinder will catch a spark.")
			_save()
		"Read Gran’s recipe":
			lunch.learned = true
			notes.stock_unread = true
			notes.recipe_badge.flash()
			_write(DayPages.LUNCH)
			notes.tell("Gran’s fish stock. A bowl before a dive doubles your breath.")
		"Hang our chart with Clem":
			_busy = true
			_place(room.to_global(Vector3(-0.58, 0.02, -0.33)))
			_rejoin(room.to_global(Vector3(0.37, 0.01, -0.37)))
			_leg = Leg.WOOD
			_at_chart = true
			player.face_towards(room.to_global(Room.DESK))
			_frame_detail(room, Vector3(-0.67, 1.56, 2.11), Vector3(-0.06, 0.73, 0.18), 46)
			_on_wall = false
			talk.line_said.connect(_chart_line)
			await _say(&"hang")
			talk.line_said.disconnect(_chart_line)
			hung = true
			room.arrange(true, tinderbox)
			_release_detail()
			_busy = false
			_sound_horn()
		"Talk to Clem":
			if stage == Stage.HORN:
				_offer_glass()
			else:
				_say(&"home")
		"Take a scrap of beeswax":
			_gather(&"wax")
		"Check the wood gate":
			notes.tell("Tess opens the wood gate at supper. Back to the stream for now.")
		"Check our repair supplies":
			notes.tell(_lead())
		"":
			if _beside_clem():
				if wood.nearby() and not wood.given:
					_chat(&"stick")
				elif not hull.is_discovered():
					_say(&"path")
				else:
					_say(&"fixed" if hull.is_repaired() else Repairs.PARTS[_interest if _interest >= 0 else _slot])
			else:
				super()
		_:
			_inspect()


func _chart_line(_speaker: Person) -> void:
	if not _on_wall:
		_on_wall = true
		return
	room.arrange(true, tinderbox)
	_frame_detail(room, Vector3(1.17, 1.39, 0.45), Vector3(0.61, 1.04, -1.38), 49)


func _frame_detail(anchor: Node3D, eye: Vector3, subject: Vector3, angle: float) -> void:
	if not _close.current:
		_previous = get_viewport().get_camera_3d()
	_close.global_position = anchor.to_global(eye)
	_close.look_at(anchor.to_global(subject))
	_close.fov = angle
	var lens := CameraAttributesPractical.new()
	var distance := eye.distance_to(subject)
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = distance + 0.74
	lens.dof_blur_far_transition = 4.5
	lens.dof_blur_near_enabled = true
	lens.dof_blur_near_distance = maxf(0.1, distance - 0.95)
	lens.dof_blur_near_transition = 1.2
	lens.dof_blur_amount = 0.14
	_close.attributes = lens
	_close.make_current()


func _release_detail() -> void:
	if _close.current and is_instance_valid(_previous):
		_previous.make_current()


func _look_in() -> void:
	_frame_detail(hull, Vector3(3.7, 0.43, 0.26), Vector3(0, -0.09, 0), 37)


func _arrive() -> void:
	super()
	clem.set_present(true)
	_rejoin(player.global_position + Vector3.RIGHT * 0.85)


func _inspect() -> void:
	if hull.is_repaired():
		_use_boat()
		if _aboard():
			clem.set_present(false)
		return
	if not hull.is_discovered():
		_busy = true
		if clem.global_position.distance_to(player.global_position) > 6:
			_walker.stop()
			_rejoin(DayRowing.WEST_PIER + Vector3(0.68, 0, 0.49))
		clem.face_towards(rowing.boat.global_position)
		_look_in()
		discovery.use(false)
		await _say(&"leak")
		hull.discover()
		_busy = false
		_write(DayPages.REPAIRS)
		return
	var kit := hull.repairs
	var index: int = _slot
	if not (kit.seen & kit.loose & (1 << index)):
		_busy = true
		_look_in()
		index = await _say(&"inspect")
		_busy = false
		if index < 0 or index >= Repairs.PARTS.size():
			return
		if kit.fitted & (1 << index):
			notes.tell("That %s is holding." % Repairs.LABELS[index])
			return
	if kit.fit(index):
		if _interest == index:
			_interest = -1
		hull._refresh()
		parts.refresh(kit.fitted)
		clem.head.say_now("I’ll hold her steady. There!" if not kit.ready() else "She floats!")
		notes.tell("Fitted the %s." % Repairs.LABELS[index])
	else:
		kit.inspect(index)
		_interest = index
		_busy = true
		_look_in()
		await _say(Repairs.PARTS[index])
		_busy = false
		_write(DayPages.LEADS[index])
	_next_fault(index)
	_save()


func _next_fault(index: int) -> void:
	var kit := hull.repairs
	for mask: int in [kit.loose & kit.seen, 7 & ~kit.seen, 7 & ~kit.fitted]:
		for i: int in 3:
			var slot: int = (index + i + 1) % 3
			if mask & (1 << slot):
				_slot = slot
				return


func _lead() -> String:
	if not hull.is_discovered():
		return "Follow the stream to our red boat"
	if hull.is_repaired():
		return "Row out to Gull’s Rest"
	for i: int in 3:
		if hull.repairs.loose & (1 << i):
			return "Take the %s to our boat" % Repairs.LABELS[i]
	if _interest >= 0:
		return Repairs.CLUES[_interest]
	for i: int in 3:
		if (hull.repairs.seen & ~hull.repairs.fitted) & (1 << i):
			return Repairs.CLUES[i]
	return "Check the %s with Clem" % Repairs.FAULTS[_slot]


func _evening_goal() -> String:
	if stage == Stage.CHART:
		return "Hang the chart with Clem in our den"
	if stage == Stage.HORN:
		return "Something in the water • Look through the glass or ask Clem"
	if stage == Stage.SIGHTED:
		return "Tell Clem how to reach the lantern"
	if _aboard():
		return "Gull’s Rest" + _bearing(DayRowing.ISLAND_BERTH)
	if wood.active():
		return wood.hint()
	if rowing.can_board():
		return "" if not hull.is_repaired() else "She floats!"
	return _lead()


func _save() -> void:
	if not _ready_to_play or _busy:
		return
	book.sections["stranded"] = {"stage": stage, "hung": hung, "tin": tinderbox,
			"slot": _slot, "interest": _interest, "ashore": _ashore, "at_chart": _at_chart}
	super()


func _load_checkpoint() -> bool:
	if not super():
		return false
	var saved: Dictionary = book.section("stranded")
	stage = saved.get("stage", Stage.CHART)
	_last_landing = Vector3.INF
	_turn_back = Vector3.INF
	hung = saved.get("hung", false) or stage > Stage.CHART
	tinderbox = saved.get("tin", false)
	_missed_at = Vector3.INF
	_interest = saved.get("interest", -1)
	_interest = clampi(_interest, -1, 2)
	_slot = saved.get("slot", 0)
	_slot = clampi(_slot, 0, 2)
	_ashore = saved.get("ashore", false)
	_at_chart = saved.get("at_chart", false)
	room.arrange(hung, tinderbox)
	shoal.settle(stage >= Stage.SIGHTED)
	parts.refresh(hull.repairs.fitted)
	clem.set_present(not _aboard())
	_gate()
	_afternoon()
	return true
