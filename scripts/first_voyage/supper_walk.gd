extends "res://scripts/first_voyage/island.gd"
## From the oak to supper. The player can take any shortcut or stay in the garden.

const Lunch = preload("res://scripts/first_voyage/bay_lunch.gd")
const Wood = preload("res://scripts/first_voyage/bay_wood.gd")
const SupperCall = preload("res://scripts/first_voyage/supper_call.gd")
const Pool = preload("res://scripts/first_voyage/oak_pool.gd")
const Reef = preload("res://scripts/first_voyage/ribbon_reef.gd")
const Prize = preload("res://scripts/first_voyage/voyage_prize.gd")
const Wreck = preload("res://scripts/first_voyage/bay_wreck.gd")
const Finds = preload("res://scripts/first_voyage/bay_finds.gd")
const Coast = preload("res://scripts/first_voyage/west_bay.gd")
const BELL := 18 * 60 + 40
const Family = preload("res://scripts/intro/family_supper.gd")
const Garden = preload("res://scripts/first_voyage/supper_garden.gd")
const Planting = preload("res://scripts/first_voyage/bay_planting.gd")
const GATE := Vector3(-22.45, 26.19, 58.65)
const WAIT := Vector3(-21.4, 25.45, 56.14)
const SECTION := "supper_walk"

enum Company { LINGER, TOGETHER, AHEAD }
enum Leg { RAIL, STAIRS, WOOD, GARDEN, HOME, STEP }

var _company: Company = Company.LINGER
var _wants_home: bool = false
var _waiting_at_gate: bool = false
var _shared_all: bool = false
var _last_find: int = -1
var lunch := Lunch.new()
var wood := Wood.new()
var _shown_stick: bool = false
var _return_invited: bool = false
var _next_step: float = 0.0
var _last_reward: int = -1
var spotted: bool = false
var morning: bool = false
var _sleeping: bool = false
var _upstairs: bool = false
var pool: Pool
var reef: Reef
var _rope_hint: String = ""
var _bet: int = 0
var _bank: float = 0.0
var _via_log: bool = false
var _via_bridge: bool = false
var _hinted: bool = false
var wreck := Wreck.new()
var finds := Finds.new()
var _prizes: Array[StringName] = []
var _presenting: bool = false
var _bell: bool = false
var _stop: int = 0
var _idle: float = 0.0
var _outbound := PackedVector3Array()
var _bank_end: int
var _bridge_midpoint: Vector3
var inside: bool = false
var board: Counter3D
var supper: Family
var _room: Node3D
var _actors: ActorCues
var _nell: Crewmate
var garden := Garden.new()
var _garden_shot: Camera3D
var talk: Conversation
var _walker: GroundWalker
var _leg: Leg = Leg.RAIL
var _start: Vector3
var _door: Vector3
var _linger: float = 0.0
var _hud: Hud3D
var _detector: InteractionDetector3D


func _has_pool() -> bool:
	return true


func _opening_time() -> int:
	return 11 * 60 + 45


func _grapple_available() -> bool:
	return hull.is_repaired()


func _opening_page() -> StringName:
	return DayPages.SUPPER


func _local_action() -> String:
	return ""


func _home_time() -> bool:
	return true


func begin_walk() -> void:
	safe = player.global_position
	_start = safe
	# As on the night walk, doubling back past Clem must always be possible.
	_allow_passing(true)
	_door = (world.get_node(^"NellsStep") as Node3D).global_position
	_walker = clem.get_node(^"Walker") as GroundWalker
	_walker.follow_ground = false
	_walker.steps_round = false
	_walker.personal_space = 0.0
	world.add_child(garden)
	garden.setup(world, days.village)
	_hud = world.get_node(^"Hud3D") as Hud3D
	_hud.process_mode = Node.PROCESS_MODE_INHERIT
	_hud.show()
	_hud.pause_screen().opened.connect(notes.hide)
	_hud.pause_screen().closed.connect(notes.show)
	_detector = player.get_node(^"InteractionDetector") as InteractionDetector3D
	talk = world.get_node(^"Story/Conversation") as Conversation
	talk.process_mode = Node.PROCESS_MODE_PAUSABLE
	_room = world.get_node(^"NellsCottage") as Node3D
	supper = _room.get_node(^"FamilySupper") as Family
	_actors = world.get_node(^"Story/ActorCues") as ActorCues
	_nell = _actors.find_actor("nell") as Crewmate
	days.village.lend(&"Nell", self)
	_nell.set_present(false)
	for path: String in ["Story/ShotCues", "Story/ActorCues", "Story/WaitCues",
			"Story/FadeCues", "Errand/GiftCues", "Errand/KnifeGift"]:
		world.get_node(path).process_mode = Node.PROCESS_MODE_PAUSABLE
	pool = Pool.new()
	world.add_child(pool)
	pool.setup(player)
	pool.landed.connect(_landing)
	pool.swing.caught.connect(_on_rope_caught)
	reef = Reef.new()
	world.add_child(reef)
	reef.setup(player, world.get_node(^"Island/Terrain") as Terrain3D)
	world.add_child(wreck)
	wreck.setup(world, player)
	world.add_child(lunch)
	lunch.setup(world, player)
	lunch.pages = days.pages
	notes.variations = lunch.discoveries
	lunch.all_read.connect(func() -> void: notes.stock_unread = false)
	lunch.discovered.connect(func() -> void:
		notes.stock_unread = true
		notes.recipe_badge.flash())
	lunch.drank.connect(func() -> void:
		notes.tell("50% more air underwater for 5 minutes."))
	lunch.changed.connect(_save)
	world.add_child(wood)
	wood.setup(world, player)
	world.add_child(finds)
	finds.setup(world.get_node(^"TwinsDen") as Node3D, world.get_node(^"Island/Terrain") as Terrain3D)
	finds.viewing.connect(_shelf_view)
	home.finds.picked_up.connect(_earned)
	supplies.picked_up.connect(_earned)
	shore.picked_up.connect(_earned)
	mill.changed.connect(_earned.bind(&"resin"))
	_outbound = _coast_path()
	_afternoon()
	_ready_to_play = true
	player.controls_enabled = true
	notes.show()
	_offer_resume()


func _offer_resume() -> void:
	if book.campaign:
		if SaveGame.read().get("island") == 1 and _load_checkpoint():
			return
		_write(_opening_page())
		return
	var path: String = "%s_%d.save" % [book.prefix, VoyageSlots.current]
	if FileAccess.file_exists(path) and SaveGame.read(path).get("island") == 1:
		# No opening page or periodic save until the old voyage has been accounted for.
		_ready_to_play = false
		days.clock.pause(self)
		if talk.preview(DialogueLibrary.find(&"supper_kitchen"), player, null,
				&"returning", DialogueState.new()):
			await talk.choice_made
			var resume: bool = talk.selected_choice() == 0
			await talk.set_aside
			_ready_to_play = true
			if resume and _load_checkpoint():
				notes.tell("Back where we left off.")
				return
		_ready_to_play = true
		_afternoon()
	_write(_opening_page())


func _finish_lunch() -> void:
	days.clock.resume(lunch)
	notes.show()
	if lunch.cooked and not lunch.simmering:
		notes.tell("Packed in your flask. %s  Drink before diving." % InputGlyphs.name_of(&"use_tool"))


func _shelf_view(active: bool) -> void:
	(player.get_node(^"Model") as Node3D).visible = not active
	_hud.visible = not active
	notes.visible = not active


