extends "res://scripts/first_voyage/woodland_trip.gd"
## One question at a time, with the same clock, inventory and interactions as supper.
const Room = preload("res://scripts/first_voyage/chart_room.gd")
const Shoal = preload("res://scripts/first_voyage/lantern_shoal.gd")
const Parts = preload("res://scripts/first_voyage/repair/boat_parts.gd")
const Repairs = preload("res://scripts/first_voyage/repair/three_repairs.gd")
const HoneyFinds = preload("res://scripts/first_voyage/home_shelf/island_finds.gd")
const HONEY := preload("res://data/items/meadow_honey.tres")
const Fire = preload("res://scripts/first_voyage/bay_fire.gd")
const STORY := &"stranded_lantern"
const Landing := preload("res://scripts/first_voyage/rowing/homecoming.gd")
const Recovery = preload("res://scripts/first_voyage/lift/sequence.gd")
const INSPECT := "Inspect the brass lantern"
const BRASS_LANTERN := preload("res://data/items/brass_lantern.tres")
# Dry ground on the discovery ledge, beyond the reach of the oars.
const LEDGE := Shoal.REST + Vector3(.12, -.04, -.75)
const LEDGE_CLEM := Shoal.REST + Vector3(-.88, -.11, -.63)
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
const GullDrop := preload("res://scripts/first_voyage/gull_drop.gd")
var _drop: GullDrop
var _gull_seen := false
const Inspection := preload("res://scripts/first_voyage/repair/inspection.gd")
var _inspection: Inspection
var _movie: Recovery
var _hud_mode: ProcessMode
var _ashore: bool = false
var _welcomed_plank := false
var _pulled: bool = false
var _dock: Landing
var _dock_time := 0.
var _homeward: bool = false
var _at_chart: bool = false
var _turn_back := Vector3.INF
var _last_landing := Vector3.INF
var _close := Camera3D.new()
var _previous: Camera3D
var _on_wall: bool = false
var _called_back: bool = false
var _downhill: bool = false
var strand := preload("res://scripts/first_voyage/strand.gd").new()
var glass_trail := preload("res://scripts/first_voyage/shore_glass.gd").new()


func _opening_page() -> StringName:
	return DayPages.ROCKS if book.campaign else DayPages.CHART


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
	# The campaign sees the lantern through the opening glass, before walking.
	world.add_child(shoal)
	shoal.build()
	gull.beach_landing = true
	rowing.protect_chalk_shore()
	rowing.add_wake(days.sky)
	hull.repairs = Repairs.new()
	hull.add_child(parts)
	parts.build(book.campaign)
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
	if book.campaign:
		# New voyages start at the rail with the chart already on the wall.
		# Continue restores its own stage, including unfinished older charts.
		_downhill = true
		stage = Stage.BEACH
		hung = true
		shoal.settle(true)
	room.arrange(hung, false)
	world.add_child(apiary)
	super()
	# Continue bypasses the staged handoff. Anchor the boundary to the actual
	# lookout on both routes, regardless of where the player last stood.
	_start = den.nest.global_position


# Install the interactions before the first journal entry triggers autosave.
func _offer_resume() -> void:
	if book.campaign:
		notes.use_hud(_hud)
	wood.guard_net(lunch, home.finds)
	_wood_setup()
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
	# What lies about the island is the same glass. The pool hands its own over.
	for node: Node in world.find_children("*", "Node3D", true, false):
		var find: LooseCoins = node as LooseCoins
		if find != null and find.by_touch:
			find.pocketed.connect(_pocket_glass)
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
	hinge.rotation.y = PI/2 if _bell else 0.
	hinge.collision_layer = 0 if _bell else IslandPiece.SOLID_LAYER


