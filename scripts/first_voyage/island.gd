extends Node3D
## A separate entry point. Nothing in the main game loads this scene.
signal island_ready

const Outing = preload("res://scripts/first_voyage/twins_outing.gd")
const Discovery = preload("res://scripts/first_voyage/boat_discovery.gd")
const Trail = preload("res://scripts/first_voyage/twins_trail.gd")
const LookoutLight = preload("res://scripts/first_voyage/lookout_light.gd")
const WestBay = preload("res://scripts/first_voyage/west_bay.gd")
const SHORE_SOUND: PackedScene = preload("res://scenes/audio/warm_shore_sound.tscn")
const GullIsland = preload("res://scripts/first_voyage/gulls_rest.gd")
const Hut = preload("res://scripts/first_voyage/hut.gd")
const Inn = preload("res://scripts/first_voyage/inn/needle_and_net.gd")
const InnTalk = preload("res://scripts/first_voyage/inn/inn_talk.gd")
const INN: PackedScene = preload(
		"res://scenes/prototype/first_voyage/inn/needle_and_net.tscn")
const InnHearth = preload("res://scripts/first_voyage/inn/inn_hearth.gd")
const HEARTH: PackedScene = preload("res://scenes/prototype/first_voyage/inn/inn_hearth.tscn")
const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const Supplies = preload("res://scripts/first_voyage/supplies.gd")
const Chore = preload("res://scripts/first_voyage/days/chore.gd")
const HomeCat = preload("res://scripts/first_voyage/days/home_cat.gd")
const PassingWord = preload("res://scripts/first_voyage/days/passing_word.gd")
const RecipeNotes = preload("res://scripts/reading/recipe_notes.gd")
const HomeGoats = preload("res://scripts/first_voyage/days/home_goats.gd")
const Mill = preload("res://scripts/first_voyage/mill.gd")
const Beach = preload("res://scripts/first_voyage/beach.gd")
const Rings = preload("res://scripts/first_voyage/golden_rings.gd")
const MillRun = preload("res://scripts/intro/mill_run.gd")
const HOME: String = "res://scenes/prototype/first_voyage/home.tscn"
const LOOKOUT: Vector3 = Vector3(-6.7, 40, 67.5)
const BEACH: Vector3 = WestBay.SHORE
const HomeShelf = preload("res://scripts/first_voyage/home_shelf/home_shelf.gd")
const RETURN_SECONDS: float = 1.6
const RINGS: Vector3 = Vector3(-93.0, 0, 76.0)
## How long into a swim it says how to dive and rise, and how much breath is left when it says so
## again.
const HINT_SECONDS: float = 7.0
const SHORT_OF_BREATH: float = 0.34

@export var continue_voyage: bool = true

var outing: Outing = Outing.new()
var discovery: Discovery = Discovery.new()
var gull: GullIsland = GullIsland.new()
var hut: Hut = Hut.new()
var inn: Inn
var inn_talk: InnTalk = InnTalk.new()
var hearth: InnHearth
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
## Finds, what they do to the hut, Clem up there, and Jo.
var home: HomeShelf = HomeShelf.new()
var days: VoyageDays = VoyageDays.new()
var _chores: Array[Chore] = []
var _suggestion: int = 0
var _wide_zoom: float = -1.0
var _cove_view: Marker3D
var _glass: Camera3D = Camera3D.new()
var _ready_to_play: bool = false
var _from_glass: bool = false
var _near_clem: bool = false
var _has_turned: bool = false
var _page_step: StickStep = StickStep.new()
var _last_save: float = 0.0
var _return_time: float = 0.0
var _swimming_for: float = 0.0
var _lean: float = 0.0
var _view_at_boat: Node3D = Node3D.new()
var _settling: int = 0


