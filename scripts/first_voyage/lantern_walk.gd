extends "res://scripts/first_voyage/supper_walk.gd"
## One question at a time, with the same clock, inventory and interactions as supper.
const Room = preload("res://scripts/first_voyage/chart_room.gd")
const Shoal = preload("res://scripts/first_voyage/lantern_shoal.gd")
const Parts = preload("res://scripts/first_voyage/repair/boat_parts.gd")
const Repairs = preload("res://scripts/first_voyage/repair/three_repairs.gd")
const HoneyFinds = preload("res://scripts/first_voyage/home_shelf/island_finds.gd")
const HONEY := preload("res://data/items/meadow_honey.tres")
const Fire = preload("res://scripts/first_voyage/bay_fire.gd")
const STORY := &"stranded_lantern"
const Recovery = preload("res://scripts/first_voyage/lift/sequence.gd")
const INSPECT := "Inspect the brass lantern"
# The straight bearing to the island cuts through the western cliffs.
const POINT := Vector3(-95, 0, 62)
const OUTER_BANK := Vector3(-95, 0, 36)
const BEACH_MOUTH := Vector3(-51, 0, -29)
enum Stage { CHART, HORN, SIGHTED, BEACH }
var stage := Stage.CHART
var room := Room.new()
var shoal := Shoal.new()
var parts := Parts.new()
var apiary := Fire.new()
var hung: bool = false
var tinderbox: bool = false
var viewing: bool = false
var _return_camera: Camera3D
var _slot: int = 0
var _interest: int = -1
var _missed_at := Vector3.INF
var _gate_hint: bool = false
var _busy: bool = false
var _movie: Recovery
var _carried_lamp: Node3D
var _hud_mode: ProcessMode
var _ashore: bool = false
var _pulled: bool = false
var _homeward: bool = false
var _at_chart: bool = false
var _turn_back := Vector3.INF
var _last_landing := Vector3.INF
var _close := Camera3D.new()
var _previous: Camera3D
var _on_wall: bool = false
var _hill := PackedVector3Array()
var _fork: int
var strand := preload("res://scripts/first_voyage/strand.gd").new()
var glass_trail := preload("res://scripts/first_voyage/shore_glass.gd").new()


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
	gull.beach_landing = true
	rowing.protect_chalk_shore()
	rowing.add_wake(days.sky)
	hull.repairs = Repairs.new()
	hull.add_child(parts)
	parts.build()
	parts.refresh(0)
	rowing.west_berth_heading = 2.65
	rowing.west_launch_heading = atan2(DayRowing.WEST.x - POINT.x, DayRowing.WEST.z - POINT.z)
	rowing.boat.stroked.connect(_first_pull)
	_rings.hide()
	_rings.set_process(false)
	var crossing := preload("res://scripts/first_voyage/rowing/crossing.gd").new()
	world.add_child(crossing)
	crossing.setup(rowing)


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
	super()


# Install the interactions before the first journal entry triggers autosave.
func _offer_resume() -> void:
	wood.guard_net(lunch, home.finds)
	wreck.enable_salvage()
	wreck.timber.freed.connect(_gather.bind(&"timber"))
	apiary.setup(world, player, lunch.fire)
	var jar := HoneyFinds.Source.new("meadow_honey", HONEY.id,
			apiary.to_global(Vector3(0.98, 0.35, -0.75)), "Take meadow honey",
			"Wildflower honey for the pantry.", true)
	jar.shown = ItemModel.build(ItemInstance.new(HONEY))
	apiary.add_child(jar.shown)
	jar.shown.global_position = jar.at
	var ground := world.get_node(^"Island/Terrain") as Terrain3D
	GroundSnap.drop(jar.shown, ground, 0.0, true)
	home.finds.add_source(jar)
	world.add_child(strand)
	strand.build()
	world.add_child(glass_trail)
	var den := room.get_parent() as Hut.Den
	glass_trail.build(player, ground, den.nest, pool.to_global(pool._log_point(0.48)))
	glass_trail.pocketed.connect(_pocket_glass)
	apiary.hint.connect(_fire_hint)
	apiary.harvested.connect(_gather.bind(&"wax"))
	apiary.gathered.connect(_picked_heather)
	apiary.smoked.connect(_quiet_bees)
	lunch.hot = apiary.lit
	_gate()
	super()


func _pocket_glass() -> void:
	if days.pages.written.has(DayPages.TIDEGLASS):
		_save()
	else:
		_write(DayPages.TIDEGLASS)


func _earned(item: StringName) -> void:
	if item == HONEY.id or item == &"blackberries":
		_prizes.append(item)
	else:
		super(item)