# Keep a long search in daylight. A fast crew catches up gradually as the
# boat makes progress. Turning round or loading never rewinds the sun.
func _opening_step(delta: float) -> float:
	if morning or _bell or stage < Stage.BEACH:
		return delta
	var clock := days.clock
	var now := clock.now()
	var limit := 16.25 * 60.0
	var target := float(_opening_time())
	if hull.is_discovered():
		target = 10.0 * 60.0 + 90.0 * (int(_has_part(1)) + int(_has_part(2)) + int(_has_part(4)))
	if rowing.village_enabled:
		limit = 17.25 * 60.0
		target = 17.0 * 60.0
		if _aboard():
			var distance := rowing.boat.global_position.distance_to(DayRowing.VILLAGE)
			var progress := 1.0 - smoothstep(10.0, DayRowing.ISLAND_BERTH.distance_to(DayRowing.VILLAGE), distance)
			limit = lerpf(limit, float(BELL), progress)
			target = lerpf(target, float(BELL), progress)
	elif _aboard() or rowing.at_island():
		var north := inverse_lerp(DayRowing.WEST.z, DayRowing.ISLAND_BERTH.z, rowing.boat.global_position.z)
		target = lerpf(14.5 * 60.0, limit, smoothstep(0.0, 1.0, north))
	var normal := VoyageClock.DAY / (clock.real_minutes_per_day * 60.0)
	var returning := rowing.village_enabled and _aboard()
	var pace := clampf((target - now) / (2.0 if returning else 12.0), normal, 6.0)
	return minf(delta * pace, maxf(0.0, limit - now)) / normal


func _afternoon() -> void:
	super()
	days.opening_step = _opening_step
	if stage < Stage.BEACH:
		days.clock.pause(self)


# The twins are already beside the stairhead after the balcony shot.
func _travel(leg: Leg, path: PackedVector3Array) -> void:
	if _downhill and leg == Leg.STAIRS and _leg == Leg.RAIL and path.size() > 1:
		path = path.slice(1)
	super(leg, path)
	if _downhill and leg in [Leg.STAIRS, Leg.WOOD] and not hull.is_discovered():
		_lead_leg(leg)


func _lead_leg(leg: Leg) -> void:
	_walker.lead(player, true)
	if leg == Leg.STAIRS or _stop == 3:
		_walker.speed = 4.35


func _play_by_the_water() -> void:
	# Once the player commits, run alongside and still notice how they cross.
	if _downhill and _stop == 3 and _bet == 1 and player.is_on_floor():
		var bank := pool.to_local(player.global_position)
		_crossing_answer(bank)
		if _bet == 1 and bank.x < -3.2 and absf(bank.z) < 5.4:
			_answer("You cleared it! I owe you one.")
		return
	super()


func _can_pass() -> bool:
	return _downhill and not hull.is_discovered() and _stop == 2 and player.global_position.distance_to(clem.global_position) < 2.3


func _lead_down(delta: float) -> void:
	var here := player.global_position
	if _walker.is_walking:
		# A shortcut past a bend must not leave Clem waiting on the old path.
		if _walker.is_leading and here.y + 2.5 < clem.global_position.y:
			var rest := _walker.remaining()
			_walker.stop()
			_walker.walk_via(rest)
			_walker.speed = 4.0
		return
	if hull.is_discovered():
		_line_work.tend(clem, delta)
		if not _welcomed_plank and hull.repairs.loose & 1 and here.distance_to(clem.global_position) < 4.0:
			_welcomed_plank = true
			clem.head.say_now("You got it! Still got all your toes?")
		return
	if _stop == 0:
		_stop = 1
		_travel(Leg.WOOD, _outbound.slice(0, _bank_end + 1))
	elif _stop in [1, 2]:
		_stop = 2
		clem.face_towards(here)
		var bank := pool.to_local(here)
		if bank.x > 2.45 and here.y > 6.7 and _bet != 2 and not pool._log and not pool._wet \
				and _nearest_path(here) < _bank_end + 9:
			_allow_passing(false)
			return
		_allow_passing(true)
		_stop = 3
		var route := _outbound.slice(_bank_end + 1, _bank_end + 9 + Coast.STAIR.size())
		var terrain := world.get_node(^"Island/Terrain") as Terrain3D
		var land := BayFrame.point(-8.07, 22.34, 1.3)
		var sand := land + (land - BayFrame.point(-3.85, 17.8, 1.3)).normalized() * 1.6
		sand.y = GroundSnap.height_at(terrain, sand.x, sand.z)
		route.append(sand)
		route.append(land)
		route.append(_line_work.FEET)
		_travel(Leg.WOOD, route)
	else:
		_stop = 4
		clem.face_towards(here)


