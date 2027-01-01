extends Node3D
## The Shelf (#1154): what you find, what it does to the hut, Clem's part in it, and Jo's
## counter. The island talks to this one node; how the parts fit together is its business.
##
## Nothing here is needed for the voyage. It can all be walked past.

signal changed
signal worth_writing

const Belongings = preload("res://scripts/first_voyage/home_shelf/belongings.gd")
const ClemAtHome = preload("res://scripts/first_voyage/home_shelf/clem_at_home.gd")
const Days = preload("res://scripts/first_voyage/home_shelf/voyage_days.gd")
const Finds = preload("res://scripts/first_voyage/home_shelf/island_finds.gd")
const HutShelf = preload("res://scripts/first_voyage/home_shelf/hut_shelf.gd")
const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const Jo = preload("res://scripts/first_voyage/home_shelf/jo_trade.gd")
const NEST: PackedScene = preload("res://scenes/prototype/first_voyage/finds/gulls_nest.tscn")
## On Gull's Rest, across the platform from the mast.
const NEST_AT: Vector3 = Vector3(-7.05, 5.35, -0.45)
const PAGES: Dictionary[StringName, String] = {
	&"shelf": "The hut\n\nIt’s different with\nthings in it. Some days\nthe light does half the\nwork. There’s room for\nmore.",
	&"crab_button": "Two buttons\n\nA gull had the other one\nall this time! One for\nClem, one for me.\nTwo of everything now.",
}

var days: Days = Days.new()
var finds: Finds = Finds.new()
var shelf: HutShelf = HutShelf.new()
var clem: ClemAtHome = ClemAtHome.new()
var jo: Jo = Jo.new()

var _world: ReefWaters
var _player: Player3D
var _book: Logbook
var _notes: Notes
var _page: StringName = &""
var _carried: Label


## [param nest_from] is Gull's Rest. [param busy] says when Clem is wanted by the boat.
func setup(world: ReefWaters, book: Logbook, notes: Notes, nest_from: Node3D,
		busy: Callable, site: Node3D = null) -> void:
	_world = world
	_player = world.walk.player
	_book = book
	_notes = notes
	for part: Node in [days, finds, shelf, clem, jo]:
		add_child(part)
	days.setup(world)
	# The chalk island already has a woven nest at the supplied site.
	var nest := site
	if nest == null:
		nest = NEST.instantiate() as Node3D
		add_child(nest)
		nest.global_position = nest_from.to_global(NEST_AT)
	finds.setup(world, notes, days, nest.global_position)
	shelf.boat_leaks = book.boat_leaks
	shelf.setup(world, book, notes, days)
	clem.setup(world.get_node(^"Islanders/Twin") as Crewmate, shelf)
	clem.wanted_elsewhere = busy
	jo.setup(world, notes, days)
	for part: Node in [days, finds, shelf, jo]:
		part.connect(&"changed", changed.emit)
	shelf.worth_writing.connect(_write)
	_carried = notes.corner_line()


func prompt() -> String:
	if _world.swimmer.is_swimming():
		return finds.prompt()
	for part: Node in [shelf, jo, finds]:
		var words: String = part.call(&"prompt")
		if not words.is_empty():
			return words
	return ""


func use() -> void:
	if _world.swimmer.is_swimming():
		finds.use()
		return
	for part: Node in [shelf, jo, finds]:
		var words: String = part.call(&"prompt")
		if not words.is_empty():
			part.call(&"use")
			return


## The journal's newest page from here, or "".
func journal() -> String:
	return PAGES.get(_page, "")


## The voyage has something newer to write.
func turn_page() -> void:
	_page = &""


## The toolbar isn't drawn in this voyage, so say what's in it.
func show_carried() -> void:
	var words: String = Belongings.words(_player)
	if Game.pockets.coins > 0:
		words += "%s%s" % ["   •   " if not words.is_empty() else "",
				Pockets.in_words(Game.pockets.coins)]
	_carried.text = words
	_carried.visible = not jo.is_open() and not _notes.page.visible and _notes.lens == null


func pack() -> void:
	Belongings.pack(_book, _player, _world)
	_book.sections["finds"] = finds.to_dict()
	_book.sections["hut"] = shelf.to_dict()
	_book.sections["clem_at_hut"] = clem.to_dict()
	_book.sections["shelf_page"] = {"page": String(_page)}


func unpack() -> void:
	Belongings.unpack(_book, _player, _world)
	days.changed.emit()
	finds.restore(_book.section("finds"))
	shelf.restore(_book.section("hut"))
	clem.restore(_book.section("clem_at_hut"))
	_page = StringName(str(_book.section("shelf_page").get("page", "")))


## A voyage from the beginning, whatever the game was holding before.
func start_fresh() -> void:
	Game.dialogue.restore({})
	Game.pockets.reset()
	Game.crafts.restore({})


func _write(what: StringName) -> void:
	_page = what
	worth_writing.emit()
