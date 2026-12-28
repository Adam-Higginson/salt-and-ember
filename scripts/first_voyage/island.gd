extends Node3D
## A separate entry point. Nothing in the main game loads this scene.
const GullIsland = preload("res://scripts/first_voyage/gulls_rest.gd")
const Hut = preload("res://scripts/first_voyage/hut.gd")
const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const Supplies = preload("res://scripts/first_voyage/supplies.gd")
const Mill = preload("res://scripts/first_voyage/mill.gd")
const Beach = preload("res://scripts/first_voyage/beach.gd")
const Rings = preload("res://scripts/first_voyage/golden_rings.gd")
const MillRun = preload("res://scripts/intro/mill_run.gd")
const HOME: String = "res://scenes/prototype/first_voyage/home.tscn"
const LOOKOUT: Vector3 = Vector3(-6.7, 40, 67.5)
const BEACH: Vector3 = Vector3(-16.7, 0, 8.3)
const RETURN_SECONDS: float = 1.6
## How long into a swim it says how to dive and rise, and how much breath is left when it says so
## again.
const HINT_SECONDS: float = 7.0
const SHORT_OF_BREATH: float = 0.34
const RINGS: Vector3 = Vector3(-16.7, 0, -13)

@export var continue_voyage: bool = true

var gull: GullIsland = GullIsland.new()
var hut: Hut = Hut.new()
var rowing: DayRowing
var hull: VoyageHullRepair
var _rings: Rings
var world: ReefWaters
var player: Player3D
var clem: Crewmate
var book: Logbook = Logbook.new()
var notes: Notes = Notes.new()
var supplies: Supplies = Supplies.new()
var grapple: Grapple
var safe: Vector3 = LOOKOUT + Vector3(0.0, 0.25, 1.7)
var mill: Mill = Mill.new()
var shore: Beach = Beach.new()
var days: VoyageDays = VoyageDays.new()
var _suggestion: int = 0
var _wide_zoom: float = -1.0
var _glass: Camera3D = Camera3D.new()
var _ready_to_play: bool = false
var _near_clem: bool = false
var _has_turned: bool = false
var _page_step: StickStep = StickStep.new()
var _last_save: float = 0.0
var _return_time: float = 0.0
var _swimming_for: float = 0.0
var _settling: int = 0