func _ramble(delta: float) -> void:
	if wood.active() or wood.filming:
		return
	if _downhill and not hull.is_repaired():
		var detour := _trip != Trip.PIER or player.global_position.distance_to(wood.centre) < 16.0
		if (hull.is_discovered() or detour) and _wood_walk(delta):
			return
		_lead_down(delta)
		return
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
		if _recovered() and player.global_position.distance_to(LEDGE) < 2.2:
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


func _call_back(here: Vector3) -> void:
	if _stop > 2 or hull.is_discovered() or here.y < 7.0 or _within_den(here):
		return
	var at := _nearest_path(here)
	if at > _bank_end or here.distance_to(clem.global_position) < 3.0:
		_called_back = false
		return
	var gap := here.distance_to(_outbound[at])
	if gap < 2.0:
		_called_back = false
	elif not _called_back and gap > 3.5 and here.distance_to(_hill[-1]) < gap:
		_called_back = true
		var call_out := "Oi! This way! Follow the stream down to the boat."
		if player.camera_rig.camera.is_position_in_frustum(clem.head.global_position) and clem.head.is_seen():
			clem.head.say_now(call_out, SpeechBubble.Style.EXCLAIM)
		else:
			# An overhead bubble can't guide someone facing away into the wood.
			talk.say_aside(&"twin", call_out)
			await get_tree().create_timer(clem.head.read_seconds(call_out)).timeout
			if talk.is_aside_up():
				talk.end_aside()


func _physics_process(delta: float) -> void:
	if viewing or _busy:
		return
	super(delta)
	if _bell or not _ready_to_play or not player.controls_enabled or talk.is_active() or notes.page.visible \
			or _presenting or _aboard() or pool.is_busy() or wood.active():
		return
	var here: Vector3 = player.global_position
	if _downhill and not hull.is_discovered() and player.is_on_floor() and not world.swimmer.is_swimming() \
			and here.distance_to(DayRowing.WEST_PIER) < 2.65 and not grapple.is_busy():
		_trip = Trip.PIER
		_inspect()
		return
	if stage == Stage.BEACH and not morning and not inside:
		_wood_arrival()
		if _busy or wood.active():
			return
	if _downhill and _leg == Leg.WOOD and _trip == Trip.PIER:
		_call_back(here)
	if _downhill and _leg == Leg.STAIRS and _walker.is_leading and here.y < clem.global_position.y - 3.0:
		var rest := _walker.remaining()
		_walker.stop()
		_walker.walk_via(rest)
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
	if not _gull_seen and _downhill and hull.is_discovered() and not world.swimmer.is_swimming() \
			and not grapple.is_busy() and not lunch.simmering and wreck.can_show_gull():
		_begin_drop()
		return
	if wreck.saw_bite and not wreck.guard.eating_sample() and not days.pages.written.has(DayPages.LEADS[0]):
		_write(DayPages.LEADS[0])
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


func _begin_drop() -> void:
	_busy = true
	_drop = GullDrop.new()
	world.add_child(_drop)
	days.clock.pause(_drop)
	_hud.hide()
	notes.hide()
	_detector.clear_busy()
	_detector.focused = null
	_drop.released.connect(_release_drop, CONNECT_ONE_SHOT)
	_drop.begin(wreck, player)


func _release_drop() -> void:
	days.clock.resume(_drop)
	_busy = false
	_gull_seen = true
	notes.show()
	_hud.show()
	_save()