func _write(page: StringName) -> void:
	if days.pages.write(page):
		_record_discovery()


# Jolt counts repeated exceptions. Restoring a save after setup must not
# leave an extra exception when Clem stands in the way at the crossing.
func _allow_passing(allowed: bool) -> void:
	if (clem in player.get_collision_exceptions()) == allowed:
		return
	if allowed:
		player.add_collision_exception_with(clem)
	else:
		player.remove_collision_exception_with(clem)


func _stairs() -> void:
	var den: Hut.Den = world.get_node(^"TwinsDen") as Hut.Den
	var path := PackedVector3Array()
	# Leave room for the other twin at the rail. Use the same rise as the collision ramp.
	path.append(den.to_global(Vector3(1.62, 9.5, 7.37)))
	for i: int in range(den.nest.stair_line.size() - 1, -1, -1):
		path.append(den.to_global(den.nest.stair_line[i]))
	path.append(den.to_global(Hut.Den.Nest.START))
	var terrain: Terrain3D = world.get_node(^"Island/Terrain") as Terrain3D
	var entry: Vector3 = Hut.Den.ENTRY
	entry.y = GroundSnap.height_at(terrain, entry.x, entry.z)
	path.append(entry)
	_travel(Leg.STAIRS, path)


func _afternoon() -> void:
	days.clock.real_minutes_per_day = 64.0
	if _bell or inside:
		days.clock.pause(self)
	else:
		days.clock.resume(self)


func _coast_path() -> PackedVector3Array:
	var path := PackedVector3Array()
	var terrain: Terrain3D = world.get_node(^"Island/Terrain") as Terrain3D
	for i: int in range(Planting.HUT_PATH.size() - 1, -1, -1):
		var a: Vector2 = Planting.HUT_PATH[i]
		var p: Vector3 = BayFrame.point(a.x, a.y, 0)
		p.y = GroundSnap.height_at(terrain, p.x, p.z)
		path.append(p)
	# Wait on the bank, off the line between the two bridge posts.
	_bank_end = path.size()
	var bay := world.get_node(^"WestBay") as Coast
	for i: int in 9:
		var t: float = i / 8.0
		var p: Vector3 = bay.bridge_far.lerp(bay.bridge_near, t)
		path.append(BayFrame.point(p.x, p.y, p.z + 0.42 * sin(t * PI)))
		if i == 4:
			_bridge_midpoint = path[-1]
	for i: int in range(Coast.STAIR.size() - 1, -1, -1):
		var step: Vector3 = Coast.STAIR[i]
		path.append(BayFrame.point(step.x, step.y, step.z))
	for a: Vector2 in [Vector2(-8, 29), Vector2(-6, 27), Vector2(-4, 25), Vector2(-4, 22),
			Vector2(-6.5, 18), Vector2(-6.4, 14.8), Vector2(-6.0, 10.5)]:
		var p: Vector3 = BayFrame.point(a.x, a.y, 0)
		p.y = GroundSnap.height_at(terrain, p.x, p.z)
		path.append(p)
	return path


# Reverse the ground actually covered. A conversation halfway down the steps
# should never send Clem the rest of the way to the sea first.
func _back_to_den() -> void:
	var passed: int = _nearest_path(clem.global_position) + 1
	var back: PackedVector3Array = _outbound.slice(0, passed)
	back.reverse()
	_stop = 5
	_travel(Leg.WOOD, back)


func _ramble(delta: float) -> void:
	# A second conversation can change our plans partway to Tess. Keep
	# the remaining route so we can start walking again after a reload.
	if _bell and _company == Company.LINGER and _stop == 6:
		_walker.pause_for(0.14, player.global_position)
		return
	if _stop in [1, 2, 3, 4] and finds.carried and player.global_position.distance_to(
			Hut.Den.ENTRY) < 9.0:
		_back_to_den()
		return
	if not _bell or _company == Company.LINGER:
		_follow_bay(delta)
		return
	if _stop in [1, 2, 3, 4] and _company != Company.LINGER:
		_back_to_den()
		return
	if not _walker.is_walking and _company != Company.LINGER and _stop != 6:
		_stop = 6
		_wood()


func _nearest_path(at: Vector3) -> int:
	var nearest: int = 0
	for i: int in _outbound.size():
		if _outbound[i].distance_squared_to(at) < _outbound[nearest].distance_squared_to(at):
			nearest = i
	return nearest


# The bridge and steps are reliable footing even when the player takes a shortcut.
# Reconsider the destination at bends, never drag the twin straight over a drop.
func _follow_bay(delta: float) -> void:
	_next_step -= delta
	if wood.active():
		_walker.stop()
		return
	if _next_step > 0.0 or pool.is_busy():
		return
	_next_step = 0.32
	var here: Vector3 = player.global_position
	var feet: Vector3 = clem.global_position
	var gap: float = feet.distance_to(here)
	if gap < 2.1:
		_walker.stop()
		clem.face_towards(here)
		return
	var at: int = _nearest_path(feet)
	var goal: int = _nearest_path(here)
	var swimming: bool = world.swimmer.is_swimming()
	var ashore: bool = here.y < 3.2 and feet.y < 3.2
	var inland: bool = here.y > 7.0 and feet.y > 7.0 and at < _bank_end and goal < _bank_end
	if not swimming and (ashore or inland) and gap < 12.0 and absf(feet.y - here.y) < 1.45:
		var spot: Vector3 = here.move_toward(feet, 1.65)
		if _walker.is_way_clear(spot) and player.is_on_floor() and (not ashore or
				spot.distance_to(wreck.guard.global_position) > 6.0):
			_stop = 4 if ashore else 0
			_walker.follow_ground = true
			_walker.speed = 3.7 if gap > 5.0 else 2.2
			_walker.walk_to_point(spot)
			return
	if swimming:
		goal = _nearest_path(lunch.fishing)
	var walking: PackedVector3Array = _walker.remaining()
	if not walking.is_empty() and _nearest_path(walking[-1]) == goal:
		return
	if at == goal or (gap < 2.25 and not swimming):
		_walker.stop()
		clem.face_towards(here)
		return
	var forward: bool = goal > at
	var route: PackedVector3Array = _outbound.slice(mini(at, goal), maxi(at, goal) + 1)
	if not forward:
		route.reverse()
	if feet.distance_to(route[0]) < 1.0 or (feet - route[0]).dot(route[1] - route[0]) > 0.0:
		route.remove_at(0)
	_stop = 1 if at < _bank_end else 3
	if absi(at - _bank_end) < 3:
		_stop = 2
	if not forward and goal == 0:
		_stop = 5
	_travel(Leg.WOOD, route)
	_walker.speed = 4.2 if gap > 6.0 else 2.6


func _outing_done() -> bool:
	return _complete() and lunch.caught and lunch.cooked and wood.defeated and wreck.fed