func _fire_hint(text: String) -> void:
	notes.tell(text)


func _picked_heather() -> void:
	_prizes.append(&"heather")


func _quiet_bees() -> void:
	_write(DayPages.SMOKE)
	if player.global_position.distance_to(clem.global_position) < 8:
		clem.head.say_now("Listen. They’ve gone quiet!")


func _has_part(bit: int) -> bool:
	return ((hull.repairs.loose | hull.repairs.fitted) & bit) != 0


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
	if rowing.at_island():
		# Once we return to the berth, wait together until the player heads
		# back inland. The journal also keeps this true after a reload.
		if _recovered() and player.global_position.distance_to(Recovery.PLAYER_MARK) < 2.2:
			if _walker.is_walking:
				_walker.stop()
			clem.face_towards(player.global_position)
			return
		strand.explore(delta, _walker, clem, player)
	elif not _aboard():
		super(delta)


# Continue the bridge path in both directions. The shrine is a branch off
# the hut trail. Join it at the fork so Clem never cuts across the ravine.
func _coast_path() -> PackedVector3Array:
	var path := super()
	var hill := PackedVector3Array()
	var ground := world.get_node(^"Island/Terrain") as Terrain3D
	var trail := world.get_node(^"ShrineWood/TroddenGrass") as GrassPath
	for i: int in range(trail.points.size() - 1, 2, -1):
		var point := trail.to_global(trail.points[i])
		point.y = GroundSnap.height_at(ground, point.x, point.z)
		hill.append(point)
	for i: int in range(5, 0, -1):
		var mark: Vector2 = Planting.WOOD_PATH[i]
		var point := BayFrame.point(mark.x, mark.y, 0)
		point.y = GroundSnap.height_at(ground, point.x, point.z)
		hill.append(point)
	_fork = Planting.HUT_PATH.size() - 1 - Planting.HUT_PATH.find(Planting.WOOD_PATH[0])
	_hill = hill
	# Follow the inland side of the beach, outside the crab’s leash.
	for step: Vector2 in [Vector2(-68, 62), Vector2(-68, 57), Vector2(-70, 53), Vector2(-71, 48)]:
		path.append(Vector3(step.x, GroundSnap.height_at(ground, step.x, step.y), step.y))
	return path


func _follow_bay(delta: float) -> void:
	# The hut and shrine paths share the bridge. Use the shrine branch only
	# while one of the twins is up there, retaining the original den approach.
	var fork := _outbound[_fork]
	var shrine := false
	for feet: Vector3 in [player.global_position, clem.global_position]:
		if feet.y > fork.y and feet.distance_squared_to(_hill[-1]) < feet.distance_squared_to(fork):
			shrine = true
	if not shrine:
		super(delta)
		return
	var coast := _outbound
	var bank := _bank_end
	_outbound = _hill.duplicate()
	_outbound.append_array(coast.slice(_fork))
	_bank_end += _hill.size() - _fork
	super(delta)
	_outbound = coast
	_bank_end = bank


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
	if reef.chest.is_opened():
		_gather(&"rowlock")