func _process(delta: float) -> void:
	if _ready_to_play and _wood_frame(delta):
		return
	if is_instance_valid(_drop):
		_drop.advance(delta)
		if _drop.filming:
			return
	if _inspection != null:
		return
	if _dock != null:
		_play_landing(delta)
		return
	if _movie != null or (_busy and talk.is_cutscene()):
		return
	if not viewing:
		super(delta)
		if _ready_to_play and wood.active():
			notes.talking = true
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
	if _ready_to_play and _wood_skip(event):
		return
	if is_instance_valid(_drop) and _drop.filming:
		get_viewport().set_input_as_handled()
		if event.is_action_pressed(&"skip_cutscene") or event.is_action_pressed(&"menu_back") \
				or event.is_action_pressed(&"ui_cancel"):
			_drop.release()
		return
	if _dock != null:
		get_viewport().set_input_as_handled()
		if event.is_action_pressed(&"skip_cutscene") or event.is_action_pressed(&"menu_back"):
			_opening()
		return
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
	if _bell:
		return ""
	if not _ready_to_play or _busy or viewing or notes.page.visible or talk.is_active() \
			or not player.controls_enabled or wood.active() or _aboard():
		return ""
	var here: Vector3 = player.global_position
	if _can_pass():
		return "Ask Clem to let you through"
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
	# After the balcony conversation a step back to the eyepiece is
	# deliberate. Don't offer the glass again as the player turns to Clem.
	var reach := 1.1 if book.campaign else 2.6
	if stage >= Stage.BEACH and here.distance_to(hut.lookout_station()) < reach:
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
	if not world.swimmer.is_swimming() and not pool.is_busy():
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
		if wood.by_stick():
			return "Pick up a fallen stick"
		if wood.nearby():
			if not wood.given and not wood.defeated and _beside_clem():
				return "Ask Clem for a stick"
			if home.finds.prompt() == "Pick the blackberries":
				return home.finds.prompt()
	if _downhill and hull.is_discovered() and not hull.is_repaired() and _beside_clem():
		var towards := (clem.global_position - here).slide(Vector3.UP).normalized()
		if not rowing.can_board() or player.facing.dot(towards) > 0.82:
			return "Talk to Clem"
	if rowing.can_board() and not world.swimmer.is_under():
		if not hull.is_discovered():
			return "Try to launch our boat"
		if hull.is_repaired():
			return "Take the oars with Clem"
		var bit: int = 1 << _slot
		if hull.repairs.seen & hull.repairs.loose & bit:
			return "Fit the %s" % Repairs.LABELS[_slot]
		return "Talk" if _downhill else "Inspect the boat with Clem"
	if hull.is_repaired() and rowing.can_recall():
		return "Call the boat over"
	if rowing.at_island() and _beside_clem():
		return "Talk to Clem"
	if _at_gate():
		return "Check the wood gate"
	if finds.at_workbench(here):
		return "Check our repair supplies"
	return ""


# Right at a seat, sitting down comes before Clem beside it.
func _may_sit() -> bool:
	return _ready_to_play and not _busy and not viewing and not notes.page.visible \
			and not talk.is_active() and not wood.active() and not _aboard() \
			and not _seat_action().is_empty()


func _action() -> String:
	if _aboard():
		return _boat_action()
	if _may_sit():
		return _seat_action()
	var action := _local_action()
	if action.is_empty() and stage >= Stage.BEACH and not _busy:
		action = super()
	# Keep the topic in _use. The corner only names the interaction.
	if action.begins_with("Ask Clem ") or action.begins_with("Talk to Clem"):
		return "Talk"
	return action