func _update_outing() -> void:
	var bought: bool = home.shelf.has_piece(&"clockwork_crab") or player.toolbar.has_item(
			&"clockwork_crab")
	var salvage: bool = wreck.broken or ((finds.carried | finds.displayed) & 4) != 0
	var rewards: int = int(wood.defeated) + 2 * int(lunch.cooked) + 4 * int(salvage) \
			+ 8 * int(lunch.caught) + 16 * int(bought)
	if rewards != _last_reward:
		_last_reward = rewards
		finds.progress(wood.defeated, lunch.cooked, salvage, lunch.caught, bought)
		if wood.defeated and not morning and not days.pages.written.has(DayPages.FLOWERS):
			_write(DayPages.FLOWERS)
			notes.tell("Clem planted wildflowers at the den.", 4.0)
	if wreck.fed and not days.pages.written.has(DayPages.BAIT):
		_write(DayPages.BAIT)
	if morning or _bell or _leg >= Leg.GARDEN:
		return
	if days.clock.minutes() >= BELL:
		days.clock.pause(self)
	if wood.nearby() and not wood.given and not _shown_stick and not world.swimmer.is_swimming():
		if clem.global_position.distance_to(player.global_position) < 4.5:
			_shown_stick = true
			clem.head.say_now("That stick by the log looks sturdy." if wood.guards_net() else
					"Hear that knocking? I’ve got a stick for you.")
	if _home_time() and _outing_done() and days.clock.minutes() < BELL \
			and not _return_invited and _can_hear_call():
		_return_invited = true
		clem.head.say_now("Come up and see what we’ve made before supper!")
		_save()


func _wood() -> void:
	var path := PackedVector3Array()
	var fork: int = Planting.HUT_PATH.find(Planting.WOOD_PATH[0])
	for i: int in range(Planting.HUT_PATH.size() - 1, fork, -1):
		var point: Vector2 = Planting.HUT_PATH[i]
		path.append(BayFrame.point(point.x, point.y, Hut.Den.ENTRY.y))
	var start: Vector2 = Planting.WOOD_PATH[0]
	path.append_array(days.village.paths.route_in_world(BayFrame.point(start.x, start.y, 11.6), WAIT))
	_travel(Leg.WOOD, path)


func _travel(leg: Leg, path: PackedVector3Array) -> void:
	_leg = leg
	_walker.stop()
	_walker.follow_ground = leg >= Leg.GARDEN or (leg == Leg.WOOD and _stop == 6)
	_walker.personal_space = 0.88 if leg == Leg.HOME else 0.0
	_walker.speed = 1.65 if leg in [Leg.STAIRS, Leg.GARDEN, Leg.HOME] else 2.4
	if not path.is_empty():
		_walker.walk_via(path)


func _on_rope_caught() -> void:
	if _bet == 1:
		clem.head.hush(true)
	# Until they have crossed by it once, say what the buttons do up there.
	if not days.pages.written.has(DayPages.ROPE):
		_rope_hint = "%s%s Push with the swing   •   %s Leap   •   %s Drop, or hold to steady" % [
				InputGlyphs.name_of(&"move_up"), InputGlyphs.name_of(&"move_down"),
				InputGlyphs.name_of(&"jump"), InputGlyphs.name_of(&"sneak")]
		notes.tell(_rope_hint, 5.0)


func _landing(dry: bool) -> void:
	if notes.note.text == _rope_hint:
		notes.tell("", 0.0)
	if dry and not morning and not days.pages.written.has(DayPages.ROPE):
		_write(DayPages.ROPE)
		_save()
	if _bet != 2 and _stop == 2 and _leg == Leg.WOOD:
		_answer("Both feet dry. How did you do that?" if dry else "That counts as a bath!")


func _answer(words: String) -> void:
	if not morning and clem.global_position.distance_to(player.global_position) < 9.5:
		clem.head.say_now(words)
		_bet = 2


func _play_by_the_water() -> void:
	if morning or _leg >= Leg.GARDEN or _walker.is_walking:
		return
	var gap: float = clem.global_position.distance_to(player.global_position)
	if gap > 9.5:
		return
	var p: Vector3 = pool.to_local(player.global_position)
	if _home_time() and _stop == 4 and not _hinted and gap < 5.0:
		_hinted = true
		clem.face_towards(BayFrame.point(13, 14, -1))
		if reef.chest.is_opened():
			clem.head.say_now("Hold it to your ear. Can you hear the sea?")
		else:
			clem.head.say_now("Follow the stripes through the rock!" if lunch.cooked else
					"Those fish dive deep. Stock first? We’ll last longer down there.")
	if _bell or _stop != 2 or _bet == 2 or not player.is_on_floor():
		return
	if _bet == 0 and p.y >= 7.36 and absf(p.x) > 2.85 and absf(p.x) < 6.2 and absf(p.z) < 5:
		_bet = 1
		_bank = signf(p.x)
		_idle = 65.0
		clem.face_towards(player.global_position)
		clem.head.say_now("Bet you can’t get across with dry feet!")
	elif _bet == 1:
		_crossing_answer(p)


func _crossing_answer(p: Vector3) -> void:
	if pool.is_wet():
		_answer("Wet socks! Did you hear that frog?")
	elif pool.is_on_log():
		_via_log = true
	elif player.global_position.distance_to(_bridge_midpoint) < 1.15:
		_via_bridge = true
	elif (_via_log or _via_bridge) and p.x * _bank < -3.2 and absf(p.z) < 5.4:
		_answer("On the slippery bit, too!" if _via_log else "The bridge? Oh, fine. You win.")


func _at_gate() -> bool:
	var here: Vector3 = player.global_position
	return here.distance_to(GATE) < 4.25 or here.distance_to(Garden.TESS) < 5.5


func _physics_process(delta: float) -> void:
	if not _ready_to_play or notes.page.visible:
		return
	super(delta)
	if finds.close_up.current and player.is_walking:
		finds.lower()
	if talk.is_active() and not inside and not morning:
		_walker.pause_for(0.12, player.global_position)
		return
	if not player.controls_enabled:
		return
	if not inside:
		_update_outing()
		if not morning:
			garden.visit(delta, player)
		_play_by_the_water()
		# A swimmer needs both hands. Wait for solid footing, including after a dive.
		if not _prizes.is_empty() and not _presenting and not talk.is_active() \
				and not supplies.mixing and _busy_with() == null and not grapple.is_busy() \
				and not _aboard() \
				and not world.swimmer.is_swimming() and player.is_on_floor():
			var prize: StringName = _prizes.pop_front()
			_save()
			await _present(prize)
			if prize == &"moon_shell" and not morning and _leg < Leg.GARDEN and _complete():
				notes.tell("Show Clem what you found. Ask about the compass.", 6.0)
			return
	if morning:
		return
	var here: Vector3 = player.global_position
	if inside and supper.served():
		if not _upstairs and _room.to_local(here).y > 3.32:
			_upstairs = true
			_rejoin(_room.to_global(Vector3(-0.94, 3.63, -2.39)))
			clem.head.say_now("I saved you the window bed.")
		return
	var distance: float = here.distance_to(clem.global_position)
	var at_gate: bool = _at_gate()
	if not at_gate:
		_waiting_at_gate = false
	var returned: bool = _return_invited and here.distance_to(Hut.Den.ENTRY) < 7.0 \
			and finds.carried == 0
	var sunset: bool = days.clock.minutes() >= BELL and (not lunch.simmering or here.distance_to(lunch.pot) > 3.0)
	if _home_time() and not _bell and _leg < Leg.GARDEN and (_wants_home or at_gate or returned or sunset) \
			and _can_hear_call():
		_wants_home = false
		if days.clock.minutes() < BELL:
			days.go_to(BELL)
		_chat(&"call")
		return
	if _leg < Leg.GARDEN and at_gate and _bell and not _waiting_at_gate:
		# A player who jumps down can reach the farm first.
		if distance > 12.0:
			_rejoin(WAIT)
		_ask()
	if _leg == Leg.RAIL and (here.distance_to(_start) > 0.65 or _company != Company.LINGER):
		_stairs()
	elif _leg == Leg.STAIRS and not _walker.is_walking:
		_leg = Leg.WOOD
		_idle = 48.0
		if _home_time() and distance < 6.5 and not _bell:
			clem.head.say_now("See the green on the floor? Let’s try the foot of the falls.")
	elif _leg == Leg.WOOD:
		_ramble(delta)
	elif _leg == Leg.GARDEN and garden.invited and player.toolbar.has_item(&"thyme"):
		_linger = maxf(0, _linger - delta)
		# Even a player still beside the herb sees which way home begins.
		if (_linger <= 0 and not _presenting) or here.distance_to(_door) < 4.0:
			_walk_home()
	elif _leg == Leg.HOME and here.distance_to(_door) < 3.0:
		if distance > 10.0:
			_rejoin((world.get_node(^"NellsStepTwin") as Node3D).global_position)
		_leg = Leg.STEP
		clem.head.say_now("I can smell the fish from here.")
		_save()
	if _walker.is_walking and _leg < Leg.GARDEN and _company == Company.TOGETHER:
		# The player can already be on the inland path while Clem is coming
		# off the bridge. That next stretch isn't in remaining() yet.
		var from: Vector3 = clem.global_position if _stop == 6 else Hut.Den.ENTRY
		var ahead: bool = here.y > 12.0 and here.distance_to(WAIT) < from.distance_to(WAIT)
		if distance > 6.0 and not ahead and _behind_on_road(here):
			_walker.pause_for(0.22, here)
	if _walker.is_walking and _leg == Leg.HOME:
		# Turn back at the near bridge post. Further on, wait only for a player
		# behind us on the winding road. Straight-line distance to Nell is
		# misleading here: the road initially leads away from the cottage.
		var bend: bool = clem.global_position.z < 51.0 and here.z > 52.0
		if bend or (distance > 6.5 and _behind_on_road(here)):
			_walker.pause_for(0.22, here)


