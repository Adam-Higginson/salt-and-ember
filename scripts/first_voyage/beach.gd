extends Node3D
## The split crate on the west beach. The guard follows its own eyes, ears and nose.

signal picked_up(item: StringName)
signal changed

const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const Belongings = preload("res://scripts/first_voyage/home_shelf/belongings.gd")
const BAIT: Item = preload("res://data/items/bait_pinch.tres")
const REACH: float = 2.0
const BAIT_RANGE: float = 11.0

var _book: Logbook
var _notes: Notes
var _player: Player3D
var _guard: HungryCrab
var _crate: Node3D
var _post: Vector3
var _sand: Vector3
var _bait: Node3D
var _tin: Node3D = Node3D.new()


func setup(world: HomeWaters, book: Logbook, notes: Notes) -> void:
	_book = book
	_notes = notes
	_player = world.walk.player
	var beach: CrabBeach = world.get_node("CrabBeach") as CrabBeach
	_guard = beach.crab
	_crate = beach.get_node("Crate") as Node3D
	_post = _guard.global_position
	_sand = _post + Vector3(-1.1, 0, -1.4)
	var terrain: Terrain3D = world.get_node("Island/Terrain") as Terrain3D
	_sand.y = GroundSnap.height_at(terrain, _sand.x, _sand.z) + 0.06

	# A nip knocks you back. Keep Nell's spice, fade and dialogue out of this voyage.
	beach.set_physics_process(false)
	var duellist: Duellist = _player.get_node("Duellist") as Duellist
	duellist.hurt.disconnect(beach._on_hurt)
	for event: Signal in [Game.dialogue.flag_changed, Game.dialogue.restored]:
		for link: Dictionary in event.get_connections():
			var callback: Callable = link["callable"]
			if callback.get_object() == beach:
				event.disconnect(callback)
	_guard.damage = 0
	_guard.process_mode = PROCESS_MODE_INHERIT
	_guard.show()
	add_child(_tin)
	_tin.global_position = beach.packet.global_position
	_tin.global_position.y = GroundSnap.height_at(terrain, _tin.global_position.x,
			_tin.global_position.z)
	_band(0.19, 0.28, 0.14, Color("362634"))
	_band(0.20, 0.06, 0.29, Color("f5b440"))
	refresh()


func refresh() -> void:
	_guard.go_home()
	if is_instance_valid(_bait):
		_bait.queue_free()
		_bait = null
	_tin.visible = not _book.beach_done


func prompt() -> String:
	if not _tin.visible:
		return ""
	var here: Vector3 = _player.global_position
	if _guard.is_after_you():
		return "Try the crate" if here.distance_to(_crate.global_position) < REACH else ""
	if here.distance_to(_crate.global_position) < REACH:
		return "Search the split crate" if "pitch" in _book.stores else "Take the tin of pitch"
	if here.distance_to(_post) < BAIT_RANGE and not is_instance_valid(_bait):
		return "Scatter bait    %s  Creep" % InputGlyphs.name_of(Sneaker.ACTION)
	return ""


func use() -> void:
	if prompt().is_empty():
		return
	if _guard.is_after_you():
		_notes.tell("Those claws! Slip behind a rock until it loses you.")
	elif _player.global_position.distance_to(_crate.global_position) < REACH:
		_book.beach_done = true
		_tin.hide()
		if _book.collect("pitch"):
			picked_up.emit(&"pitch")
			_notes.tell(_book.kept_words("pitch"))
		elif Belongings.give(_player, &"sea_glass"):
			picked_up.emit(&"sea_glass")
			_notes.tell("No more pitch. A piece of sea glass, though, right at the bottom.")
		changed.emit()
	else:
		var pinch: ItemInstance = ItemInstance.new(BAIT)
		_bait = Smell.show_food(pinch)
		add_child(_bait)
		_bait.global_position = _sand
		var scent: Smell = Smell.on(_bait, pinch)
		scent.taken.connect(_bait.queue_free)
		_notes.tell("Wait for it to eat, then slip round to the crate.")


func _band(radius: float, height: float, centre: float, colour: Color) -> void:
	var shape: CylinderMesh = CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	shape.material = material
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = shape
	_tin.add_child(part)
	part.position.y = centre
