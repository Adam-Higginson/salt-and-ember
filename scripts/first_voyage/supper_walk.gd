extends "res://scripts/first_voyage/island.gd"
## From the oak to supper. The player can take any shortcut or stay in the garden.

const Garden = preload("res://scripts/first_voyage/supper_garden.gd")
const Planting = preload("res://scripts/first_voyage/bay_planting.gd")
const GATE := Vector3(-22.45, 26.19, 58.65)
const WAIT := Vector3(-21.4, 25.45, 56.14)
const SECTION := "supper_walk"

enum Leg { RAIL, STAIRS, WOOD, GARDEN, HOME, STEP }

var garden := Garden.new()
var talk: Conversation
var _walker: GroundWalker
var _leg: Leg = Leg.RAIL
var _start: Vector3
var _door: Vector3
var _linger: float = 0.0
var _hud: Hud3D
var _detector: InteractionDetector3D


func begin_walk() -> void:
	safe = player.global_position
	_start = safe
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
	_ready_to_play = true
	player.controls_enabled = true
	notes.show()
	_write(DayPages.SUPPER)


func _write(page: StringName) -> void:
	if days.pages.write(page):
		_record_discovery()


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
	_walker.follow_ground = leg != Leg.RAIL and leg != Leg.STAIRS
	_walker.speed = 1.65 if leg in [Leg.STAIRS, Leg.GARDEN] else 2.4
	if not path.is_empty():
		_walker.walk_via(path)


func _physics_process(delta: float) -> void:
	if not _ready_to_play or notes.page.visible:
		return
	super(delta)
	if not player.controls_enabled:
		return
	var here: Vector3 = player.global_position
	var distance: float = here.distance_to(clem.global_position)
	var at_gate: bool = here.distance_to(GATE) < 4.25 or here.distance_to(Garden.TESS) < 5.5
	if _leg < Leg.GARDEN and at_gate:
		# A player who jumps down can reach the farm first.
		if distance > 12.0:
			_rejoin(WAIT)
		_ask()
	if _leg == Leg.RAIL and here.distance_to(_start) > 0.65:
		_stairs()
	elif _leg == Leg.STAIRS and not _walker.is_walking:
		_wood()
		if distance < 6.5:
			clem.head.say_now("Through the wood gate. I wonder how tall Tess’s beans are now.")
	elif _leg == Leg.GARDEN and garden.invited and player.toolbar.has_item(&"thyme"):
		_linger = maxf(0, _linger - delta)
		if (_linger <= 0 and here.z < 52.0 and here.x > -21.1) or here.distance_to(_door) < 4.0:
			_travel(Leg.HOME, days.village.paths.route_in_world(clem.global_position, _door))
	elif _leg == Leg.HOME and here.distance_to(_door) < 3.0:
		if distance > 10.0:
			_rejoin((world.get_node(^"NellsStepTwin") as Node3D).global_position)
		_leg = Leg.STEP
		clem.head.say_now("I can smell the fish from here.")
		_save()
	# Pause on the way out, but never wait for somebody who is already ahead.
	if _walker.is_walking and distance > 6.5 and _leg != Leg.GARDEN:
		var target: Vector3 = _door if _leg == Leg.HOME else GATE
		var behind: bool = here.distance_to(target) > clem.global_position.distance_to(target)
		if _leg == Leg.STAIRS:
			behind = here.y > clem.global_position.y
		if behind:
			_walker.pause_for(0.22, here)


func _rejoin(at: Vector3) -> void:
	_walker.stop()
	clem.global_position = at
	clem.face_towards(player.global_position)
	clem.snap_turn()
	clem.reset_physics_interpolation()