func _gather(part: StringName) -> void:
	if hull.repairs.gather(part):
		if part == &"wax" or part == &"timber":
			_prizes.append(&"wax" if part == &"wax" else &"sound_plank")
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
	if _recovered():
		_hide_stranded()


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
	if _movie != null:
		return
	if not viewing:
		super(delta)
		if _ready_to_play and _aboard() and not notes.page.visible:
			# Keep one direction at a time, clear of the toolbar and Clem.
			notes.prompt.text = ""
			var hint := _rowing_hint()
			if not hint.is_empty():
				notes.objective.text = hint
			# Don't immediately suggest undoing the launch. Landing still
			# works and its prompt returns when we stop or turn back.
			if _leaving_shore():
				_detector.clear_busy()
				_detector.focused = null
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
	if _movie != null:
		get_viewport().set_input_as_handled()
		if event.is_action_pressed(&"skip_cutscene") or event.is_action_pressed(&"menu_back") \
				or event.is_action_pressed(&"ui_cancel"):
			_movie.skip()
		elif _movie.talk.is_active():
			_movie.talk._unhandled_input(event)
		return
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
		if _recovered():
			_hide_stranded()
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
	# The ledge is inside the boarding radius. Inspection must win at the lamp.
	if rowing.at_island() and not _recovered() and not world.swimmer.is_swimming() \
			and here.distance_to(Shoal.REST) < 2.05 and player.is_on_floor():
		return INSPECT
	if not world.swimmer.is_swimming() and not pool.active:
		var fire_action := apiary.action(tinderbox, _has_part(2))
		if not fire_action.is_empty():
			return fire_action
		# At the pot or the net, keep the interaction available beside Clem.
		var cooking: String = lunch.action()
		if not cooking.is_empty():
			return cooking
		if _has_part(2) and here.distance_to(apiary.global_position) < 3.0:
			if home.finds.prompt() == "Take meadow honey":
				return home.finds.prompt()
		var wreck_action: String = wreck.action()
		if not wreck_action.is_empty():
			return wreck_action
		if wood.nearby():
			if not wood.given and (_beside_clem() or wood.by_stick()):
				return "Ask Clem for a stick" if _beside_clem() else "Pick up a fallen stick"
			if home.finds.prompt() == "Pick the blackberries":
				return home.finds.prompt()
	if rowing.can_board() and not world.swimmer.is_under():
		if not hull.is_discovered():
			return "Try to launch our boat"
		if hull.is_repaired():
			return "Take the oars with Clem"
		var bit: int = 1 << _slot
		if hull.repairs.seen & hull.repairs.loose & bit:
			return "Fit the %s" % Repairs.LABELS[_slot]
		return "Inspect the boat with Clem"
	if hull.is_repaired() and rowing.can_recall():
		return "Call the boat over"
	if rowing.at_island() and _beside_clem():
		return "Talk to Clem"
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
	if action == INSPECT:
		_start_recovery()
		return
	if rowing.at_island() and action == "Talk to Clem":
		_walker.pause_for(2.6, player.global_position)
		if clem.global_position.x < -46:
			clem.head.say_now("See that blue paint? There’s a whole boat under the sand.")
		else:
			clem.head.say_now("Look through the arch. The waves keep filling that little pool.")
		return
	if not action.is_empty() and stage == Stage.BEACH:
		if action == wreck.action():
			var result: String = wreck.use()
			if not result.is_empty():
				notes.tell(result)
			_save()
			return
		if action == apiary.action(tinderbox, _has_part(2)) and apiary.use(action):
			lunch.hot = apiary.lit
			_save()
			return
		if action == lunch.action():
			_use_lunch()
			return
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
			notes.tell("Gran’s broth. Drink from the flask for 50% more air for 5 minutes.")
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
		"Ask Clem for a stick", "Pick up a fallen stick":
			if _beside_clem() and await _say(&"branch") != 0:
				return
			if wood.give():
				_write(DayPages.STICK)
				_save()
				await _present(&"branch")
			else:
				notes.tell("Make room for the stick first.")
		"Pick the blackberries", "Take meadow honey":
			home.finds.use()
			_save()
		"Check the wood gate":
			notes.tell("Tess opens the wood gate at supper. Back to the stream for now.")
		"Check our repair supplies":
			notes.tell(_lead())
		"":
			if _beside_clem():
				if not hull.is_discovered():
					_say(&"path")
				elif hull.repairs.loose:
					_say(&"return_parts")
				elif _interest == 0 and lunch.net_taken:
					_say(&"fish")
				else:
					_say(&"fixed" if hull.is_repaired() else Repairs.PARTS[_interest if _interest >= 0 else _slot])
			else:
				super()
		_:
			_inspect()


# In First Voyage the pages themselves are saved. The entry and the
# recovered lamp are one deed, even on skip or loading an older voyage.
func _recovered() -> bool:
	return days.pages.written.has(DayPages.BRASS)


func _hide_stranded() -> void:
	shoal.lantern.hide()
	shoal._shadow(false)


func _start_recovery() -> void:
	if _movie != null or _recovered():
		return
	_save()
	_busy = true
	_return_camera = get_viewport().get_camera_3d()
	_walker.stop()
	clem.head.hush(true)
	clem.hide()
	player.controls_enabled = false
	player.camera_rig.set_process_unhandled_input(false)
	player.hide()
	_hide_stranded()
	_detector.clear_busy()
	_detector.focused = null
	_hud_mode = _hud.process_mode
	_hud.process_mode = Node.PROCESS_MODE_DISABLED
	_hud.hide()
	notes.hide()
	_movie = Recovery.new()
	world.add_child(_movie)
	days.clock.pause(_movie)
	_movie.finished.connect(_finish_recovery, CONNECT_ONE_SHOT)
	_movie.start(world, Game.look == PlayerLook.Body.GIRL)