func _ready() -> void:
	var opening: bool = world != null
	if not opening:
		prepare((load(HOME) as PackedScene).instantiate() as ReefWaters)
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
	_glass.global_position = BayFrame.point(15.2, 46.0, 18.2)
	_glass.fov = 28.0
	_glass.look_at(Hut.Den.CENTRE + Vector3.UP * 1.4)
	_place(safe)
	add_child(supplies)
	var bay: WestBay = WestBay.new()
	world.add_child(bay)
	bay.setup(world, _has_pool())
	world.add_child(SHORE_SOUND.instantiate())
	inn = INN.instantiate() as Inn
	world.add_child(inn)
	inn.setup(world)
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
	rowing.island_landing = gull.landing
	world.add_child(hut)
	hut.setup(world, book, notes)
	add_child(home)
	var busy_at_sea := func() -> bool:
		return rowing.aboard or not hull.is_repaired() or rowing.at_island() \
				or not days.story.running.is_empty() or days.clock.part() == &"night"
	home.setup(world, book, notes, gull, busy_at_sea, gull.nest_site)
	home.changed.connect(_save)
	home.worth_writing.connect(_record_discovery)
	hut.changed.connect(home.turn_page)
	hut.changed.connect(_record_discovery)
	hut.recognised.connect(days.see_the_arch)
	shore.changed.connect(_save)
	mill.changed.connect(supplies.refresh)
	mill.changed.connect(_save)
	supplies.acquired.connect(mill.refresh)
	supplies.changed.connect(_save)
	supplies.acquired.connect(_save)
	add_child(days)
	days.setup(world, notes, supplies, rowing)
	var den: Hut.Den = world.get_node(^"TwinsDen") as Hut.Den
	var sunlight := LookoutLight.new()
	den.add_child(sunlight)
	sunlight.setup(bay.get_node(^"BayPlanting/hut_oak") as Node3D, den.nest, days.sky)
	bay.trail.sunlight(days.sky)
	inn.follow(days.sky, days.village)
	world.add_child(inn_talk)
	inn_talk.setup(world, days, inn.public_floor)
	days.watch.talk_through(inn_talk)
	hearth = HEARTH.instantiate() as InnHearth
	inn.add_child(hearth)
	days.life.keep_hens(hearth)
	days.life.keep_goats(func() -> bool:
		return book.boat_leaks.call() and book.leak_seen.call() and "wax" not in book.stores)
	var goats: HomeGoats = days.life.goats
	goats.milking.setup(player, notes, goats)
	goats.patch.join(home.finds)
	_take_on(goats.milking)
	days.life.keep_cat(player)
	days.life.cat.bucket.join(home.finds)
	_take_on(days.life.cat.offering)
	hearth.egg.join(home.finds)
	hearth.cooking.setup(player, notes, _who_might_eat, func() -> Array[Hen]: return hearth.hens)
	_take_on(hearth.cooking)
	hearth.cooking.learned.connect(_write_recipe)
	_words_in_passing()
	home.days.follow(days)
	var trail: Trail = Trail.new()
	world.add_child(trail)
	trail.setup(world, home)
	# Turning a journal page suspends the island. The errand and the walker
	# must always pause together, including during the pickup at the hut.
	world.add_child(outing)
	outing.setup(days, clem, player, home)
	outing.guidance_ended.connect(_on_guidance_ended)
	outing.veranda_reached.connect(_show_cove)
	_sync_tools()
	days.worth_keeping.connect(_save)
	days.worth_writing.connect(_record_discovery)
	if not continue_voyage and not opening:
		home.start_fresh()
	if not opening and (not continue_voyage or not _load_checkpoint()):
		notes.tell("Clem’s at our beach. Follow our flags down from the hut.", 5.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ready_to_play = not opening
	if opening:
		days.go_to(_opening_time())
		days.clock.pause(self)
		days.village.lend(RowingMate.WHO, self)
		player.controls_enabled = false
		notes.hide()
	island_ready.emit()


func _has_pool() -> bool:
	return false


func _opening_time() -> int:
	return 17 * 60


func begin_walk() -> void:
	_from_glass = true
	outing.begin(self)
	player.controls_enabled = true
	notes.show()
	_ready_to_play = true
	if days.pages.write(DayPages.OUTING):
		_record_discovery()


# Peek out over the rail. Moving or taking the camera back ends the glimpse.
func _show_cove() -> void:
	var rig: CameraRig = player.camera_rig
	if rig.is_fixed or rig.is_locked() or rig.is_steered() or not player.controls_enabled \
			or player.travel.length() > 0.5 or rig.held_shot() != null:
		return
	var view := Marker3D.new()
	world.add_child(view)
	view.global_position = Hut.Den.CENTRE + Vector3(-2.65, 2.15, -3.7)
	view.look_at(DayRowing.WEST.lerp(DayRowing.WEST_PIER, 0.55) + Vector3.UP * 2.4)
	_cove_view = view
	rig.hold_shot(view)
	var left: float = 3.5
	while left > 0.0 and rig.held_shot() == view:
		await get_tree().physics_frame
		if not is_instance_valid(view) or not is_instance_valid(rig):
			return
		if player.travel.length() > 0.5 or rig.is_steered() or not player.controls_enabled:
			break
		left -= get_physics_process_delta_time()
	_cove_view = null
	if rig.held_shot() == view:
		rig.release_shot()
	# The rig reads the outgoing transform throughout the blend.
	get_tree().create_timer(rig.blend_seconds + 0.2).timeout.connect(view.queue_free)


func _on_guidance_ended() -> void:
	# The player can beat Clem to the deck, or take a shortcut straight to the water.
	if outing.visited_hut and not _discovered() and days.pages.write(DayPages.HIDEOUT):
		home.turn_page()
		_record_discovery()
	else:
		_save()


# A restored split is also the point where the launcher becomes available.
func _grapple_available() -> bool:
	return hull.is_discovered()


func _sync_tools() -> void:
	var belt: Toolbar = player.toolbar
	if _grapple_available():
		belt.add_tool(Grapple.TOOL)
	else:
		for i: int in Toolbar.SLOT_COUNT:
			var item: HandTool = belt.get_tool(i)
			if item != null and item.id == Grapple.TOOL.id:
				belt.set_tool(i, null)
	grapple.visible = _grapple_available() and not _aboard()


# The normal follow camera puts the player's back directly over the seam.
# Lean in only while bailing on foot. Movement always wins.
func _look_in() -> void:
	_view_at_boat.global_position = hull.to_global(Vector3(2.55, 2.4, 2.25))
	_view_at_boat.look_at(hull.to_global(Vector3(0.48, 0.0, 0.33)))
	player.camera_rig.hold_shot(_view_at_boat)
	_lean = 2.6


func _stand_up() -> void:
	if _lean > 0.0:
		player.camera_rig.release_shot()
		_lean = 0.0


func _fish_line() -> void:
	if not hull.is_discovered() or hull.is_repaired() or _aboard() or notes.page.visible:
		return
	if _by_boat() and days.mate.is_here():
		clem.head.say_now("There were two this morning.")
	else:
		notes.tell("A split in the hull!   %s   Read the journal" % InputGlyphs.name_of(&"journal"))


func prepare(scene: ReefWaters) -> void:
	world = scene
	world.hosted = true
	world.title.enabled = false
	world.sibling = null
	player = world.walk.player
	player.start_items.clear()
	player.start_tools = []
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


func _place(point: Vector3) -> void:
	_settling = 3
	player.global_position = point
	player.reset_motion()
	player.reset_physics_interpolation()
	player.camera_rig.look_along(Vector3(-1,0,-0.32) if point.z > 12.0 else Vector3.FORWARD)


func _physics_process(delta: float) -> void:
	if not _ready_to_play:
		return
	if _lean > 0.0:
		if _lean <= delta or _aboard() or world.swimmer.is_swimming() \
				or not player.is_on_floor() or player.velocity.slide(Vector3.UP).length() > 0.25:
			_stand_up()
		else:
			_lean -= delta
	if _settling > 0:
		_settling -= 1
	elif not _aboard() and player.controls_enabled and player.is_on_floor():
		safe = player.global_position
	if player.global_position.y < -65.0 and not _aboard():
		world.swimmer.let_go()
		_place(safe)
	# Ease the camera inside the spray as the player cuts across the foot of the falls.
	var feet: Vector3 = player.global_position
	if feet.distance_to(LOOKOUT) > 4.0:
		_from_glass = false
	var near_falls: bool = not _aboard() and feet.z > 9.0 and feet.z < 24.0 \
			and feet.x > -24.0 and feet.x < -9.0
	if near_falls and _wide_zoom < 0.0:
		_wide_zoom = player.camera_rig.zoom
		player.camera_rig.zoom = minf(_wide_zoom, 2.75)
	elif not near_falls and _wide_zoom >= 0.0:
		player.camera_rig.zoom = _wide_zoom
		_wide_zoom = -1.0
	if not _aboard() and _by_boat() and days.mate.is_standing_by(6.0):
		if not _near_clem and not book.rowed and not outing.active and not _discovered():
			clem.head.say_now("You found something sticky!" if not book.stores.is_empty() else "Look at the water in the boat.")
			_near_clem = true
		_has_turned = true
		clem.face_towards(player.global_position)
	elif _has_turned:
		_has_turned = false
		days.village.look_back(RowingMate.WHO)
	if not outing.active and home.clem.at_home != home.clem.should_be_home():
		if home.clem.at_home:
			home.clem.leave()
			days.village.give_back(RowingMate.WHO, home)
		elif not days.village.is_lent(RowingMate.WHO) and not days.village.is_indoors(RowingMate.WHO):
			days.village.lend(RowingMate.WHO, home)
			home.clem.stand_at_home()
	if _aboard():
		_at_sea(delta)
	_last_save += delta
	if _last_save > 12.0 and (_aboard() or player.controls_enabled):
		_save()


func _process(delta: float) -> void:
	if not _ready_to_play:
		return
	home.show_carried()
	notes.talking = inn_talk.is_talking()
	notes.hands_full = _busy_with() != null
	if home.jo.is_open():
		notes.prompt.text = ""
		notes.objective.text = ""
		return
	if hut.viewing():
		notes.prompt.text = "%s   Lower the glass" % InputGlyphs.name_of(&"interact")
		return
	if is_instance_valid(_cove_view):
		notes.prompt.text = ""
		return
	notes.prompt.modulate.a = 1.0
	_swimming_for = _swimming_for + delta if world.swimmer.is_swimming() else 0.0
	notes.objective.text = _goal()
	notes.badge.visible = book.unread and not notes.page.visible and not notes.hands_full \
			and notes.lens == null
	if not _aboard() and player.global_position.distance_to(LOOKOUT) < 4.0:
		if _from_glass and not notes.page.visible and notes.lens == null:
			notes.prompt.text = ""
			return
		if not _discovered() and not book.lens_found and not days.pages.written.has(DayPages.OUTING):
			notes.objective.text = "Find our hut through the wood gate"
	if not player.controls_enabled and not _aboard() and notes.lens == null \
			and not supplies.mixing and _busy_with() == null and not days.rest.is_busy \
			and not world.swimmer.is_swimming() \
			and _seat_action().is_empty():
		notes.prompt.text = ""
		return
	if supplies.mixing:
		notes.prompt.text = supplies.stir_prompt()
		return
	if _busy_with() != null:
		notes.prompt.text = _busy_with().busy_prompt()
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
		return _home_action() if not _home_action().is_empty() else _boat_action()
	if not _seat_action().is_empty():
		return _seat_action()
	if not player.controls_enabled or grapple.is_busy():
		return ""
	if _at_lens():
		return "Lift the lens from the brass frame"
	if days.rest.is_on_the_spot():
		return days.rest.prompt()
	if not inn_talk.prompt().is_empty() and not hearth.cooking.is_offering():
		return inn_talk.prompt()
	if _chore_here() != null:
		return _chore_here().prompt()
	if not hut.prompt().is_empty():
		return hut.prompt()
	if not _home_action().is_empty():
		return _home_action()
	if player.global_position.distance_to(LOOKOUT) < 3.0:
		return "Look for our hut"
	if not mill.prompt().is_empty():
		return mill.prompt()
	if not shore.prompt().is_empty():
		return shore.prompt()
	var source: String = supplies.prompt()
	if source.is_empty():
		source = _boat_action()
	return source if not source.is_empty() else days.rest.prompt()


# A job to offer, and to hold the clock for while it's being done.
func _take_on(chore: Chore) -> void:
	_chores.append(chore)
	days.chores.append(chore)
	chore.picked_up.connect(home.finds.picked_up.emit)
	chore.worth_keeping.connect(_save)


func _write_recipe(recipe: Recipe) -> void:
	Game.dialogue.set_flag(recipe.learned_by)
	RecipeNotes.changed(Game.dialogue, recipe.learned_by)
	if days.pages.write(recipe.id):
		Game.dialogue.set_flag(recipe.unread_flag)
		notes.recipe_badge.flash()


# Whether the animals and the inn’s fire are yours to see to yet, so whether to speak of them.
func _has_errands() -> bool:
	return _ready_to_play


# Who knows about the goats and the eggs, and says so as you go by.
func _words_in_passing() -> void:
	var goats: HomeGoats = days.life.goats
	goats.milking.is_open = _has_errands
	days.life.cat.offering.is_open = _has_errands
	var word: PassingWord = PassingWord.new()
	days.add_child(word)
	word.setup(days.village, player)
	word.add(&"Mara", ["That big goat won’t be milked for nothing.", "Sea kale, by the hives. She’s soft on it."],
			Vector2(7 * 60 + 45, 18 * 60),
			func() -> bool: return _has_errands() and not goats.is_fed() and not goats.is_milked())
	word.add(&"Bea", ["If there’s an egg in my basket, have it.", "There’s a pan on the fire. Cook it low."],
			Vector2(17 * 60 + 30, 20 * 60 + 20),
			func() -> bool: return _has_errands() \
					and not Game.dialogue.is_set(&"home_inn_eggs_made"))
	_words_about_the_cat(word)


# Each once and for all, as it gets to know them.
func _words_about_the_cat(word: PassingWord) -> void:
	var home: HomeCat = days.life.cat
	word.add(&"Tom", ["Pinch of bait in the bucket. Help yourself.",
			"The cat won’t take it from me. Might from you."], Vector2(5 * 60 + 30, 18 * 60 + 30),
			func() -> bool: return _has_errands() and home.trust.count() == 0,
			&"home_cat_tom_bucket")
	word.add(&"Tom", ["Took it off you, did he? Once is just a fish.",
			"Come again another day."], Vector2(5 * 60 + 30, 18 * 60 + 30),
			func() -> bool: return _has_errands() and home.trust.count() in [1, 2],
			&"home_cat_tom_once")
	word.add(&"Nell", ["Eleven winters I’ve fed that cat.", "And never once from my hand. It took yours?"],
			Vector2(7 * 60 + 54, 17 * 60),
			func() -> bool: return _has_errands() and home.trust.count() == 2,
			&"home_cat_nell_winters")
	word.add(&"Clem", ["There’s somebody sitting by Nell’s step.", "Stripy. I think it’s waiting for you."],
			Vector2(17 * 60 + 30, 20 * 60 + 10),
			func() -> bool: return _has_errands() and home.is_longed_for(),
			&"home_cat_clem_step")
	word.add(&"Nell", ["Somebody sat by my step till all hours.", "It wasn’t me it wanted."],
			Vector2(7 * 60 + 54, 17 * 60),
			func() -> bool: return _has_errands() and home.is_longed_for() and home.has_waited(),
			&"home_cat_nell_step")


# The two who are about the inn and hungry.
func _who_might_eat() -> Array[Crewmate]:
	var here: Array[Crewmate] = []
	for who: StringName in hearth.cooking.THANKS:
		var one: Crewmate = days.village.residents[who].body
		if days.village.is_about(who) and one.is_present():
			here.append(one)
	return here


# What has their hands full, or null.
func _busy_with() -> Chore:
	for chore: Chore in _chores:
		if chore.is_busy:
			return chore
	return null


func _chore_here() -> Chore:
	for chore: Chore in _chores:
		if not chore.prompt().is_empty():
			return chore
	return null


# The listening seat they are at or in, if any.
func _seat_action() -> String:
	var seat: Sit = Sit.at(player)
	if seat == null:
		return ""
	var chore: Chore = _chore_here()
	if not seat.is_sitting() and chore != null and chore.away() < seat.away_from(player):
		return ""
	return seat.says()


# What the finds and the hut offer. Never in the way of the boat: the voyage comes first.
func _home_action() -> String:
	var by_the_leak: bool = player.global_position.distance_to(hull.leak_position()) <= 2.6
	return "" if rowing.can_board() or by_the_leak else home.prompt()


func _input(event: InputEvent) -> void:
	if not _ready_to_play or home.jo.is_open() or inn_talk.is_talking():
		return
	if book.campaign and (event.is_action_pressed("quick_save") or event.is_action_pressed("quick_load")):
		# The shared pause screen owns campaign quick saves and loads.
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
	elif _busy_with() != null:
		_busy_with().take(event)
	elif event.is_action_pressed("interact") and not _from_glass and not _action().is_empty():
		_use()
	elif event.is_action_pressed("quick_save"):
		_save()
		notes.tell("Voyage kept.   %s" % days.clock.says())
	elif event.is_action_pressed("quick_load") and not grapple.is_busy() and notes.lens == null:
		if _load_checkpoint():
			notes.tell("Back where we left off.")
	elif event.is_action_pressed("journal") and notes.lens == null:
		days.catch_up(book, _discovered())
		var shelf: String = home.journal()
		if not days.pages.written.is_empty() or not shelf.is_empty():
			notes.read_pages(days.pages, days.clock.says(), shelf)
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
	elif _aboard() or (world.swimmer.is_swimming() and _home_action().is_empty()):
		_use_boat()
	elif not _seat_action().is_empty():
		Sit.at(player).press(player)
	elif _at_lens():
		book.lens_found = true
		gull.set_taken(true)
		home.turn_page()
		_clem_says("That’ll fit the spyglass at our hut!")
		_record_discovery()
	elif days.rest.is_on_the_spot():
		days.rest.use()
	elif not inn_talk.prompt().is_empty() and not hearth.cooking.is_offering():
		inn_talk.use()
	elif _chore_here() != null:
		_chore_here().use()
	elif not hut.prompt().is_empty():
		hut.use()
	elif not _home_action().is_empty():
		home.use()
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
	if days.mate.along and _aboard():
		days.mate.bow_speaker.say_now(words)
	elif days.mate.is_here():
		clem.head.say_now(words)
	else:
		notes.tell(words, 6.0)


func _at_lens() -> bool:
	return not book.lens_found and player.global_position.distance_to(gull.lens_point()) < 2.6


func _record_discovery() -> void:
	book.unread = true
	notes.badge.flash()
	_save()


func _save() -> void:
	if not why_not().is_empty():
		return
	if not book.write(capture()):
		notes.tell("Couldn’t keep this voyage.")


func where() -> StringName:
	return SaveGame.FIRST_VOYAGE


func why_not() -> String:
	if _busy_with() != null:
		return HomeKeeper.NOT_NOW
	if not _ready_to_play or (book.campaign and not VoyageSlots.being_played):
		return HomeKeeper.NOT_NOW
	return ""


func capture() -> Dictionary:
	_last_save = 0.0
	days.catch_up(book, _discovered())
	book.sections["outing"] = outing.snapshot()
	book.sections["bailing"] = discovery.snapshot()
	days.pack(book)
	home.pack()
	return book.snapshot(_hull_data(), _rowing_data(), safe)


func _load_checkpoint() -> bool:
	var data: Dictionary = book.resume()
	if data.is_empty():
		return false
	# Unpacking the shelf emits changes. Don't checkpoint a half-restored outing.
	_stand_up()
	var seat: Sit = Sit.at(player)
	if seat != null and seat.is_sitting():
		seat.stand_up()
	var playing: bool = _ready_to_play
	_ready_to_play = false
	var xyz: Array = data["feet"]
	var x: float = xyz[0]
	var y: float = xyz[1]
	var z: float = xyz[2]
	safe = WatchHouse.clear_of(get_tree(), Vector3(x, y, z))
	world.swimmer.let_go()
	var course: Dictionary = data["rowing"]
	days.unpack(book, course)
	_restore_boat(data)
	home.unpack()
	# The story's own schedules put people where they start as its flags come back (Fern, in the
	# garden): the hour has them after that.
	days.village.settle()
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
	discovery.restore(book.section("bailing"))
	outing.restore(book.section("outing"))
	_sync_tools()
	_ready_to_play = playing
	return true


func _bearing(target: Vector3) -> String:
	var offset: Vector3 = target - (rowing.boat.global_position if _aboard() else player.global_position)
	var ahead: Vector3 = -get_viewport().get_camera_3d().global_basis.z
	var angle: float = ahead.slide(Vector3.UP).signed_angle_to(offset.slide(Vector3.UP), Vector3.UP)
	var arrow: String = "↑" if absf(angle) < 0.25 else ("←" if angle > 0 else "→")
	return "   %s %d m" % [arrow, roundi(offset.length())]


func _goal() -> String:
	if _aboard():
		if book.lens_found and rowing.boat.global_position.z < 27.0:
			return "Round the western cliffs" + _bearing(Vector3(-78,0,35))
		if book.lens_found:
			return "Row home to the west beach" + _bearing(DayRowing.WEST)
		if rowing.near_island():
			return "Gull’s Rest"
		if not book.visited:
			return "Follow the lights off the beach" + _bearing(RINGS)
		return ("Find the beach on Gull’s Rest" if gull.beach_landing else "Find the red flag on Gull’s Rest") + _bearing(DayRowing.ISLAND_BERTH)
	var here: Vector3 = player.global_position
	if here.distance_to(DayRowing.ISLAND) < 17.0:
		if not book.lens_found:
			return ("Climb to the tree" if gull.beach_landing else "Climb to the red flag") + _bearing(gull.lens_point())
		return ("Back to the beach" if gull.beach_landing else "Back to the jetty") + _bearing(rowing.island_landing)
	if book.lens_found and not book.lens_fitted:
		if here.y < 19.0:
			return "Follow the teal flags home to fit the lens"
		return "Fit the lens on the hut deck"
	if book.lens_fitted:
		return ""
	if not hull.is_discovered():
		return "See if our little boat still floats"
	if hull.is_repaired():
		return "Take the oars" if not book.rowed else ""
	if book.stores.is_empty():
		return "Get our boat afloat"
	return "Patch our boat on the west beach"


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
		if here.distance_to(BEACH) < 10.0:
			return "%s  See our sketches" % InputGlyphs.name_of(&"journal")
		if here.x < -31.0 and here.z < 34.0:
			return "Something shiny in the broken crate…"
		if here.x < -37.0 and here.z > 66.0:
			return "The shelf trail leads back to the village"
		if here.z > 64.0:
			return "The hive’s up past the summit. They’ll be asleep." if days.life.bees_are_home \
					else "Follow the bees back to their hive"
		if here.x > 10.0 and here.z < 21.0:
			return "Tom keeps a pot by the jetty"
		if here.z > 28.0 and here.x < 3.0:
			return "Look for golden sap above the mill"
	if not hull.is_discovered():
		if player.global_position.distance_to(LOOKOUT) < 3.0:
			return "Through the wood gate by the mill"
		return ""
	return "%s  Aim     %s  Fire launcher" % [
			InputGlyphs.name_of(&"lock_on"), InputGlyphs.name_of(&"use_tool")]


func _build_boat() -> void:
	rowing = (load("res://scenes/prototype/first_voyage/rowing/day_rowing.tscn")
			as PackedScene).instantiate() as DayRowing
	rowing.west_enabled = true
	(rowing.get_node("Rowboat/HullModel") as ThirdPartyModel).tint = Color("ff8061")
	world.add_child(rowing)
	rowing.setup(world)
	hull = (load("res://scenes/prototype/first_voyage/repair/hull_repair.tscn")
			as PackedScene).instantiate() as VoyageHullRepair
	book.boat_leaks = func() -> bool: return not hull.is_repaired()
	book.leak_seen = hull.is_discovered
	rowing.boat.add_child(hull)
	hull.add_child(discovery)
	add_child(_view_at_boat)
	rowing.aboard_changed.connect(_crew)
	_rings = Rings.new()
	world.add_child(_rings)
	_rings.global_position = RINGS


func _crew(aboard: bool) -> void:
	if book.visited:
		_rings.answer(rowing.boat if aboard else null)
	world.swimmer.set_physics_process(not aboard)
	grapple.visible = _grapple_available() and not aboard
	days.mate.place()
	_return_time = 0.0


func _aboard() -> bool:
	return rowing.aboard


func _discovered() -> bool:
	return hull.is_discovered()


func _by_boat() -> bool:
	return player.global_position.distance_to(rowing.boat.global_position) < 10.0


func _boat_action() -> String:
	if _aboard():
		if rowing.near_island():
			return "Land at Gull’s Rest    •    Move to row"
		if rowing.near_west():
			return "Land on our beach    •    Move to row"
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
		return discovery.prompt(world.swimmer.is_under())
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
	elif not hull.is_discovered():
		var under: bool = world.swimmer.is_under()
		if not world.swimmer.is_swimming():
			_look_in()
		if not discovery.use(under):
			_save()
			return
		hull.discover()
		home.turn_page()
		outing.discovered()
		_sync_tools()
		book.unread = true
		notes.badge.flash()
		get_tree().create_timer(0.96).timeout.connect(_fish_line)
	elif hull.is_repaired():
		if rowing.can_board():
			world.swimmer.let_go()
		days.mate.ask_along()
		if not rowing.board():
			return
		if not book.rowed:
			book.take_oars()
			notes.badge.flash()
			if days.mate.along:
				days.mate.bow_speaker.say_now("I’ll watch the bow. You take us out!")
			else:
				notes.tell("Just me this time. She pulls easily with one aboard.")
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
		_sync_tools()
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
		player.camera_rig.look_along(Vector3(1,0,-0.12) if rowing.at_west() else Vector3.BACK)
		if not book.lens_found and days.mate.is_here():
			clem.head.say_now("Home again.")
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
	_check_recovery(delta)


func _check_recovery(delta: float) -> void:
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
	_rings.answer(rowing.boat if book.visited and _aboard() else null)
