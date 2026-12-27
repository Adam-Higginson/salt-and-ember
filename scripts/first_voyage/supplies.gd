extends Node3D
## Optional stops. All three work before the boat has been seen.
const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const FRUIT: Item = preload("res://data/items/blackberries.tres")
const POT: Vector3 = Vector3(38.45, 1.6, 16.7)
const BASKET: Vector3 = Vector3(32.0, 24.8, 100.8)

signal acquired
signal changed

var mixing: bool = false
var _book: Logbook
var _notes: Notes
var _player: Player3D
var _swarm: BeeSwarm
var _slide: HookLine
var _stick: MeshInstance3D
var _comb: MeshInstance3D
var _drops: Array[MeshInstance3D] = []
var _strokes: int = 0
var _waiting_for_release: bool = false
var _tom: Crewmate
var _grapple: Grapple


func _physics_process(_delta: float) -> void:
	if _waiting_for_release and not Input.is_action_pressed("move_left") \
			and not Input.is_action_pressed("move_right"):
		_waiting_for_release = false
		mixing = false
		_player.controls_enabled = true


func setup(world: HomeWaters, book: Logbook, notes: Notes) -> void:
	_book = book
	_grapple = world.get_node("Grapple") as Grapple
	_notes = notes
	_player = world.walk.player
	_tom = world.get_node("Islanders/Fisherman") as Crewmate
	_tom.directed = true
	_tom.set_present(true)
	_tom.global_position = POT + Vector3(1.1, 0, -0.55)
	_tom.face_towards(POT)
	_tom.snap_turn()
	_swarm = (world.get_node("AskTheBees") as AskTheBees).swarm
	# The prologue has its own thyme lesson and faint sequence.
	for event: Signal in [_swarm.lifted, _swarm.stung]:
		for link: Dictionary in event.get_connections():
			var callback: Callable = link["callable"]
			event.disconnect(callback)
	_swarm.stung.connect(_shoo)
	_swarm.guards = true
	_slide = world.get_node("Launchers/Slides/ToTheHives") as HookLine
	_slide.let_go.connect(_released)
	_cylinder(POT + Vector3.UP * 0.26, 0.36, 0.52, Color("743f29"))
	_cylinder(POT + Vector3.UP * 0.53, 0.315, 0.03, Color("301f24"))
	_stick = _cylinder(POT + Vector3.UP * 0.81, 0.035, 0.76, Color("d19b59"))
	_stick.rotation.z = 0.37
	_comb = _cylinder(_swarm.global_position + Vector3(0.65, -0.3, 0), 0.21, 0.12, Color("ffba32"), 6)
	_comb.rotation.x = 1.2
	var fruit: Node3D = Smell.show_food(ItemInstance.new(FRUIT))
	add_child(fruit)
	fruit.global_position = BASKET
	fruit.global_position.y = GroundSnap.height_at(world.get_node("Island/Terrain") as Terrain3D,
			BASKET.x, BASKET.z) + 0.25
	for t: float in [0.43, 0.52, 0.61]:
		var drop: MeshInstance3D = _cylinder(_slide.point(t) + Vector3.DOWN * 0.35,
				0.15, 0.34, Color("ffa12b"), 6)
		_drops.append(drop)
	refresh()


func refresh() -> void:
	_comb.visible = "wax" not in _book.stores
	_swarm.guards = _comb.visible
	for drop: MeshInstance3D in _drops:
		drop.visible = "resin" not in _book.stores


func prompt() -> String:
	var here: Vector3 = _player.global_position
	if here.distance_to(POT) < 2.7 and "pitch" not in _book.stores:
		return "Mix a little pitch with Tom"
	if here.distance_to(BASKET) < 2.6 and not _book.berries and _comb.visible:
		return "Pick blackberries for the bees"
	if here.distance_to(_swarm.global_position) < 4.5 and _comb.visible:
		if _swarm.lets_you_pick():
			return "Take the wax" if here.distance_to(_swarm.global_position) < 2.1 else ""
		return "Set berries beside the flowers" if _book.berries else "Look for berries up the path"
	if here.distance_to(_slide.top.global_position) < 3.7 and _slide.can_join():
		return "Hook the line to the hives" if not _drops[0].visible else "Hook the line through the resin"
	return ""


func use() -> void:
	var here: Vector3 = _player.global_position
	if here.distance_to(POT) < 2.7:
		mixing = true
		_player.controls_enabled = false
		_strokes = 0
		_player.camera_rig.look_along((POT - here).rotated(Vector3.UP, 0.64))
		_notes.tell("")
		_tom.head.say_now("Side to side, till it shines.")
	elif here.distance_to(BASKET) < 2.6 and not _book.berries:
		_book.berries = true
		_notes.tell("A handful of sweet berries. The bees are just downhill.")
		changed.emit()
	elif here.distance_to(_swarm.global_position) < 4.5:
		if _swarm.lets_you_pick() and here.distance_to(_swarm.global_position) < 2.1:
			_gather("wax")
		elif _book.berries:
			var lure: Vector3 = _swarm.global_position + Vector3(-1.8, -0.4, 0)
			Smell.lay(self, lure, ItemInstance.new(FRUIT))
			_book.berries = false
			_notes.tell("Give them a moment to find the juice.")
		else:
			_notes.tell("There’s a punnet just uphill.")
	else:
		var hook: HookCatch = HookCatch.new()
		hook.kind = HookCatch.Kind.LINE
		hook.line = _slide
		hook.along = 0.28
		hook.point = _slide.point(hook.along)
		hook.goal = hook.point + Vector3.DOWN * HookLine.HANG
		_grapple.fire_at(hook)


func stir_prompt() -> String:
	if _waiting_for_release:
		return "Let go to walk"
	return "Stir  %s    %d / 4     %s  Leave" % [InputGlyphs.name_of(_side()),
			_strokes, InputGlyphs.name_of(&"interact")]


func stir(event: InputEvent) -> void:
	if _waiting_for_release:
		return
	if event.is_action_pressed("interact"):
		_finish()
	elif event.is_action_pressed(_side()):
		_strokes += 1
		var tilt: float = 0.48 if _strokes % 2 == 1 else -0.48
		create_tween().tween_property(_stick, "rotation:z", tilt, 0.16)
		if _strokes == 4:
			_finish()
			_gather("pitch")


func _side() -> StringName:
	return &"move_left" if _strokes % 2 == 0 else &"move_right"


func _finish() -> void:
	_waiting_for_release = true


func _released(_spot: Vector3) -> void:
	if _slide.along >= 0.62 and "resin" not in _book.stores:
		_gather("resin")


func _gather(item: String) -> void:
	if _book.collect(item):
		refresh()
		_notes.tell("Kept a little %s for the boat." % item)
		acquired.emit()


func _shoo() -> void:
	_notes.tell("The bees want some room. Try the berries up the path.")


func _cylinder(at: Vector3, radius: float, height: float, tint: Color,
		sides: int = 16) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	var shape: CylinderMesh = CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = sides
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = tint
	shape.material = paint
	part.mesh = shape
	add_child(part)
	part.global_position = at
	return part