func _use() -> void:
	if _busy:
		return
	if _may_sit():
		Sit.at(player).press(player)
		return
	if _can_pass():
		_answer("All right, bridge it is!")
		_lead_down(0.0)
		return
	if _bell:
		super()
		return
	if rowing.near_village():
		_start_landing()
		return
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
	if action == "Talk to Clem" and _trip in [Trip.CLIMB, Trip.GLADE] \
			and player.global_position.distance_to(WORK.FEET) > 5.0:
		_say(&"wood_stone" if wood.defeated else (&"wood_stump" if wood.nearby() else &"wood_path"))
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
		"Talk to Clem" when stage < Stage.BEACH:
			if stage == Stage.HORN:
				_offer_glass()
			else:
				_say(&"home")
		"Ask Clem for a stick", "Pick up a fallen stick":
			if action == "Ask Clem for a stick" and await _say(&"branch") != 0:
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
		"Talk", "Talk to Clem" when _downhill and hull.is_discovered() and not hull.repairs.loose:
			_inspect()
		"Talk to Clem", "":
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
	if not player.toolbar.has_room_for(ItemInstance.new(BRASS_LANTERN)):
		notes.tell("Make room for the lantern first.")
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
	days.clock.resume(_movie)
	_movie.queue_free()
	_movie = null
	safe = LEDGE
	_place(safe)
	_rejoin(LEDGE_CLEM)
	player.face_towards(clem.global_position)
	strand.pause = 2.4
	player.show()
	clem.show()
	player.camera_rig.look_along((DayRowing.ISLAND_BERTH - safe).slide(Vector3.UP))
	player.camera_rig.reframe()
	_return_camera.make_current()
	player.camera_rig.set_process_unhandled_input(true)
	player.controls_enabled = true
	_hud.process_mode = _hud_mode
	_hud.show()
	notes.show()
	_busy = false
	# Stow it before the journal checkpoints the toolbar. Leave the selected
	# item alone so neither the walk nor boarding requires a free hand.
	if not player.toolbar.put_by(ItemInstance.new(BRASS_LANTERN)):
		shoal.settle(true)
		notes.tell("Make room for the lantern first.")
		return
	rowing.village_enabled = true
	_write(DayPages.BRASS)
	_hide_stranded()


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
	notes.rowing = aboard
	var chase := rowing.get_node(^"Camera") as FollowCamera
	if not aboard or not _recovered() or _bell:
		chase.environment = null
		world.sea.set_instance_shader_parameter(&"homeward_light", 0.0)
	if aboard:
		days.mate.along = true
		_walker.stop()
	super(aboard)


func _first_pull() -> void:
	if _aboard() and not _pulled:
		_pulled = true
		_save()


func _at_sea(delta: float) -> void:
	if rowing.village_enabled and not _bell:
		# Keep the real sky on the crossing. The close-up grade belongs to
		# the landing camera, once the sun has reached the village.
		var warmth := smoothstep(17.0 * 60.0, float(BELL), days.clock.now())
		world.sea.set_instance_shader_parameter(&"homeward_light", warmth)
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
	if rowing.near_village():
		return "Tie up with Clem" if not _bell else "Village jetty"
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
	if rowing.village_enabled and not _bell:
		return "   " + arrow if target != DayRowing.VILLAGE else "   %s %d m" % [arrow,roundi(offset.length())]
	if target == POINT or target == OUTER_BANK or (_homeward and target == BEACH_MOUTH):
		return "   " + arrow
	var landing := DayRowing.WEST if _homeward else DayRowing.ISLAND_BERTH
	return "   %s %d m" % [arrow, roundi(landing.distance_to(rowing.boat.global_position))]


func _course() -> String:
	if rowing.village_enabled and not _bell:
		return _village_course()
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


func _start_repairs() -> void:
	var kit := hull.repairs
	kit.survey()
	if kit.loose and not (kit.loose & (1 << _slot)):
		_next_fault(_slot)
	notes.checklist = kit.checklist()


func _first_push() -> void:
	_return_camera = get_viewport().get_camera_3d()
	player.camera_rig.set_process_unhandled_input(false)
	player.hide()
	clem.head.hush(true)
	clem.hide()
	_detector.clear_busy()
	_detector.focused = null
	_hud_mode = _hud.process_mode
	_hud.process_mode = Node.PROCESS_MODE_DISABLED
	_hud.hide()
	notes.hide()
	_inspection = Inspection.new()
	world.add_child(_inspection)
	days.clock.pause(_inspection)
	_inspection.start(rowing.boat, parts, player)
	await _inspection.words.ended
	days.clock.resume(_inspection)
	hull.discover()
	_start_repairs()
	_inspection.finish()
	_inspection = null
	safe = Inspection.Cast.RETURN_MARK
	_place(safe)
	player.face_towards(clem.global_position)
	player.show()
	clem.show()
	_line_work.tend(clem, 0.0, true)
	player.camera_rig.look_along(Vector3(1, 0, -0.25))
	player.camera_rig.reframe()
	_return_camera.make_current()
	player.camera_rig.set_process_unhandled_input(true)
	_hud.process_mode = _hud_mode
	_hud.show()
	notes.show()