func _ready() -> void:
	world = (load(HOME) as PackedScene).instantiate() as ReefWaters
	world.hosted = true
	world.title.enabled = false
	world.sibling = null
	player = world.walk.player
	player.start_items.clear()
	player.start_tools = [Grapple.TOOL]
	# Leave the physical island, traversal and ambient life running.
	for path: String in ["Walk", "Title", "Story", "Rowboat", "Screen", "Hud3D", "Meter",
			"Errand", "ClemComesAlong", "NellsDoor", "CottageDoor", "TwinsPromise",
			"Kitchen", "IslandStorm", "Stew", "BuoyTending", "LanternFlight",
			"Player/InteractionDetector", "Player/LanternSpirit", "Toys", "NetFishing"]:
		var part: Node = world.get_node_or_null(path)
		if part == null:
			continue
		part.process_mode = Node.PROCESS_MODE_DISABLED
		if part is CanvasLayer:
			(part as CanvasLayer).hide()
		elif part is Node3D and path in ["Rowboat", "Player/LanternSpirit"]:
			(part as Node3D).hide()
	VoyageSky.prepare(world)
	add_child(world)
	world.set_physics_process(false)
	world.set_process(false)
	world.boat.controls_enabled = false
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.show()
	player.controls_enabled = true
	player.camera_rig.camera.make_current()
	grapple = world.get_node("Grapple") as Grapple
	var shelf: Node3D = world.get_node("Launchers/Grips/AboveTheMill/Landing") as Node3D
	shelf.position += Vector3(-1.0, 0.0, -1.6)
	var crossing: MillRun = MillRun.new()
	crossing.name = "MillRun"
	crossing.player = player
	world.add_child(crossing)
	clem = world.get_node("Islanders/Twin") as Crewmate
	add_child(notes)
	add_child(_glass)
	_glass.global_position = Vector3(-13, 25, 23)
	_glass.fov = 16.0
	_glass.look_at(BEACH + Vector3(0, 0, -3))
	_place(safe)
	add_child(supplies)
	_build_boat()
	await get_tree().physics_frame
	# Keep the bridge threshold clear of the net, post and lamp.
	(world.get_node("Promenade/Mending") as Node3D).position.z += 1.9
	for prop: String in ["Lamp3", "Post3"]:
		(world.get_node("Promenade/" + prop) as Node3D).position.z -= 0.9
	add_child(mill)
	add_child(shore)
	supplies.setup(world, book, notes)
	mill.setup(world, book, notes)
	shore.setup(world, book, notes)
	world.add_child(gull)
	gull.setup(world)
	world.add_child(hut)
	hut.setup(world, book, notes)
	hut.changed.connect(_record_discovery)
	shore.changed.connect(_save)
	mill.changed.connect(supplies.refresh)
	mill.changed.connect(_save)
	supplies.acquired.connect(mill.refresh)
	supplies.changed.connect(_save)
	supplies.acquired.connect(_save)
	add_child(days)
	days.setup(world, notes, supplies, rowing)
	days.worth_keeping.connect(_save)
	days.worth_writing.connect(_record_discovery)
	if not continue_voyage or not _load_checkpoint():
		notes.tell("Clem’s down at the fishing cove, seeing to the boat.", 5.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ready_to_play = true


func _place(point: Vector3) -> void:
	_settling = 3
	player.global_position = point
	player.reset_motion()
	player.reset_physics_interpolation()
	player.camera_rig.look_along((BEACH - point) if point.z > 12.0 else Vector3.FORWARD)


func _physics_process(delta: float) -> void:
	if not _ready_to_play:
		return
	if _settling > 0:
		_settling -= 1
	elif not _aboard() and player.controls_enabled and player.is_on_floor():
		safe = player.global_position
	if player.global_position.y < -65.0 and not _aboard():
		world.swimmer.let_go()
		_place(safe)
	# Ease the camera inside the spray as the player cuts across the foot of the falls.
	var feet: Vector3 = player.global_position
	var near_falls: bool = not _aboard() and feet.z > 9.0 and feet.z < 24.0 \
			and feet.x > -24.0 and feet.x < -9.0
	if near_falls and _wide_zoom < 0.0:
		_wide_zoom = player.camera_rig.zoom
		player.camera_rig.zoom = minf(_wide_zoom, 2.75)
	elif not near_falls and _wide_zoom >= 0.0:
		player.camera_rig.zoom = _wide_zoom
		_wide_zoom = -1.0
	if not _aboard() and days.mate.is_standing_by(6.0):
		if not _near_clem and not book.rowed:
			clem.head.say_now("You found something sticky!" if not book.stores.is_empty() else "Look at the water in the boat.")
			_near_clem = true
			_has_turned = true
			clem.face_towards(player.global_position)
	elif _has_turned:
		_has_turned = false
		days.village.look_back(RowingMate.WHO)
	if _aboard():
		_at_sea(delta)
	_last_save += delta
	if _last_save > 12.0 and (_aboard() or player.controls_enabled):
		_save()


func _process(delta: float) -> void:
	if not _ready_to_play:
		return
	if hut.viewing():
		notes.prompt.text = "%s   Lower the glass" % InputGlyphs.name_of(&"interact")
		return
	notes.prompt.modulate.a = 1.0
	_swimming_for = _swimming_for + delta if world.swimmer.is_swimming() else 0.0
	notes.objective.text = _goal()
	if not _aboard() and not book.lens_found and not hull.is_repaired() and (not _discovered() \
			or not book.stores.is_empty()):
		var to_cove: Vector3 = BEACH - player.global_position
		var angle: float = (-player.camera_rig.camera.global_basis.z).slide(Vector3.UP).signed_angle_to(
				to_cove.slide(Vector3.UP), Vector3.UP)
		var arrow: String = "↑" if absf(angle) < 0.35 else ("←" if angle > 0.0 else "→")
		if to_cove.length() > 8.0:
			notes.objective.text += "   %s %d m" % [arrow, roundi(to_cove.length())]
	notes.badge.visible = book.unread and not notes.page.visible and notes.lens == null
	if not player.controls_enabled and not _aboard() and notes.lens == null \
			and not supplies.mixing and not days.rest.is_busy and not world.swimmer.is_swimming():
		notes.prompt.text = ""
		return
	if supplies.mixing:
		notes.prompt.text = supplies.stir_prompt()
		return
	if days.rest.is_busy:
		notes.prompt.text = days.rest.choosing_prompt()
		return
	var action: String = _action()
	if action.is_empty() and _swimming_for > 0.0 and not _aboard():
		notes.prompt.modulate.a = _swimming_hint()
	notes.prompt.text = _hint() if action.is_empty() else "%s   %s" % [
			InputGlyphs.name_of(&"interact"), action]


func _action() -> String:
	if notes.lens != null:
		return "Lower the spyglass"
	if _aboard():
		return _boat_action()
	if world.swimmer.is_swimming():
		return _boat_action()
	if not player.controls_enabled or grapple.is_busy():
		return ""
	if _at_lens():
		return "Lift the lens from the brass frame"
	if days.rest.is_on_the_spot():
		return days.rest.prompt()
	if not hut.prompt().is_empty():
		return hut.prompt()
	if player.global_position.distance_to(LOOKOUT) < 3.0:
		return "Look down at the cove"
	if not mill.prompt().is_empty():
		return mill.prompt()
	if not shore.prompt().is_empty():
		return shore.prompt()
	var source: String = supplies.prompt()
	if source.is_empty():
		source = _boat_action()
	return source if not source.is_empty() else days.rest.prompt()


func _input(event: InputEvent) -> void:
	if not _ready_to_play:
		return
	if hut.viewing():
		if event.is_action_pressed("interact") or event.is_action_pressed("menu_back"):
			hut.close_view()
			get_viewport().set_input_as_handled()
		return
	if days.takes(event):
		get_viewport().set_input_as_handled()
		return
	if notes.page.visible:
		var step: int = _page_step.read(event)
		if step != 0:
			notes.turn(step)
		elif event.is_action_pressed("journal") or event.is_action_pressed("menu_back") \
				or event.is_action_pressed("interact"):
			notes.page.hide()
			world.process_mode = Node.PROCESS_MODE_INHERIT
		get_viewport().set_input_as_handled()
		return
	if supplies.mixing:
		supplies.stir(event)
	elif event.is_action_pressed("interact") and not _action().is_empty():
		_use()
	elif event.is_action_pressed("quick_save"):
		_save()
		notes.tell("Voyage kept.   %s" % days.clock.says())
	elif event.is_action_pressed("quick_load") and not grapple.is_busy() and notes.lens == null:
		if _load_checkpoint():
			notes.tell("Back where we left off.")
	elif event.is_action_pressed("journal") and notes.lens == null:
		days.catch_up(book, _discovered())
		if not days.pages.written.is_empty():
			notes.read_pages(days.pages, days.clock.says())
			world.process_mode = Node.PROCESS_MODE_DISABLED
			book.unread = false
			_save()
		else:
			notes.tell("There’s nothing in the book yet.")
	else:
		return
	get_viewport().set_input_as_handled()


func _use() -> void:
	if notes.lens != null:
		player.camera_rig.camera.make_current()
		notes.glass(false)
		player.controls_enabled = true
	elif _aboard() or world.swimmer.is_swimming():
		_use_boat()
	elif _at_lens():
		book.lens_found = true
		gull.set_taken(true)
		_clem_says("That’ll fit the spyglass at our hut!")
		_record_discovery()
	elif days.rest.is_on_the_spot():
		days.rest.use()
	elif not hut.prompt().is_empty():
		hut.use()
	elif not _aboard() and player.global_position.distance_to(LOOKOUT) < 3.0:
		player.controls_enabled = false
		_glass.make_current()
		notes.glass(true)
	elif not _aboard() and not mill.prompt().is_empty():
		mill.use()
	elif not _aboard() and not shore.prompt().is_empty():
		shore.use()
	elif not _aboard() and not supplies.prompt().is_empty():
		supplies.use()
	elif _boat_action().is_empty():
		days.rest.use()
	else:
		_use_boat()


# What Clem says, or what you think yourself if you've come without them.
func _clem_says(words: String) -> void:
	notes.tell(("Clem   •   " if days.mate.is_here() else "") + words, 6.0)


func _at_lens() -> bool:
	return not book.lens_found and player.global_position.distance_to(gull.lens_point()) < 2.6


func _record_discovery() -> void:
	book.unread = true
	notes.badge.flash()
	_save()


func _save() -> void:
	_last_save = 0.0
	days.catch_up(book, _discovered())
	days.pack(book)
	if not book.keep(_hull_data(), _rowing_data(), safe):
		notes.tell("Couldn’t keep this voyage.")


func _load_checkpoint() -> bool:
	var data: Dictionary = book.resume()
	if data.is_empty():
		return false
	var xyz: Array = data["feet"]
	var x: float = xyz[0]
	var y: float = xyz[1]
	var z: float = xyz[2]
	safe = Vector3(x, y, z)
	world.swimmer.let_go()
	var course: Dictionary = data["rowing"]
	days.unpack(book, course)
	_restore_boat(data)
	if not _aboard():
		_place(safe)
	supplies.refresh()
	mill.refresh()
	shore.refresh()
	hut.refresh()
	gull.set_taken(book.lens_found)
	# One voyage at sea loaded over another doesn't take the oars again, so nothing has said.
	days.mate.place()
	days.story.all_back()
	return true


func _bearing(target: Vector3) -> String:
	var offset: Vector3 = target - (rowing.boat.global_position if _aboard() else player.global_position)
	var ahead: Vector3 = -get_viewport().get_camera_3d().global_basis.z
	var angle: float = ahead.slide(Vector3.UP).signed_angle_to(offset.slide(Vector3.UP), Vector3.UP)
	var arrow: String = "↑" if absf(angle) < 0.25 else ("←" if angle > 0 else "→")
	return "   %s %d m" % [arrow, roundi(offset.length())]


func _goal() -> String:
	if _aboard():
		if book.lens_found:
			return "Row home to the cove" + _bearing(DayRowing.BERTH)
		if rowing.near_island():
			return "Gull’s Rest"
		if not book.visited:
			return "See what’s shining between the rocks" + _bearing(RINGS)
		return "Follow the sail to Gull’s Rest" + _bearing(DayRowing.ISLAND_BERTH)
	var here: Vector3 = player.global_position
	if here.distance_to(DayRowing.ISLAND) < 17.0:
		if not book.lens_found:
			return "Climb to the sail" + _bearing(gull.lens_point())
		return "Back to the jetty" + _bearing(DayRowing.JETTY)
	if book.lens_found and not book.lens_fitted:
		if here.z < 51.0:
			return "Climb home through the woods" + _bearing(Vector3(-21.2, 26.19, 58.65))
		return "Fit the lens on the hut deck" + _bearing(hut.station())
	if book.lens_fitted:
		return ""
	if not hull.is_discovered():
		return "Meet Clem at the fishing cove" if days.is_clem_at_the_cove() \
				else "Look at the boat in the fishing cove"
	if hull.is_repaired():
		return "Take the oars" if not book.rowed else ""
	if book.stores.is_empty():
		return "Find a way to seal the leak"
	return "Patch the boat at the cove"


# How plainly to say how to swim: at first, then out of the way of the view, and again once
# breath is short.
func _swimming_hint() -> float:
	return maxf(1.0 - smoothstep(HINT_SECONDS, HINT_SECONDS + 1.0, _swimming_for),
			1.0 - smoothstep(SHORT_OF_BREATH, SHORT_OF_BREATH + 0.06, world.swimmer.breath))


func _hint() -> String:
	if _aboard():
		if _return_time > 0.0:
			return "Returning to shore    %d%%    •    Release to cancel" % int(
					100 * _return_time / RETURN_SECONDS)
		if rowing.near_limit() or rowing.boat.global_position.distance_to(BEACH) > 90.0:
			return "The ships are beyond the current   •   Hold %s for home" % InputGlyphs.name_of(&"interact")
		return "Steer with movement   •   Hold %s to return to shore" % InputGlyphs.name_of(&"interact")
	if world.swimmer.is_swimming():
		return "%s  Dive    %s  Rise" % [InputGlyphs.name_of(&"sneak"), InputGlyphs.name_of(&"jump")]
	if hull.is_discovered() and not hull.is_repaired() and book.stores.is_empty():
		var here: Vector3 = player.global_position
		if here.distance_to(BEACH) < 8.0:
			return "%s  See our sketches" % InputGlyphs.name_of(&"journal")
		if here.x < -31.0 and here.z < 34.0:
			return "Something shiny in the broken crate…"
		if here.z > 64.0:
			return "The hive’s up past the summit. They’ll be asleep." if days.life.bees_are_home \
					else "Follow the bees back to their hive"
		if here.x > 10.0 and here.z < 21.0:
			return "Tom keeps a pot by the jetty"
		if here.z > 28.0 and here.x < 3.0:
			return "Look for golden sap above the mill"
	return "%s  Aim     %s  Fire launcher" % [
			InputGlyphs.name_of(&"lock_on"), InputGlyphs.name_of(&"use_tool")]


func _build_boat() -> void:
	rowing = (load("res://scenes/prototype/first_voyage/rowing/day_rowing.tscn")
			as PackedScene).instantiate() as DayRowing
	world.add_child(rowing)
	rowing.setup(world)
	hull = (load("res://scenes/prototype/first_voyage/repair/hull_repair.tscn")
			as PackedScene).instantiate() as VoyageHullRepair
	rowing.boat.add_child(hull)
	rowing.aboard_changed.connect(_crew)
	_rings = Rings.new()
	world.add_child(_rings)
	_rings.global_position = RINGS


func _crew(aboard: bool) -> void:
	world.swimmer.set_physics_process(not aboard)
	grapple.visible = not aboard
	days.mate.place()
	_return_time = 0.0


func _aboard() -> bool:
	return rowing.aboard


func _discovered() -> bool:
	return hull.is_discovered()


func _boat_action() -> String:
	if _aboard():
		if rowing.near_island():
			return "Land at Gull’s Rest    •    Move to row"
		return "Land at the cove    •    Move to row" if rowing.can_land() else ""
	if hull.is_repaired() and rowing.can_recall():
		return "Call the boat over"
	if not rowing.can_board() and player.global_position.distance_to(hull.leak_position()) > 2.6:
		return ""
	if hull.is_repaired():
		if not rowing.can_board():
			return "Step closer to the stern"
		return "Take the oars with Clem" if days.mate.would_come() else "Take the oars"
	if not hull.is_discovered():
		return "Inspect the water in the boat"
	if book.stores.is_empty():
		return "Ask Clem about the split" if days.mate.is_here() else "Think about the split"
	return "Press %s into the split" % book.stores[0]


func _use_boat() -> void:
	# Boarding can start during the final step off the bank. Keep the wading
	# point in reach even if the previous grounded tick was further inland.
	if not _aboard() and rowing.can_board() and not world.swimmer.is_swimming():
		safe = player.global_position
	if _aboard():
		if rowing.land():
			_arrive()
	elif hull.is_repaired() and rowing.can_recall():
		rowing.recall()
		days.mate.place()
	elif hull.discover():
		book.unread = true
		notes.tell("The seam’s open.   %s   Read the journal" % InputGlyphs.name_of(&"journal"))
		notes.badge.flash()
		if days.mate.is_here():
			clem.head.say_now("We can mend that.")
	elif hull.is_repaired():
		if rowing.can_board():
			world.swimmer.let_go()
		days.mate.ask_along()
		if not rowing.board():
			return
		if not book.rowed:
			book.take_oars()
			notes.badge.flash()
			notes.tell("Clem   •   I’ll watch the bow. You take us out!" if days.mate.along
					else "Just me this time. She pulls easily with one aboard.")
	elif book.stores.is_empty():
		var hints: Array[String] = [
			"Remember that sticky pine above the mill?",
			"There’s a split crate on the beach past the rocks.",
			"The hive’s up over the summit. We could use wax." if days.life.bees_are_home
					else "The bees fly home over the summit. We could use wax.",
			"Those boards go to the quay. Tom heats pitch there.",
		]
		_clem_says(hints[_suggestion])
		_suggestion = (_suggestion + 1) % hints.size()
	elif hull.apply_patch(book.stores[0]):
		book.stores.pop_front()
		if days.mate.is_here():
			clem.head.say_now("It’s holding!")
		notes.tell("The water’s stopped coming in.")
	_save()


func _arrive() -> void:
	safe = player.global_position
	if rowing.at_island():
		player.camera_rig.look_along(Vector3.FORWARD)
		if not book.lens_found:
			_clem_says("Something caught the light up there.")
	else:
		player.camera_rig.look_along(Vector3.BACK)
		if book.lens_found and not book.homecoming:
			book.homecoming = true
			_clem_says("Up past the mill, through the wood gate.%s" % (
					" I’ll catch up!" if days.mate.is_here() else ""))


func _at_sea(delta: float) -> void:
	if notes.page.visible:
		return
	if not book.visited and rowing.boat.global_position.distance_to(RINGS) < 5.8:
		book.visited = true
		_rings.answer(rowing.boat)
		book.unread = true
		notes.badge.flash()
		_clem_says("Look! The lights follow us! See that sail past the rocks?"
				if days.mate.along else "The lights follow the boat! There’s a sail past the rocks.")
		_save()
	if Input.is_action_pressed("interact") and not rowing.can_land():
		_return_time += delta
		if _return_time >= RETURN_SECONDS:
			rowing.recover()
			_arrive()
			_save()
	else:
		_return_time = 0.0


func _hull_data() -> Dictionary:
	return hull.snapshot()


func _rowing_data() -> Dictionary:
	return rowing.snapshot()


func _restore_boat(data: Dictionary) -> void:
	var damage: Dictionary = data["hull"]
	var course: Dictionary = data["rowing"]
	hull.restore(damage)
	rowing.restore(course)
	_rings.answer(rowing.boat if book.visited else null)