func _walk_home() -> void:
	# Leave the picking spot free. The village path alone runs straight
	# through the child facing the bush, just where the memory ends.
	var path := PackedVector3Array()
	var start: Vector3 = clem.global_position
	if start.distance_to(Garden.BEANS) < 4.5:
		if start.x < -22.65:
			path.append(Vector3(-22.65, 25.18, 55.9))
		path.append_array(PackedVector3Array([Vector3(-20.15, 25.25, 55.46),
				Vector3(-19.72, 25.35, 54.28), Vector3(-19.68, 25.35, 52.78),
				Vector3(-20.1, 25.53, 50.83)]))
		start = path[-1]
	path.append_array(days.village.paths.route_in_world(start, _door))
	_travel(Leg.HOME, path)


func _behind_on_road(here: Vector3) -> bool:
	var to_go: PackedVector3Array = _walker.remaining()
	# GroundWalker levels every remaining waypoint to the walker's current
	# height. A player downhill can be directly on the path but metres below it.
	for point: Vector3 in to_go:
		if (point - here).slide(Vector3.UP).length_squared() < 3.0 * 3.0:
			return false
	return true


func _rejoin(at: Vector3) -> void:
	_walker.stop()
	clem.global_position = at
	clem.face_towards(player.global_position)
	clem.snap_turn()
	clem.reset_physics_interpolation()


func _ask() -> void:
	clem.head.say_now("There’s Tess by the beans. Could you ask her for the thyme?")
	var route := PackedVector3Array()
	if clem.global_position.distance_to(WAIT) > 3.0:
		route = days.village.paths.route_in_world(clem.global_position, WAIT)
	route.append_array(PackedVector3Array([WAIT, Vector3(-22.8, 25.2, 56.45), Garden.BEANS]))
	_travel(Leg.GARDEN, route)
	_write(DayPages.TESS)


# From the gate, the free camera backs into the roof above the steps.
# Stay on the open side of the bean row for this conversation.
func _frame_tess() -> bool:
	var at: Vector3 = garden.tess.global_position
	var gap: Vector3 = player.global_position - at
	if gap.x < 0.0 or gap.z < -0.1 or gap.length() > 1.8:
		return false
	if _garden_shot == null:
		_garden_shot = Camera3D.new()
		_garden_shot.fov = 58.0
		garden.add_child(_garden_shot)
	_garden_shot.global_position = at + Vector3(1.8, 1.65, -1.05)
	_garden_shot.look_at(at.lerp(player.global_position, 0.42) + Vector3.UP * 0.99)
	player.camera_rig.hold_shot(_garden_shot, true)
	return true


func _beside_clem() -> bool:
	if morning or inside or world.swimmer.is_swimming() or not clem.visible:
		return false
	var gap: Vector3 = clem.global_position - player.global_position
	if gap.length() > 2.35 or absf(gap.y) > 1.45:
		return false
	# When there's something else to use, look at the twin to choose them.
	if pool.near_coin() or finds.target(player.global_position) >= 0 \
			or not lunch.action().is_empty() or finds.at_hammock(player.global_position) \
			or not wreck.action().is_empty() or garden.nearest(player) != null or _can_talk():
		if _can_talk() and gap.length() >= player.global_position.distance_to(
				garden.tess.global_position):
			return false
		return player.facing.dot(gap.slide(Vector3.UP).normalized()) > 0.8
	return true


func _complete() -> bool:
	return (finds.carried | finds.displayed) == (1 << Finds.LABELS.size()) - 1


func _topic() -> StringName:
	if _leg >= Leg.HOME or player.toolbar.has_item(&"thyme"):
		return &"step" if _leg == Leg.STEP else &"home"
	if _leg == Leg.GARDEN:
		return &"sprig" if garden.invited else &"beans"
	var got: int = finds.carried | finds.displayed
	if _complete() and not _shared_all:
		return &"full" if _bell else &"all"
	if wood.nearby() and not wood.given and (not _bell or _company == Company.LINGER):
		return &"stick"
	if _bell:
		return &"ready"
	if player.toolbar.has_item(&"herring") and not (wreck.fed and lunch.cooked):
		return &"fish"
	if player.global_position.distance_to(wreck.guard.global_position) < 9.0 and not wreck.fed:
		return &"supper_later"
	if _stop == 4 and lunch.cooked and not reef.chest.is_opened():
		return &"dive"
	if finds.displayed and not finds.carried:
		return &"shelf"
	if got != 0:
		var subjects: Array[StringName] = [&"shell", &"glass", &"compass", &"moon"]
		if _last_find >= 0 and got & (1 << _last_find):
			return subjects[_last_find]
		for index: int in subjects.size():
			if got & (1 << index):
				return subjects[index]
	if _stop == 4:
		return &"sand"
	return &"pool" if _stop == 2 else &"start"