func _inspect() -> void:
	if hull.is_repaired():
		_homeward = rowing.at_island()
		_use_boat()
		if _aboard():
			clem.set_present(false)
			if _homeward and _recovered() and not _bell:
				var chase := rowing.get_node(^"Camera") as FollowCamera
				chase.open_from_stern()
		return
	if not hull.is_discovered():
		_busy = true
		if _downhill:
			_allow_passing(true)
			_leg = Leg.WOOD
			_stop = 4
			_walker.stop()
			if clem.global_position.distance_to(_line_work.FEET) > 0.2:
				_rejoin(_line_work.FEET)
		elif clem.global_position.distance_to(player.global_position) > 6:
			_walker.stop()
			_rejoin(DayRowing.WEST_PIER + Vector3(0.68, 0, 0.49))
		clem.face_towards(rowing.boat.global_position)
		if _downhill:
			await _first_push()
		else:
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
		index = await _say(&"repair_help" if _downhill else &"inspect")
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
		if index == 0:
			parts.seat_plank()
		if _downhill:
			notes.checklist = null if kit.ready() else kit.checklist()
		if kit.ready() and _downhill:
			_downhill = false
			_line_work.finish()
		var answer := "That’s a snug fit!" if index == 0 else "I’ll hold her steady. There!"
		clem.head.say_now("She floats!" if kit.ready() else answer)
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
		if topic == &"timber" and _downhill and not lunch.net_taken:
			_invite()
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
	if _downhill and not hull.is_discovered() and _stop == 2:
		return "Try the log or ask Clem to move"
	if _downhill and not hull.is_discovered() and _stop < 2:
		return "Follow Clem down to the stream"
	if not hull.is_discovered():
		return "Follow the stream to our red boat"
	if _recovered():
		return "Row home to the village jetty"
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
	if _bell:
		return super()
	if stage == Stage.CHART:
		return "Hang the chart with Clem in our den"
	if stage == Stage.HORN:
		return "Something in the water • Look through the glass or ask Clem"
	if stage == Stage.SIGHTED:
		return "Tell Clem how to reach the lantern"
	if _aboard():
		return _course()
	if rowing.at_island() and player.global_position.distance_to(DayRowing.ISLAND) < 18.0:
		return "Row home to the village jetty when you’re ready" if _recovered() else "Look for the brass lantern by the driftwood"
	var objective := _wood_objective()
	if not objective.is_empty():
		return objective
	if _downhill and not hull.is_discovered():
		return "" if rowing.can_board() else _lead()
	if not _has_part(1) and not wreck.defeated and player.global_position.distance_to(wreck.guard.global_position) < 11:
		if wreck.timber.active:
			return "Hold steady…"
		if wreck.guard.can_salvage():
			return "Pull the plank free while the way is clear"
		if wreck.guard.eating_sample():
			return ""
		if wreck.guard.is_eating():
			return "Too close to the plank. Try throwing farther out"
		# Give the crab room to show its appetite before suggesting the net.
		# An explicit question to Clem still gets an immediate answer.
		if wreck.guard.is_distracted():
			return ""
		if not lunch.net_taken:
			if days.pages.written.has(DayPages.LEADS[0]) or wreck.fed or _interest == 0:
				return "Our net’s by the shrine in the woods"
			return ""
		if player.toolbar.has_item(NetFishing.HERRING.id):
			var held := player.toolbar.top()
			if held and held.item == NetFishing.HERRING:
				return lunch.hint()
			return "Select a herring to distract the crab"
		return lunch.fishing_goal()
	if rowing.can_board():
		return "" if not hull.is_repaired() else "She floats!"
	if not _has_part(1) and not wreck.defeated and not hull.repairs.loose and _interest <= 0 \
			and days.pages.written.has(DayPages.LEADS[0]):
		if not lunch.net_taken:
			return "Our net’s by the shrine in the woods"
		if not player.toolbar.has_item(NetFishing.HERRING.id):
			return lunch.fishing_goal()
	if _downhill and book.campaign and _interest < 0 and not hull.repairs.loose:
		return ""
	return _lead()


