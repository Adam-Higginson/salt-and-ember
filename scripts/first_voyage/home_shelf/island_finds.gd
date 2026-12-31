extends Node3D
## Things worth picking up about the island. Some are there once; the rest grow back or wash in
## on the second morning after you took them, one lot each and never more, however long you sleep.

signal changed
## A thing that's there only once has been found.
signal found(id: String)
signal picked_up(item: StringName)

const Lookout = preload("res://scripts/first_voyage/lookout_finds.gd")
const Belongings = preload("res://scripts/first_voyage/home_shelf/belongings.gd")
const Days = preload("res://scripts/first_voyage/home_shelf/voyage_days.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const MORNINGS: int = 2
const REACH: float = 1.7
## Swimming, you reach further than you can judge.
const REACH_WET: float = 2.6
const BUTTON: StringName = &"crab_button"


## One place something is found.
class Source:
	var id: String
	var item: StringName
	var at: Vector3
	var prompt: String
	var words: String
	var comes_back: bool
	var shown: Node3D
	var wet: bool = false

	func _init(name_in: String, what: StringName, where: Vector3, asks: String, says: String,
			again: bool) -> void:
		id = name_in
		item = what
		at = where
		prompt = asks
		words = says
		comes_back = again


var _taken: Dictionary[String, int] = {}
var _sources: Array[Source] = []
var _coins: Array[LooseCoins] = []
var _player: Player3D
var _notes: Notes
var _days: Days
var _swimmer: ReefSwimmer
var _lookout: Lookout = Lookout.new()
var _float_glow: OmniLight3D


func setup(world: ReefWaters, notes: Notes, days: Days, nest: Vector3) -> void:
	_player = world.walk.player
	_swimmer = world.swimmer
	_notes = notes
	_days = days
	var ground: Terrain3D = world.get_node(^"Island/Terrain") as Terrain3D
	for node: Node in world.find_children("*", "Gatherable3D", true, false):
		var bush: Gatherable3D = node as Gatherable3D
		if bush.item != null and bush.item.id == &"blackberries" and bush.fruit != null:
			var berries: Source = Source.new(String(bush.picked_flag), &"blackberries",
					bush.global_position, "Pick the blackberries", "A punnet of blackberries.", true)
			berries.shown = bush.fruit
			_sources.append(berries)
	for node: Node in world.find_children("*", "Node3D", true, false):
		if node is LooseCoins:
			_coins.append(node as LooseCoins)
	var glass: Array[Vector2] = [Vector2(-12.3, 6.1), Vector2(-15.0, 8.4), Vector2(-14.3, 6.3)]
	for index: int in glass.size():
		_add(Source.new("sea_glass_%d" % index, &"sea_glass", _on(ground, glass[index]),
				"Pick up the sea glass", "Sea glass, worn smooth.", true), "sea_glass")
	_add(Source.new("amber", &"amber_bee", _on(ground, Vector2(-16.0, 59.6)),
			"Pick up the golden stone", "Old sap, gone to stone. There’s a bee inside.", false),
			"amber_bee")
	add_child(_lookout)
	_lookout.setup(source("amber").shown)
	var box: Source = Source.new(Lookout.LEDGE, &"sea_glass", Lookout.AT,
			"Open the little chest", "A handful of sea glass, all green and blue.", false)
	var gleam: OmniLight3D = OmniLight3D.new()
	gleam.light_color = Color("ffc77f")
	gleam.light_energy = 0.8
	gleam.omni_range = 0.9
	_lookout.add_child(gleam)
	gleam.global_position = box.at + Vector3.UP * 0.45
	box.shown = gleam
	_sources.append(box)
	var patch: Source = Source.new("bean_row_bramble", &"blackberries",
			_on(ground, Vector2(-24.4, 57.85)), "Pick the blackberries",
			"Blackberries, growing through Tess’s fence.", true)
	patch.shown = _lookout.bramble(patch.at)
	_sources.append(patch)
	var float_at: Vector3 = _on(ground, Vector2(-10.0, -38.0)) + Vector3.UP * 0.75
	var ball: Source = Source.new("glass_float", &"glass_float", float_at,
			"Untie the glass float", "A fishing float, a long way from its net.", false)
	ball.wet = true
	_add(ball, "glass_float")
	_float_glow = OmniLight3D.new()
	_float_glow.light_color = Color("7dffc8")
	_float_glow.omni_range = 5.0
	ball.shown.add_child(_float_glow)
	_float_glow.position.y = 0.2
	_add(Source.new("crab_button", BUTTON, nest, "Look in the gull’s nest",
			"String, a fish hook, and a brass button with a crab on it.", false), "crab_button")
	days.changed.connect(refresh)
	refresh()


func _add(source: Source, scene: String) -> void:
	source.shown = (load("res://scenes/prototype/first_voyage/finds/%s.tscn" % scene)
			as PackedScene).instantiate() as Node3D
	add_child(source.shown)
	source.shown.global_position = source.at
	_sources.append(source)


func _on(ground: Terrain3D, spot: Vector2) -> Vector3:
	return Vector3(spot.x, GroundSnap.height_at(ground, spot.x, spot.y), spot.y)


func add_source(extra: Source) -> void:
	_sources.append(extra)


## Whether [param source] has anything there now.
func is_there(source: Source) -> bool:
	if not _taken.has(source.id):
		return true
	return source.comes_back and _days.morning_day() - _taken[source.id] >= MORNINGS


func refresh() -> void:
	for source: Source in _sources:
		source.shown.visible = is_there(source)
	_float_glow.light_energy = 1.8 if _days.part() == Days.NIGHT else 0.5


func source(id: String) -> Source:
	for each: Source in _sources:
		if each.id == id:
			return each
	return null


func ids() -> PackedStringArray:
	var all: PackedStringArray = PackedStringArray()
	for each: Source in _sources:
		all.append(each.id)
	return all


func prompt() -> String:
	var coins: LooseCoins = _near_coins()
	if coins != null:
		return "Pick up the coins"
	var near: Source = _near()
	return near.prompt if near != null else ""


func use() -> void:
	var coins: LooseCoins = _near_coins()
	if coins != null:
		var had: int = Game.pockets.coins
		coins.pick_up(_player)
		if Game.pockets.coins > had:
			picked_up.emit(&"bay_coin")
		_notes.tell("Coins. %d of them." % (Game.pockets.coins - had))
		changed.emit()
		return
	var near: Source = _near()
	if near == null:
		return
	if near.item == BUTTON:
		Game.pockets.keep(BUTTON)
	elif not Belongings.give(_player, near.item):
		_notes.tell("Your arms are full.")
		return
	if near.id == Lookout.LEDGE:
		_lookout.open()
	_taken[near.id] = _days.morning_day()
	refresh()
	_notes.tell(near.words, 5.0)
	picked_up.emit(near.item)
	if not near.comes_back:
		found.emit(near.id)
	changed.emit()


func to_dict() -> Dictionary:
	return {"taken": _taken.duplicate()}


func restore(data: Dictionary) -> void:
	_taken.clear()
	var kept: Dictionary = HomeKeeper.part_of(data, "taken")
	for id: Variant in kept:
		_taken[str(id)] = int(str(kept[id]).to_float())
	_lookout.restore_lid(_taken.has(Lookout.LEDGE))
	refresh()


func _near() -> Source:
	var closest: Source = null
	var here: Vector3 = _player.global_position
	var swimming: bool = _swimmer.is_swimming()
	var best: float = INF
	for source: Source in _sources:
		if source.wet != swimming or not is_there(source):
			continue
		var gap: float = here.distance_to(source.at)
		if gap < (REACH_WET if source.wet else REACH) and gap < best:
			closest = source
			best = gap
	return closest


func _near_coins() -> LooseCoins:
	if _swimmer.is_swimming():
		return null
	for coins: LooseCoins in _coins:
		if coins.is_visible_in_tree() and not coins.is_found() \
				and coins.global_position.distance_to(_player.global_position) < REACH:
			return coins
	return null