func _ask() -> void:
	clem.head.say_now("Oh! Nell wanted thyme. Could you ask Tess? She likes you better.")
	var route := PackedVector3Array()
	if clem.global_position.distance_to(WAIT) > 3.0:
		route = days.village.paths.route_in_world(clem.global_position, WAIT)
	route.append_array(PackedVector3Array([WAIT, Vector3(-22.8, 25.2, 56.45), Garden.BEANS]))
	_travel(Leg.GARDEN, route)
	_write(DayPages.TESS)


func _can_talk() -> bool:
	var gap: float = player.global_position.distance_to(garden.tess.global_position)
	if gap > 2.35:
		return false
	var plant: Gatherable3D = garden.nearest(player)
	return not garden.invited or plant == null or gap < player.global_position.distance_to(
			plant.global_position)


func _action() -> String:
	if not _ready_to_play or not player.controls_enabled or notes.page.visible:
		return ""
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


func _use() -> void:
	if _can_talk():
		notes.tell("", 0.0)
		var section: StringName = &"start"
		if garden.invited:
			section = &"thanks" if player.toolbar.has_item(&"thyme") else &"reminder"
		clem.head.hush(true)
		garden.tess.head.hush(true)
		if talk.preview(DialogueLibrary.find(&"supper_garden"), player, garden.tess,
				section, DialogueState.new()):
			await talk.set_aside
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
	player.reach_out()
	# A trellis can hide Clem's bubble. Give this memory the regular banner.
	notes.tell("", 0.0)
	clem.head.hush(true)
	_linger = 0.6
	_write(DayPages.HOMEWARD)
	talk.preview(DialogueLibrary.find(&"supper_garden"), player, clem,
			&"gran", DialogueState.new())


func _process(_delta: float) -> void:
	if not _ready_to_play:
		return
	notes.badge.visible = book.unread and not notes.page.visible and not talk.is_active()
	var action: String = _action()
	_hud.hint_held = not action.is_empty()
	# The campaign detector stays off in the rehearsal. Feed its normal corner
	# prompt only the garden target that will actually receive the press.
	if action.is_empty():
		_detector.focused = null
		_detector.clear_busy()
	else:
		var target: Node = garden.tess.get_node(^"Reach") if _can_talk() else \
				garden.nearest(player).get_node(^"Interactable")
		_detector.focused = target as Interactable3D
		_detector.set_busy(action, "")


func _input(event: InputEvent) -> void:
	if not _ready_to_play or talk.is_active() or get_tree().paused:
		return
	if InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		super(event)


func _save() -> void:
	if not _ready_to_play:
		return
	var route: Array = []
	for point: Vector3 in _walker.remaining():
		route.append([point.x, point.y, point.z])
	var pos: Vector3 = clem.global_position
	book.sections[SECTION] = {"hands": player.toolbar.to_dict(), "picked": garden.harvest(),
			"invited": garden.invited, "leg": _leg, "feet": [pos.x, pos.y, pos.z],
			"route": route, "linger": _linger}
	super()


func _load_checkpoint() -> bool:
	if not super._load_checkpoint():
		return false
	clem.head.hush(true)
	garden.tess.head.hush(true)
	var state: Dictionary = book.section(SECTION)
	days.village.lend(RowingMate.WHO, self)
	clem.set_present(true)
	garden.tend(days.village)
	var invited: bool = state.get("invited", false)
	var picked: Array = state.get("picked", [])
	var hands: Dictionary = state.get("hands", {})
	garden.restore(invited, picked)
	player.toolbar.restore(hands)
	var feet: Array = state.get("feet", [])
	if feet.size() == 3:
		clem.global_position = _position_of(feet)
	_linger = state.get("linger", 0.0)
	var route := PackedVector3Array()
	for point: Array in state.get("route", []):
		route.append(_position_of(point))
	var stage: int = state.get("leg", Leg.RAIL)
	_travel(stage as Leg, route)
	clem.reset_physics_interpolation()
	return true


func _position_of(point: Array) -> Vector3:
	var x: float = point[0]
	var y: float = point[1]
	var z: float = point[2]
	return Vector3(x, y, z)