func _start_landing() -> void:
	# Quitting during either shot returns us to the oars, ready to dock again.
	_save()
	_busy = true
	days.clock.pause(self)
	days.go_to(BELL)
	world.sea.set_instance_shader_parameter(&"homeward_light", 1.0)
	notes.hide()
	_walker.stop()
	_detector.clear_busy()
	_detector.focused = null
	_hud.hide()
	rowing.process_mode = Node.PROCESS_MODE_DISABLED
	_dock = Landing.new()
	world.add_child(_dock)
	_dock.setup(rowing.boat, Game.look == PlayerLook.Body.GIRL)
	_dock_time = 0.


func _play_landing(delta: float) -> void:
	var before := _dock_time
	_dock_time += delta
	if before < 6.45 and _dock_time >= 6.45:
		var film := DialogueLibrary.find(&"opening_cinematic")
		var line := film.steps[film.sections[&"tie_up"]]
		_dock.words.say_aside(line.speaker,line.text)
	if before < 9.2 and _dock_time >= 9.2:
		_dock.words.end_aside()
	if _dock_time < 10.2:
		_dock.frame(_dock_time)
	else:
		_opening()


func _opening() -> void:
	_dock.words.end_aside()
	_dock.hide()
	_dock.queue_free()
	_dock = null
	rowing.process_mode = Node.PROCESS_MODE_INHERIT
	rowing.land()
	player.camera_rig.camera.make_current()
	clem.set_present(true)
	_hud.show()
	# Keep the original campaign and its errand independent of this voyage.
	var film := DialogueLibrary.find(&"opening_cinematic").duplicate() as DialogueTree
	# Resource.duplicate() shares the section table with the original film.
	film.sections = film.sections.duplicate()
	film.sections[&"time_to_go"] = film.sections[&"last_note"]
	film.sections[&"bench"] = film.sections[&"lantern_bench"]
	film.sections[&"follow_down"] = film.sections[&"thyme"]
	film.sections[&"start_errand"] = film.sections[&"ashore"]
	var story := world.get_node(^"Story")
	var screen := world.get_node(^"Screen") as CanvasLayer
	screen.show()
	# Tom works directly in the bench sightline at this hour.
	var tom := world.get_node(^"Islanders/Fisherman") as Crewmate
	var present := tom.is_present()
	days.village.lend(&"Fisherman",self)
	tom.head.hush(true)
	tom.set_present(false)
	var mode := story.process_mode
	story.process_mode = Node.PROCESS_MODE_INHERIT
	if talk.play_tree(film,player,&"after_legend"):
		await talk.ended
	story.process_mode = mode
	screen.hide()
	tom.set_present(present)
	days.village.give_back(&"Fisherman",self)
	_bell = true
	_company = Company.TOGETHER
	_gate()
	_busy = false
	safe = player.global_position
	notes.show()
	player.controls_enabled = true
	_travel(Leg.GARDEN, days.village.paths.route_in_world(clem.global_position,Garden.BEANS))
	_write(DayPages.TESS)
	_save()