func _chat(section: StringName) -> void:
	var calling: bool = section == &"call"
	var cutaway := SupperCall.new()
	clem.head.hush(true)
	notes.tell("", 0.0)
	var partner: Crewmate = null if calling else clem
	if not talk.preview(DialogueLibrary.find(&"our_afternoon"), player, partner,
			section, DialogueState.new()):
		return
	var previous: ProcessMode = wreck.guard.process_mode
	wreck.guard.process_mode = Node.PROCESS_MODE_DISABLED
	if calling:
		cutaway.begin(world, player, talk)
	await talk.set_aside
	wreck.guard.process_mode = previous
	if calling:
		cutaway.finish(player)
	if _leg >= Leg.GARDEN:
		return
	var answer: int = talk.selected_choice()
	if section == &"stick" and answer == 1 and _bell:
		_company = Company.TOGETHER
		_waiting_at_gate = false
		_save()
		return
	if section == &"stick" and answer == 0:
		if wood.give():
			_write(DayPages.STICK)
			_save()
			await _present(&"bay_stick")
		else:
			notes.tell("Make room for the stick, then ask Clem again.")
		return
	if section in [&"all", &"full"]:
		_shared_all = true
	if calling or section in [&"ready", &"full"]:
		_bell = true
		_afternoon()
		_company = [Company.TOGETHER, Company.LINGER, Company.AHEAD][answer]
		_waiting_at_gate = _company == Company.LINGER and _at_gate()
		# The call can land on the first grounded frame of a shortcut,
		# before the periodic safe position has caught up.
		if player.is_on_floor():
			safe = player.global_position
		if _waiting_at_gate:
			notes.tell("Ask Tess for thyme whenever you’re ready.", 5.0)
		elif _company == Company.LINGER:
			notes.tell("Talk to Clem when you’re ready to walk to Tess’s.", 6.0)
		elif _company == Company.AHEAD:
			notes.tell("Meet Clem by the beans at the wood gate.", 6.0)
		_write(DayPages.TESS)
		_save()
	elif answer == 1:
		# An early return brings the call forward, never a wait for a timer.
		_wants_home = true
	elif _leg == Leg.WOOD and _stop == 0:
		_idle = minf(_idle, 4.0)
	if section == &"all":
		_save()


func _can_hear_call() -> bool:
	return not wood.active() and not _presenting and not pool.is_busy() and not world.swimmer.is_swimming() \
			and player.is_on_floor() and not finds.close_up.current and not talk.is_active() \
			and wreck.guard.mood != HungryCrab.Mood.FIGHTING


func _can_talk() -> bool:
	var gap: float = player.global_position.distance_to(garden.tess.global_position)
	if gap > 2.35:
		return false
	var plant: Gatherable3D = garden.nearest(player)
	return not garden.invited or plant == null or gap < player.global_position.distance_to(
			plant.global_position)


func _free_roam() -> bool:
	return morning and not inside


func _by_bed() -> bool:
	return player.global_position.distance_to(_room.to_global(Vector3(-2.07, 3.63, -2.39))) < 1.55


func _has_errands() -> bool:
	return super() and morning


func _action() -> String:
	if _ready_to_play and wood.active():
		return ""
	if _ready_to_play and not notes.page.visible and not inside and not _aboard():
		if player.controls_enabled and not _at_step() and _beside_clem():
			return "Talk to Clem"
		if reef.can_open(world.swimmer):
			return "Open the sunken chest"
		if player.controls_enabled and pool.near_coin() and not grapple.is_busy():
			return "Pick up the Tideglass"
	if _free_roam() and (_aboard() or world.swimmer.is_swimming() or grapple.is_busy()):
		return super()
	if not _ready_to_play or not player.controls_enabled or notes.page.visible:
		return ""
	if inside:
		if supper.served() and not morning:
			if _by_bed():
				return "Sleep until morning"
			if not _upstairs and player.global_position.distance_to(clem.global_position) < 1.8:
				return "Look out with Clem"
			return ""
		if _near_exit():
			return "Go outside"
		return supper.kitchen_action()
	if not morning and _at_step():
		return "Go inside"
	var find: int = finds.target(player.global_position)
	if find >= 0:
		return finds.action(find, player.global_position)
	if not lunch.action().is_empty():
		return lunch.action()
	if morning and wood.nearby() and not wood.given:
		return "Take Clem’s stick"
	if finds.at_workbench(player.global_position):
		return "Check our repair supplies"
	if finds.at_hammock(player.global_position):
		return "Rest in the hammock"
	if not wreck.action().is_empty():
		return wreck.action()
	if morning:
		return super()
	if _can_talk():
		return garden.tess.prompt()
	var plant: Gatherable3D = garden.nearest(player)
	if plant == null:
		return ""
	if plant.item != Garden.THYME:
		return "Inspect %s" % plant.item.display_name
	if not garden.invited:
		return "%s · Ask Tess first" % plant.item.display_name
	return plant.prompt(player)


func _at_step() -> bool:
	return _leg == Leg.STEP and player.global_position.distance_to(_door) < 3.0


func _near_exit() -> bool:
	var exit: Node3D = _room.get_node(^"KitchenDoorway") as Node3D
	return player.global_position.distance_to(exit.global_position) < 1.85


func _set_table(meal: Dictionary = {}) -> void:
	supper.rehearse(meal)
	board = supper.board
	if not board.chopped.is_connected(_keep_cut):
		board.chopped.connect(_keep_cut)


func _keep_cut(_grade: int) -> void:
	_save()


func _in_kitchen(active: bool) -> void:
	clem.head.keeps_out_of_chatter = active
	_nell.head.keeps_out_of_chatter = active
	_walker.personal_space = 0.0 if active or _leg != Leg.HOME else 0.88
	_walker.follow_ground = not active and (_leg >= Leg.GARDEN or _stop == 6)


func _doorway() -> void:
	var first: bool = board == null
	var section: StringName = &"leave" if inside else (&"start" if first else &"back")
	_walker.stop()
	_in_kitchen(true)
	_nell.head.hush(true)
	clem.head.hush(true)
	notes.tell("", 0.0)
	if first:
		_set_table()
		var contents: VesselContents = board.slot.get_item().contents
		for previous: ItemInstance in contents.get_contents():
			contents.remove_item(previous)
		contents.add_item(ItemInstance.new(Family.HERRING))
	if not talk.preview(DialogueLibrary.find(&"supper_kitchen"), player, null,
			section, DialogueState.new()):
		_in_kitchen(inside)
		if first:
			board = null
		return
	await talk.set_aside
	inside = _room.visible
	if inside and not _bell:
		_bell = true
		days.go_to(BELL)
	_afternoon()
	_in_kitchen(inside)
	safe = player.global_position
	if first:
		player.toolbar.add_tool(Family.KNIFE)
		_write(DayPages.KNIFE)
	_save()