func _finish_recovery() -> void:
	var walked := _movie.elapsed >= Recovery.LENGTH
	if walked:
		_close.global_transform = _movie.camera.global_transform
		_close.fov = _movie.camera.fov
	days.clock.resume(_movie)
	_movie.queue_free()
	_movie = null
	safe = Recovery.PLAYER_MARK + Vector3.UP * .05
	_place(safe)
	player.face_towards(DayRowing.ISLAND_BERTH)
	_rejoin(Recovery.CLEM_MARK)
	clem.face_towards(DayRowing.ISLAND_BERTH)
	clem.snap_turn()
	strand.pause = 2.4
	player.show()
	clem.show()
	player.camera_rig.look_along((DayRowing.ISLAND_BERTH - safe).slide(Vector3.UP))
	if walked:
		player.camera_rig.hold_shot(_close, true)
		player.camera_rig.release_shot()
	player.camera_rig.reframe()
	_return_camera.make_current()
	player.camera_rig.set_process_unhandled_input(true)
	player.controls_enabled = true
	_hud.process_mode = _hud_mode
	_hud.show()
	notes.show()
	_busy = false
	_write(DayPages.BRASS)
	_sync_lantern()


func _sync_lantern() -> void:
	if _recovered():
		_hide_stranded()
		if _carried_lamp == null:
			# Carry on the belt to leave both hands free for oars and tools.
			_carried_lamp = Shoal.SHELL.instantiate() as Node3D
			_carried_lamp.name = "BrassLantern"
			player.get_node(^"Model").add_child(_carried_lamp)
			_carried_lamp.scale = Vector3.ONE * 1.30
			_carried_lamp.position = Vector3(0.27, 0.40, 0.13)
			var glass := ShaderMaterial.new()
			glass.shader = preload("res://scripts/first_voyage/lift/glass.gdshader")
			for pane: Node in _carried_lamp.find_children("*Glass*", "MeshInstance3D", true, false):
				(pane as MeshInstance3D).material_override = glass
	if _carried_lamp != null:
		_carried_lamp.visible = _recovered() and not _aboard()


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


# This outing belongs to both twins. The village timetable normally decides
# who comes along, but here the walking twin is already lent to the story.
func _crew(aboard: bool) -> void:
	_hud.rowing = aboard
	if _carried_lamp != null:
		_carried_lamp.visible = _recovered() and not aboard
	if aboard:
		days.mate.along = true
		_walker.stop()
	super(aboard)


func _first_pull() -> void:
	if _aboard() and not _pulled:
		_pulled = true
		_save()


func _at_sea(delta: float) -> void:
	# Leave the golden lights and their journal entry to the lens outing.
	_check_recovery(delta)


func _leaving_shore() -> bool:
	if not rowing.can_land() or rowing.near_island() != _homeward:
		return false
	var away := rowing.boat.global_position - (DayRowing.ISLAND if _homeward else DayRowing.WEST_PIER)
	return rowing.boat.velocity.dot(Vector2(away.x, away.z).normalized()) > 0.5


func _boat_action() -> String:
	if not _aboard():
		return super()
	if not rowing.can_land():
		return ""
	if rowing.near_island():
		return "Step ashore" if _homeward else "Land at Gull’s Rest"
	return "Land at home" if _homeward else "Step ashore"


func _rowing_hint() -> String:
	if _return_time > 0.0:
		return _hint()
	if not _pulled:
		return "%s   Row and steer" % InputGlyphs.name_of(InputGlyphs.WALK)
	# Leave the view clear under way. The corner prompt handles landing.
	if rowing.can_land() or (rowing.boat.velocity.length() > 0.6 and not rowing.near_limit()):
		return ""
	return "Hold %s to return to shore" % InputGlyphs.name_of(&"interact")


# Steering follows the bow even while the player looks over the side.
func _bearing(target: Vector3) -> String:
	if not _aboard():
		return super(target)
	var offset := target - rowing.boat.global_position
	var forward := Rowboat.forward_of(rowing.boat.heading)
	var ahead := Vector3(forward.x, 0, forward.y)
	var angle := ahead.signed_angle_to(offset.slide(Vector3.UP), Vector3.UP)
	var arrow := "↑" if absf(angle) < 0.17 else ("←" if angle > 0 else "→")
	# Only count down to a named landing. Bends around the cliffs
	# just steer the bow, so the distance never resets at a turn.
	if target == POINT or target == OUTER_BANK or (_homeward and target == BEACH_MOUTH):
		return "   " + arrow
	var landing := DayRowing.WEST if _homeward else DayRowing.ISLAND_BERTH
	return "   %s %d m" % [arrow, roundi(landing.distance_to(rowing.boat.global_position))]