func _village_course() -> String:
	var here := rowing.boat.global_position
	var target := DayRowing.VILLAGE
	var label := "Village jetty"
	# Recovery can also put us back at the old beach. Take the
	# western channel again, then turn east outside the sea stacks.
	if here.z > POINT.z - 2 and here.x > POINT.x + 3:
		target = POINT
		label = "Past the headland"
	elif here.x < -55 and here.z > OUTER_BANK.z + 4:
		target = OUTER_BANK
		label = "Round the headland"
	elif here.x < -55 and here.z > BEACH_MOUTH.z + 6:
		target = BEACH_MOUTH
		label = "Round the headland"
	elif here.x < -43 and here.z < -33:
		target = Vector3(-46,0,-31)
		label = "Out of the inlet"
	elif absf(here.x - DayRowing.BERTH.x) < 3 and here.z > -3.8:
		target = Vector3(DayRowing.BERTH.x,0,-4.4)
		label = "Out of the cove"
	elif here.z > -13 and here.x > -23 and here.x < 8:
		# The narrow gap between the reef and the stack is at z = -4.
		target = Vector3(10,0,-4.1) if here.x > -14 or here.z > -5 else Vector3(-15,0,-4.2)
	elif here.x < -14:
		target = Vector3(-11,0,-38)
		label = "Outside the stacks"
	elif here.x < 6:
		target = Vector3(9,0,-25)
	elif here.x < 30:
		target = Vector3(33,0,-5)
	if rowing.near_village():
		return "Village jetty"
	return label + _bearing(target)


func why_not() -> String:
	return HomeKeeper.NOT_NOW if _busy or wood.active() else super()


func capture() -> Dictionary:
	book.sections["stranded"] = {"stage": stage, "downhill": _downhill, "hung": hung, "tin": tinderbox,
			"wood_trip": _trip, "awakened": _awakened, "remembered": _remembered,
			"shore_stop": strand.next_stop, "gull_seen": _gull_seen,
			"pulled": _pulled, "homeward": _homeward,
			"fire": apiary.record(), "slot": _slot, "interest": _interest, "ashore": _ashore, "at_chart": _at_chart}
	return super()


func _load_checkpoint() -> bool:
	if wood.active() or wood.filming or _memory != null:
		return false
	_line_work.finish()
	_downhill = false
	if not super():
		return false
	var saved: Dictionary = book.section("stranded")
	_downhill = saved.get("downhill", false) and not hull.is_repaired()
	_trip = saved.get("wood_trip", Trip.PIER)
	_awakened = saved.get("awakened", false)
	wood.set_revealed(_awakened or wood.defeated)
	_remembered = saved.get("remembered", false)
	if _trip == Trip.HOME and not _walker.is_walking:
		_send_home()
	if _downhill and _trip == Trip.PIER and not hull.is_discovered() and _walker.is_walking:
		_lead_leg(_leg)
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
	notes.checklist = null
	if _downhill and hull.is_discovered():
		_start_repairs()
	_ashore = saved.get("ashore", false)
	_welcomed_plank = false
	_gull_seen = saved.get("gull_seen", false)
	# The sample is transient. Resume the pending clue even if the save
	# fell between the lens handoff and the end of the bite.
	if _gull_seen and not days.pages.written.has(DayPages.LEADS[0]):
		wreck.saw_bite = true
	if is_instance_valid(_drop):
		_drop.queue_free()
		_drop = null
	_pulled = saved.get("pulled", book.rowed)
	_homeward = saved.get("homeward", false)
	_return_time = 0.0
	if _aboard():
		# Loading at sea while already afloat skips the boarding signal.
		_crew(true)
	_at_chart = saved.get("at_chart", false)
	room.arrange(hung, tinderbox)
	rowing.village_enabled = _recovered()
	shoal.settle(stage >= Stage.SIGHTED)
	if _recovered():
		_hide_stranded()
	var fire_data: Dictionary = saved.get("fire", {})
	apiary.restore(fire_data, _has_part(2))
	lunch.hot = apiary.lit
	wreck.restore_timber(_has_part(1))
	parts.refresh(hull.repairs.fitted)
	if not morning:
		clem.set_present(not _aboard())
	if not morning and rowing.at_island():
		if _recovered() and safe.distance_to(LEDGE) < 2.2:
			_rejoin(LEDGE_CLEM)
		var stop: int = saved.get("shore_stop", 0)
		strand.next_stop = posmod(stop, strand.STOPS.size())
		strand.pause = 1.3
		_walker.follow_ground = false
		_walker.speed = 1.36
	_gate()
	# The parent has already released the schedule for the following day.
	if not morning:
		_afternoon()
	return true