func _present(section: StringName) -> void:
	# Use the very same camera, raised hands, halo and banner as the fisherman’s gift.
	_presenting = true
	var guard: Node = wreck.guard
	var previous: ProcessMode = guard.process_mode
	var gifts: ChestCues = world.get_node(^"Errand/GiftCues") as ChestCues
	var height: float = gifts.above_hands
	gifts.above_hands = 0.22 if section == &"gran" else 0.14
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	notes.tell("", 0.0)
	clem.head.hush(true)
	_nell.head.hush(true)
	if talk.preview_gift(DialogueLibrary.find(&"supper_garden"), player, section):
		var treasure: Node3D = gifts.treasure()
		if treasure != null:
			# Let the hands pass the face before the prize blooms above them.
			treasure.hide()
			var reveal: Tween = treasure.create_tween()
			reveal.tween_interval(0.56)
			reveal.tween_callback(treasure.show)
			reveal.tween_property(treasure, "scale", Vector3.ONE, 0.22).from(
					Vector3.ONE * 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			Prize.dress(treasure, section, gull._glass)
		await talk.set_aside
	gifts.above_hands = height
	if is_instance_valid(guard):
		guard.process_mode = previous
	_presenting = false


func _night() -> void:
	days.go_to(21 * 60)
	_walker.stop()
	clem.global_transform = (_room.get_node(^"Marks/kitchen_window") as Node3D).global_transform
	clem.reset_physics_interpolation()
	notes.tell("Our room’s upstairs, past the landing.", 6.0)


func _after_supper() -> void:
	var chapter: StringName = &"counting" if spotted else &"listening"
	if (finds.displayed | finds.carried) & 4:
		chapter = &"needle"
	if morning:
		if not _near_exit():
			return
		chapter = &"morning_door"
	elif _by_bed():
		chapter = &"goodnight"
	notes.tell("", 0.0)
	clem.head.hush(true)
	if not talk.preview(DialogueLibrary.find(&"supper_kitchen"), player, null,
			chapter, DialogueState.new()):
		return
	await talk.set_aside
	if chapter == &"morning_door":
		inside = false
		_hud.hint_held = false
		_detector.focused = null
		_detector.clear_busy()
		safe = player.global_position
		_save()
	elif chapter == &"goodnight":
		await _wake()


func _wake() -> void:
	_sleeping = true
	player.controls_enabled = false
	morning = true
	_allow_passing(false)
	garden.end_visit()
	_in_kitchen(false)
	days.clock.wait_until(8 * 60)
	days.clock.real_minutes_per_day = 30.0
	days.village.give_back(RowingMate.WHO, self)
	days.village.give_back(&"Nell", self)
	days.village.give_back(&"Tess", garden)
	days.go_to(8 * 60)
	days.clock.resume(self)
	wreck.guard.armed_day = true
	_place(_room.to_global(Vector3(-2.07, 3.63, -2.39)))
	player.camera_rig.look_along(Vector3.BACK)
	player.camera_rig.reframe()
	var fade: ScreenFade = world.get_node(^"StewFade") as ScreenFade
	await get_tree().create_timer(0.7, false).timeout
	await fade.fade_in(1.2)
	_sleeping = false
	player.controls_enabled = true
	safe = player.global_position
	_write(DayPages.MORNING)
	notes.tell("Clem’s gone down to the beach. The day is yours.", 5.0)
	_save()


func _earned(item: StringName) -> void:
	# Most of what there is to pick up is only worth a line, which showing it off would wipe.
	if _ready_to_play and morning \
			and DialogueLibrary.find(&"supper_garden").has_section(item):
		_prizes.append(item)


func _use_boat() -> void:
	var patched: bool = hull.is_repaired()
	super()
	if not patched and hull.is_repaired() and player.toolbar.has_tool(Grapple.TOOL.id):
		_earned(&"launchers")


func _goal() -> String:
	return super() if hull.is_discovered() else ""


func _use_lunch() -> void:
	var had_net: bool = lunch.net_taken
	var knew: bool = lunch.learned
	var feedback: String = lunch.use()
	if lunch.attending():
		notes.hide()
		days.clock.pause(lunch)
		lunch.station.left.connect(_finish_lunch)
	if lunch.learned and not knew:
		notes.stock_unread = true
		notes.recipe_badge.flash()
		_write(DayPages.LUNCH)
	if lunch.net_taken and not had_net:
		_write(DayPages.NET)
		_save()
		await _present(&"landing_net")
		if wood.guards_net() and wood.nearby():
			clem.head.say_now("Look! Gran’s stone!")
		feedback = ""
	if not feedback.is_empty():
		notes.tell(feedback)
	_save()


func _use() -> void:
	if not _at_step() and _beside_clem():
		_chat(_topic())
		return
	if not inside and not _aboard() and reef.can_open(world.swimmer):
		reef.open()
		_last_find = Reef.REWARD
		finds.take(Reef.REWARD)
		_prizes.append(&"moon_shell")
		days.pages.write(DayPages.FINDS)
		_write(DayPages.ARCH)
		_save()
		notes.tell("Something’s glowing in your pocket. Take a look ashore.", 4.0)
		return
	if not inside and not _aboard() and pool.near_coin() and not grapple.is_busy():
		if pool.coins.pick_up(player):
			pool.restore(true)
			_save()
			# Aim the gift shot across the pool, clear of the boulders on the bank.
			var cues := world.get_node(^"Errand/GiftCues") as ChestCues
			var before: float = cues.gift_shot_angle
			var across: Vector3 = (pool.global_position - player.global_position).slide(Vector3.UP)
			var angle: float = player.facing.signed_angle_to(across, Vector3.UP)
			cues.gift_shot_angle = clampf(rad_to_deg(angle), -65.0, 65.0)
			await _present(&"bay_coin")
			cues.gift_shot_angle = before
		return
	if inside and supper.served():
		await _after_supper()
		return
	if _free_roam() and (_aboard() or world.swimmer.is_swimming()):
		super()
		return
	if inside and not _near_exit():
		var had_fillet: bool = player.toolbar.has_item(Family.FILLET.id)
		await supper.use_kitchen()
		if not had_fillet and player.toolbar.has_item(Family.FILLET.id):
			safe = player.global_position
			_save()
			await _present(&"fillet")
			return
		if supper.served():
			_night()
			safe = player.global_position
			if supper.learned_song():
				days.pages.write(DayPages.GRAN)
				_write(DayPages.SONG)
			else:
				_write(DayPages.GRAN)
			return
		if not board.is_chopping():
			safe = player.global_position
			_save()
		return
	if inside or (not morning and _at_step()):
		_doorway()
		return
	var find: int = finds.target(player.global_position)
	if find >= 0:
		if find == Finds.TITLES.size():
			finds.display(player)
			_save()
			return
		_last_find = find
		finds.take(find)
		_write(DayPages.FINDS)
		_save()
		await _present(Finds.SECTIONS[find])
		if not morning and _leg < Leg.GARDEN and _complete():
			notes.tell("Show Clem what you found. Ask about the compass.", 6.0)
		elif clem.global_position.distance_to(player.global_position) < 6.0:
			clem.head.say_now(Finds.TALES[find])
		return
	if not lunch.action().is_empty():
		_use_lunch()
		return
	if morning and wood.nearby() and not wood.given:
		if wood.give():
			_write(DayPages.STICK)
			_save()
			await _present(&"bay_stick")
		else:
			notes.tell("Make room for the stick first.")
		return
	if finds.at_workbench(player.global_position):
		if hull.is_repaired():
			notes.tell("The seams are tight. She’s ready to sail.")
		elif book.stores.is_empty():
			notes.tell("A sketch of our hull. Wax, resin or pitch will seal the leak.")
		else:
			notes.tell("Ready for the boat: %s." % ", ".join(book.stores))
		return
	if finds.at_hammock(player.global_position):
		if morning:
			home.shelf._rest()
		else:
			days.go_to(mini(BELL, days.clock.minutes() + 45))
			notes.tell("The waves rock you to sleep for a little while.")
			_save()
		return
	if not wreck.action().is_empty():
		var had_bait: bool = player.toolbar.has_item(Wreck.BAIT.id)
		var result: String = wreck.use()
		_save()
		if not had_bait and player.toolbar.has_item(Wreck.BAIT.id):
			await _present(&"bait")
		elif not result.is_empty():
			notes.tell(result)
		return
	if morning:
		var lens: bool = book.lens_found
		super()
		if not lens and book.lens_found:
			_earned(&"voyage_lens")
		return
	if _can_talk():
		# Asking Tess directly also ends a pause at the gate.
		if _leg < Leg.GARDEN:
			_waiting_at_gate = false
			if clem.global_position.distance_to(WAIT) > 12.0:
				_rejoin(WAIT)
			_ask()
		notes.tell("", 0.0)
		var section: StringName = &"start"
		if garden.invited:
			section = &"thanks" if player.toolbar.has_item(&"thyme") else &"reminder"
		clem.head.hush(true)
		garden.tess.head.hush(true)
		if talk.preview(DialogueLibrary.find(&"supper_garden"), player, garden.tess,
				section, DialogueState.new()):
			var framed: bool = _frame_tess()
			await talk.set_aside
			if framed:
				player.camera_rig.look_along(Vector3.BACK)
				player.camera_rig.pitch = -0.37
				player.camera_rig.release_shot(true)
				player.camera_rig.reframe()
			if not garden.invited:
				garden.permit_thyme(true)
				_write(DayPages.THYME)
		return
	var plant: Gatherable3D = garden.nearest(player)
	if plant == null:
		return
	if plant.item != Garden.THYME:
		notes.tell(Garden.INSPECTIONS[plant.item.id])
		return
	if not garden.invited:
		garden.tess.head.say_now("Over here, love. Mind my beans!")
		return
	if not plant.pick(player):
		notes.tell("Your hands are full.")
		return
	# A trellis can hide Clem's bubble. Give this memory the regular banner.
	notes.tell("", 0.0)
	clem.head.hush(true)
	_linger = 0.6
	_write(DayPages.HOMEWARD)
	await _present(&"gran")


func _evening_goal() -> String:
	if inside or morning or talk.is_active() or _presenting:
		return ""
	if wood.active():
		return wood.hint()
	if world.swimmer.is_swimming():
		return "Follow the striped fish under the arch" if not reef.chest.is_opened() else ""
	if _leg == Leg.STEP:
		return "Go inside for supper"
	var here: Vector3 = player.global_position
	var apart: bool = here.distance_to(clem.global_position) > 11.0
	if _leg == Leg.HOME:
		if here.distance_to(_door) < 10.0:
			return "Nell’s front door" + _bearing(_door)
		# Once on the lower lane, the waterwheel is visible ahead. Never
		# send someone back up to a twin still coming down the switchback.
		if here.y < _door.y + 3.0:
			return "Nell’s by the waterwheel" + _bearing(_door)
		if apart and _behind_on_road(here):
			return "Find Clem on the path" + _bearing(clem.global_position)
		return "Across the bridge to Nell’s" if here.z > 49.0 else "Down the lane to the waterwheel"
	if _leg == Leg.GARDEN or _waiting_at_gate:
		return "Pick one sprig beside the watering can" if garden.invited else "Ask Tess for thyme"
	if _bell and _company != Company.LINGER:
		if _company == Company.AHEAD:
			return "Meet Tess at the wood gate"
		if apart:
			if here.distance_to(WAIT) < 12.0:
				return "Tess’s garden" + _bearing(Garden.TESS)
			if _stop == 6 and here.distance_to(WAIT) > clem.global_position.distance_to(WAIT):
				return "Find Clem on the path" + _bearing(clem.global_position)
			return "Follow the woodland path to the gate"
		return "Walk with Clem to Tess’s"
	if here.distance_to(wreck.guard.global_position) < 10.0 and not wreck.fed:
		var held: ItemInstance = player.toolbar.top()
		if held != null and held.item in [Wreck.BAIT, NetFishing.HERRING]:
			return "Hold %s to aim past the crab. Release to throw" % InputGlyphs.name_of(&"use_tool")
		if player.toolbar.has_item(NetFishing.HERRING.id):
			return "Select a herring to distract the crab"
		if player.toolbar.has_item(Wreck.BAIT.id):
			return "Select the scraps to distract the crab"
		return "A hungry crab. Try the net by the shallows"
	if _stop == 5 and _walker.is_walking and not finds.carried:
		return "Clem’s heading back to the den"
	if _return_invited and not _bell:
		return "Back to the den with Clem" if apart or finds.carried == 0 else "Fit your finds in the den"
	if _bell:
		if apart:
			return "Talk to Clem when you’re ready" + _bearing(clem.global_position)
		return "Talk to Clem when you’re ready"
	if _leg <= Leg.STAIRS and player.global_position.y > Hut.Den.ENTRY.y + 2.0:
		return "Take the oak stairs down to the falls"
	if finds.carried and here.distance_to(Hut.Den.ENTRY) < 7.0:
		return "Fit your finds in the den"
	if wood.nearby() and not wood.given:
		return "Ask Clem about the knocking"
	if ((finds.carried | finds.displayed) & 2) == 0:
		return "Sea glass where the falls meet the sand"
	if not lunch.cooked:
		if lunch.simmering:
			return "Finish lunch by the fire"
		if player.toolbar.has_item(&"herring"):
			return "Lunch by the fire"
		return lunch.fishing_goal() if lunch.net_taken else "Find the net by the shallows"
	if finds.carried:
		return "Bring your finds home when you’re ready"
	return "Explore together or ask Clem to head home"


func _process(delta: float) -> void:
	if not _ready_to_play:
		return
	if _free_roam():
		notes.objective.offset_top = 9
		notes.objective.offset_bottom = 28
		super(delta)
		notes.talking = notes.talking or _presenting
		home._carried.hide()
		return
	notes.talking = talk.is_active() or _presenting
	notes.objective.text = _evening_goal()
	notes.badge.visible = book.unread and not notes.page.visible \
			and not talk.is_active() and not supper.at_table()
	if board != null and board.is_chopping():
		return
	var action: String = _action()
	# Keep the bait lesson visible beside Clem, below the action glyph.
	notes.objective.offset_top = 9 if action.is_empty() else 30
	notes.objective.offset_bottom = notes.objective.offset_top + 19
	# ReefGuide hides the land prompt underwater. Use the voyage swim overlay.
	notes.prompt.text = ""
	if world.swimmer.is_swimming() and action.is_empty():
		notes.prompt.modulate.a = 1.0
		notes.prompt.text = _hint()
	elif action.is_empty() and not notes.talking and not inside and lunch.net_taken \
			and not wood.active() and not lunch.cooked and not player.toolbar.has_item(NetFishing.HERRING.id) \
			and player.global_position.distance_to(lunch.fishing) < 6.0:
		notes.prompt.text = lunch.hint()
	if world.swimmer.is_swimming() and not action.is_empty():
		notes.prompt.modulate.a = 1.0
		notes.prompt.text = "%s   %s" % [InputGlyphs.name_of(&"interact"), action]
		action = ""
	_hud.hint_held = not action.is_empty()
	# The campaign detector stays off in the rehearsal. Feed its normal corner
	# prompt for the action that will actually receive the press.
	if action.is_empty():
		_detector.focused = null
		_detector.clear_busy()
	else:
		if not _seat_action().is_empty() or not _local_action().is_empty() or _beside_clem() or pool.near_coin() or inside or _at_step() \
				or finds.target(player.global_position) >= 0 or not wreck.action().is_empty() \
				or not lunch.action().is_empty() or finds.at_hammock(player.global_position) \
				or finds.at_workbench(player.global_position):
			_detector.focused = world.get_node(^"CottageDoor/Reach") as Interactable3D
			_detector.set_busy(action, "")
			return
		var target: Node = garden.tess.get_node(^"Reach") if _can_talk() else \
				garden.nearest(player).get_node(^"Interactable")
		_detector.focused = target as Interactable3D
		_detector.set_busy(action, "")


func _input(event: InputEvent) -> void:
	if lunch.attending():
		return
	if not _ready_to_play or pool.is_busy() or _sleeping or _presenting \
			or talk.is_active() or get_tree().paused or supper.busy():
		return
	if not notes.page.visible and player.controls_enabled and lunch.try_drink(event):
		get_viewport().set_input_as_handled()
		return
	if finds.close_up.current and event.is_pressed() and not event is InputEventMouseMotion:
		finds.lower()
		if event.is_action_pressed("interact") or event.is_action_pressed("menu_back"):
			get_viewport().set_input_as_handled()
			return
	if InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		var unseen: bool = notes.stock_unread
		super(event)
		if unseen and not notes.stock_unread:
			lunch.unread.clear()
			_save()


func why_not() -> String:
	if _sleeping or talk == null or talk.is_active() or supper.busy() \
			or (pool != null and pool.is_busy()):
		return HomeKeeper.NOT_NOW
	return super()


func capture() -> Dictionary:
	var route: Array = []
	for point: Vector3 in _walker.remaining():
		route.append([point.x, point.y, point.z])
	var pos: Vector3 = clem.global_position
	var health: Hearts = (player.get_node(^"Duellist") as Duellist).hearts
	book.sections[SECTION] = {"halves": health.halves,
			"hands": player.toolbar.to_dict(), "picked": garden.harvest(),
			"invited": garden.invited, "leg": _leg, "feet": [pos.x, pos.y, pos.z],
			"prizes": _prizes.duplicate(), "frog_coins": pool.pocketed,
			"lunch": lunch.snapshot(), "fed": wreck.fed, "stock_unread": notes.stock_unread,
			"stick": wood.given, "won": wood.defeated, "returning": _return_invited,
			"broken": wreck.broken, "defeated": wreck.defeated,
			"carried": finds.carried, "displayed": finds.displayed,
			"spotted": spotted, "morning": morning, "upstairs": _upstairs,
			"bet": _bet, "bank": _bank, "via_log": _via_log,
			"via_bridge": _via_bridge, "hinted": _hinted,
			"waiting_at_gate": _waiting_at_gate,
			"shared_all": _shared_all, "company": _company, "last_find": _last_find,
			"bell": _bell, "stop": _stop, "idle": _idle,
			"route": route, "linger": _linger, "inside": inside,
			"meal": supper.meal_snapshot() if board != null else {},
			"board": board.to_dict() if board != null else {}}
	return super()


func _load_checkpoint() -> bool:
	if _presenting:
		talk.stop()
	if board != null:
		board.stop_chopping()
	if pool != null:
		pool.let_go_now()
	if not super._load_checkpoint():
		return false
	clem.head.hush(true)
	garden.tess.head.hush(true)
	var state: Dictionary = book.section(SECTION)
	_prizes.clear()
	for prize: Variant in state.get("prizes", []):
		_prizes.append(StringName(str(prize)))
	var taken: bool = state.get("frog_coins", false)
	pool.restore(taken)
	# A dive can leave the last floor contact on the seabed. Later dry saves
	# belong to their own shore, even with the shell still in the collection.
	if _prizes.has(&"moon_shell") and not _aboard() and safe.y < world.sea.global_position.y:
		safe = BayFrame.point(-3, 24, 0.35)
		_place(safe)
		player.camera_rig.look_along(Vector3(sin(BayFrame.FACING), 0, cos(BayFrame.FACING)))
		player.camera_rig.reframe()
	morning = state.get("morning", false)
	if morning:
		_allow_passing(false)
		garden.end_visit()
	else:
		_allow_passing(true)
	spotted = state.get("spotted", false)
	_upstairs = state.get("upstairs", false)
	if not morning:
		days.village.lend(RowingMate.WHO, self)
		days.village.lend(&"Nell", self)
		clem.set_present(true)
		garden.tend(days.village)
	var invited: bool = state.get("invited", false)
	var picked: Array = state.get("picked", [])
	var hands: Dictionary = state.get("hands", {})
	garden.restore(invited, picked)
	player.toolbar.restore(hands)
	var health: Hearts = (player.get_node(^"Duellist") as Duellist).hearts
	var halves: int = state.get("halves", health.max_halves)
	health.restore(halves)
	var feet: Array = state.get("feet", [])
	if not morning and feet.size() == 3:
		clem.global_position = _position_of(feet)
	_linger = state.get("linger", 0.0)
	var route := PackedVector3Array()
	for point: Array in state.get("route", []):
		route.append(_position_of(point))
	var stage: int = state.get("leg", Leg.RAIL)
	_stop = state.get("stop", 0)
	_idle = state.get("idle", 0.0)
	_bell = state.get("bell", false)
	_company = state.get("company", Company.AHEAD if _bell else Company.LINGER)
	_shared_all = state.get("shared_all", false)
	_waiting_at_gate = state.get("waiting_at_gate", false)
	_last_find = state.get("last_find", -1)
	_wants_home = false
	var bag: int = state.get("carried", 0)
	var shelf: int = state.get("displayed", 0)
	finds.restore(bag, shelf)
	reef.restore(((bag | shelf) & (1 << Reef.REWARD)) != 0)
	_bet = state.get("bet", 0)
	_bank = state.get("bank", 0.0)
	_via_log = state.get("via_log", false)
	_via_bridge = state.get("via_bridge", false)
	_hinted = state.get("hinted", false)
	var broken: bool = state.get("broken", false)
	var dead: bool = state.get("defeated", false)
	wreck.restore(broken, dead, morning)
	wreck.fed = state.get("fed", false)
	var lunch_state: Dictionary = state.get("lunch", {})
	var stick: bool = state.get("stick", false)
	var won: bool = state.get("won", false)
	lunch.restore(lunch_state)
	wood.restore(stick, won)
	notes.stock_unread = state.get("stock_unread", false)
	_return_invited = state.get("returning", false)
	_wants_home = false
	_last_reward = -1
	_next_step = 0.0
	if not morning:
		# Old previews left Clem standing on the bridge with no way past.
		if stage == Leg.WOOD and _stop == 2 and clem.global_position.distance_to(
				_bridge_midpoint) < 2.0:
			_rejoin(_outbound[_bank_end - 1])
		_travel(stage as Leg, route)
	var saved_board: Dictionary = state.get("board", {})
	if not saved_board.is_empty():
		var meal: Dictionary = state.get("meal", {})
		_set_table(meal)
		board.restore(saved_board)
		if meal.is_empty() and not board.has_food_to_cut():
			supper.recover_fillet()
	elif board != null:
		board = null
	inside = state.get("inside", false)
	_room.visible = inside
	if morning:
		days.clock.real_minutes_per_day = 30.0
		days.clock.resume(self)
		_hud.hint_held = false
		_detector.focused = null
		_detector.clear_busy()
		_sync_tools()
		return true
	_afternoon()
	_nell.set_present(inside)
	_in_kitchen(inside)
	if inside:
		_actors.handle(&"place", PackedStringArray(["nell", "kitchen_nell_aside"]))
		player.camera_rig.look_along(board.global_position - player.global_position)
		player.camera_rig.reframe()
	clem.reset_physics_interpolation()
	return true


func _position_of(point: Array) -> Vector3:
	var x: float = point[0]
	var y: float = point[1]
	var z: float = point[2]
	return Vector3(x, y, z)