func _course() -> String:
	var here := rowing.boat.global_position
	if _homeward:
		if here.z < BEACH_MOUTH.z - 6:
			return "Out of the inlet" + _bearing(BEACH_MOUTH)
		if here.z < OUTER_BANK.z - 6:
			return "Round the headland" + _bearing(OUTER_BANK)
		if here.z < POINT.z - 6:
			return "Round the headland" + _bearing(POINT)
		return "Our beach" + _bearing(DayRowing.WEST)
	if here.z > POINT.z - 2 and here.x > POINT.x + 3:
		return "Past the headland" + _bearing(POINT)
	if here.z > OUTER_BANK.z + 4:
		return "Round the headland" + _bearing(OUTER_BANK)
	if here.z > BEACH_MOUTH.z + 6:
		return "Gull’s Rest" + _bearing(BEACH_MOUTH)
	return "Gull’s Rest" if rowing.near_island() else "Gull’s Rest" + _bearing(DayRowing.ISLAND_BERTH)


func _arrive() -> void:
	if rowing.at_island():
		safe = player.global_position
		player.camera_rig.look_along(Vector3.FORWARD)
		strand.next_stop = 0
		strand.pause = 1.3
	else:
		super()
	clem.set_present(true)
	_walker.follow_ground = false
	_rejoin(player.global_position + Vector3.RIGHT * 0.85)


func _inspect() -> void:
	if hull.is_repaired():
		_homeward = rowing.at_island()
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
		var topic: StringName = Repairs.PARTS[index]
		if kit.loose & (1 << index):
			topic = [&"have_timber", &"have_wax", &"have_rowlock"][index]
		elif index == 0 and lunch.net_taken:
			topic = &"fish"
		await _say(topic)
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
	if _recovered():
		return "The repairs held. The hull’s dry inside."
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
		return _course()
	if rowing.at_island() and player.global_position.distance_to(DayRowing.ISLAND) < 18.0:
		return "Back to our boat" if _recovered() else "Look for brass by the driftwood"
	if wood.active():
		return wood.hint()
	if wood.nearby() and not lunch.net_taken:
		if wood.defeated:
			return "Our net’s against the stump"
		if not wood.given:
			return "There’s a fallen stick on the path by the shrine"
		if not (player.get_node(^"Duellist") as Duellist).stick_selected():
			return "Select the stick to face the Stumpback"
		return "Step towards the Stumpback when you’re ready"
	if not _has_part(1) and player.global_position.distance_to(wreck.guard.global_position) < 11:
		if wreck.timber.active:
			return "Hold steady…"
		if wreck.guard.can_salvage():
			return "Pull the plank free while the way is clear"
		if wreck.guard.is_eating() and not wreck.guard.eating_sample():
			return "Too close to the plank. Try throwing farther out"
		if wreck.guard.is_distracted():
			return "Look where that fish has led it"
		if not lunch.net_taken:
			return "Our net’s by the shrine in the woods"
		if player.toolbar.has_item(NetFishing.HERRING.id):
			var held := player.toolbar.top()
			if held and held.item == NetFishing.HERRING:
				return lunch.hint()
			return "Select a herring to distract the crab"
		return lunch.fishing_goal()
	if rowing.can_board():
		return "" if not hull.is_repaired() else "She floats!"
	return "" if _recovered() else _lead()


func _save() -> void:
	if not _ready_to_play or _busy:
		return
	book.sections["stranded"] = {"stage": stage, "hung": hung, "tin": tinderbox,
			"shore_stop": strand.next_stop,
			"pulled": _pulled, "homeward": _homeward,
			"fire": apiary.record(), "slot": _slot, "interest": _interest, "ashore": _ashore, "at_chart": _at_chart}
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
	_pulled = saved.get("pulled", book.rowed)
	_homeward = saved.get("homeward", false)
	_return_time = 0.0
	if _aboard():
		# Loading at sea while already afloat skips the boarding signal.
		_crew(true)
	_at_chart = saved.get("at_chart", false)
	room.arrange(hung, tinderbox)
	shoal.settle(stage >= Stage.SIGHTED)
	_sync_lantern()
	var fire_data: Dictionary = saved.get("fire", {})
	apiary.restore(fire_data, _has_part(2))
	lunch.hot = apiary.lit
	wreck.restore_timber(_has_part(1))
	parts.refresh(hull.repairs.fitted)
	clem.set_present(not _aboard())
	if rowing.at_island():
		var stop: int = saved.get("shore_stop", 0)
		strand.next_stop = posmod(stop, strand.STOPS.size())
		strand.pause = 1.3
		_walker.follow_ground = false
		_walker.speed = 1.36
	_gate()
	_afternoon()
	return true
