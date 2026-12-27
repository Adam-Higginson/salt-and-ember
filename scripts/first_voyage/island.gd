extends Node3D
## A separate entry point. Nothing in the main game loads this scene.
const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const Supplies = preload("res://scripts/first_voyage/supplies.gd")
const HOME: String = "res://scenes/prototype/intro/home_waters.tscn"
const LOOKOUT: Vector3 = Vector3(-6.7, 40, 67.5)
const BEACH: Vector3 = Vector3(-16.7, 0, 8.3)
const RINGS: Vector3 = Vector3(-16.7, 0, -44)

@export var continue_voyage: bool = true

var world: HomeWaters
var player: Player3D
var clem: Crewmate
var book: Logbook = Logbook.new()
var notes: Notes = Notes.new()
var supplies: Supplies = Supplies.new()
var grapple: Grapple
var safe: Vector3 = LOOKOUT + Vector3(0.0, 0.25, 1.7)
var _glass: Camera3D = Camera3D.new()
var _ready_to_play: bool = false
var _near_clem: bool = false
var _last_save: float = 0.0
var _return_time: float = 0.0
var _settling: int = 0


func _ready() -> void:
	world = (load(HOME) as PackedScene).instantiate() as HomeWaters
	world.title.enabled = false
	world.sibling = null
	player = world.walk.player
	player.start_items.clear()
	player.start_tools = [Grapple.TOOL]
	# Leave the physical island, traversal and ambient life running.
	for path: String in ["Walk", "Title", "Story", "Rowboat", "Screen", "Hud3D", "Meter",
			"Errand", "ClemComesAlong", "NellsDoor", "CottageDoor", "TwinsPromise",
			"Kitchen", "IslandStorm", "Stew", "BuoyTending", "LanternFlight",
			"Islanders/Fisherman/Routine", "Islanders/Twin/Routine",
			"Player/InteractionDetector", "Player/LanternSpirit", "Toys", "NetFishing"]:
		var part: Node = world.get_node_or_null(path)
		if part == null:
			continue
		part.process_mode = Node.PROCESS_MODE_DISABLED
		if part is CanvasLayer:
			(part as CanvasLayer).hide()
		elif part is Node3D and path in ["Rowboat", "Player/LanternSpirit"]:
			(part as Node3D).hide()
	(world.get_node("EveningLight") as EveningLight).start_step = EveningLight.SUNSET
	add_child(world)
	world.set_physics_process(false)
	world.set_process(false)
	world.boat.controls_enabled = false
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.show()
	player.controls_enabled = true
	player.camera_rig.camera.make_current()
	grapple = world.get_node("Grapple") as Grapple
	clem = world.get_node("Islanders/Twin") as Crewmate
	clem.directed = true
	add_child(notes)
	add_child(_glass)
	_glass.global_position = Vector3(-13, 25, 23)
	_glass.fov = 16.0
	_glass.look_at(BEACH + Vector3(0, 0, -3))
	_place(safe)
	add_child(supplies)
	_build_boat()
	await get_tree().physics_frame
	supplies.setup(world, book, notes)
	supplies.changed.connect(_save)
	supplies.acquired.connect(_save)
	_clem_ashore()
	if not continue_voyage or not _load_checkpoint():
		notes.tell("Clem’s waiting down at the fishing cove.", 5.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ready_to_play = true


func _clem_ashore() -> void:
	clem.set_present(true)
	clem.global_position = _ground(BEACH + Vector3(1.6, 0, 1.1))
	clem.face_towards(BEACH)
	clem.snap_turn()


func _ground(point: Vector3) -> Vector3:
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	point.y = GroundSnap.height_at(terrain, point.x, point.z) + 0.06
	return point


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
	if player.global_position.y < -5.0 and not _aboard():
		_place(safe)
	if not _aboard() and player.global_position.distance_to(clem.global_position) < 6.0:
		if not _near_clem:
			clem.head.say("Look out there! Can you see the gold rings?")
			_near_clem = true
		clem.face_towards(player.global_position)
	if _aboard():
		_at_sea(delta)
	_last_save += delta
	if _last_save > 12.0 and (_aboard() or player.controls_enabled):
		_save()


func _process(_delta: float) -> void:
	if not _ready_to_play:
		return
	notes.objective.text = _goal()
	if not _aboard() and not _discovered():
		var to_cove: Vector3 = BEACH - player.global_position
		var angle: float = (-player.camera_rig.camera.global_basis.z).signed_angle_to(
				to_cove.normalized(), Vector3.UP)
		var arrow: String = "↑" if absf(angle) < 0.35 else ("←" if angle > 0.0 else "→")
		if to_cove.length() > 8.0:
			notes.objective.text += "   %s %d m" % [arrow, roundi(to_cove.length())]
	notes.badge.visible = book.unread and not notes.page.visible and notes.lens == null
	if not player.controls_enabled and not _aboard() and notes.lens == null and not supplies.mixing:
		notes.prompt.text = ""
		return
	if supplies.mixing:
		notes.prompt.text = supplies.stir_prompt()
		return
	var action: String = _action()
	notes.prompt.text = _hint() if action.is_empty() else "%s   %s" % [
			InputGlyphs.name_of(&"interact"), action]


func _action() -> String:
	if notes.lens != null:
		return "Lower the spyglass"
	if _aboard():
		return _boat_action()
	if not player.controls_enabled or grapple.is_busy():
		return ""
	if player.global_position.distance_to(LOOKOUT) < 3.0:
		return "Look down at the cove"
	var source: String = supplies.prompt()
	return source if not source.is_empty() else _boat_action()


func _input(event: InputEvent) -> void:
	if not _ready_to_play:
		return
	if notes.page.visible:
		if event.is_action_pressed("journal") or event.is_action_pressed("menu_back") \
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
		notes.tell("Voyage kept.")
	elif event.is_action_pressed("quick_load") and not grapple.is_busy() and notes.lens == null:
		if _load_checkpoint():
			notes.tell("Back where we left off.")
	elif event.is_action_pressed("journal") and notes.lens == null:
		if _discovered():
			notes.read(book.rowed)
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
	elif not _aboard() and player.global_position.distance_to(LOOKOUT) < 3.0:
		player.controls_enabled = false
		_glass.make_current()
		notes.glass(true)
	elif not _aboard() and not supplies.prompt().is_empty():
		supplies.use()
	else:
		_use_boat()


func _save() -> void:
	_last_save = 0.0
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
	_restore_boat(data)
	if not _aboard():
		_place(safe)
	supplies.refresh()
	return true


func _goal() -> String:
	return "Meet Clem at the fishing cove"


func _hint() -> String:
	return "%s  Aim     %s  Fire launcher" % [
			InputGlyphs.name_of(&"lock_on"), InputGlyphs.name_of(&"use_tool")]


func _build_boat() -> void:
	pass


func _aboard() -> bool:
	return false


func _discovered() -> bool:
	return false


func _boat_action() -> String:
	return ""


func _use_boat() -> void:
	pass


func _at_sea(_delta: float) -> void:
	pass


func _hull_data() -> Dictionary:
	return {}


func _rowing_data() -> Dictionary:
	return {}


func _restore_boat(_data: Dictionary) -> void:
	pass
