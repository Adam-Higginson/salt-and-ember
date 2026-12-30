extends "res://scripts/first_voyage/island.gd"
## F6 study. The garden menu has its own rehearsal checkpoint.
## The opening uses the same station with its own inventory and saves.
const Lunch = preload("res://scripts/first_voyage/bay_lunch.gd")
@export var menu: Lunch.Session.Setup
var lunch := Lunch.new()
var _checkpoint: String
var _health: Hearts
var _elapsed_save: float = 0.0
var _last_saved: Dictionary = {}


func _ready() -> void:
	continue_voyage = false
	book.prefix = "user://fireside_study"
	await super()
	_ready_to_play = false
	days.go_to(16 * 60)
	days.clock.pause(self)
	world.add_child(lunch)
	lunch.menu = menu
	lunch.setup(world, player)
	notes.prompt.offset_top = -68
	notes.prompt.offset_bottom = -49
	notes.note.offset_top = -92
	notes.note.offset_bottom = -73
	notes.variations = lunch.discoveries
	lunch.all_read.connect(func() -> void: notes.stock_unread = false)
	lunch.discovered.connect(func() -> void:
		notes.stock_unread = true
		notes.recipe_badge.flash())
	lunch.pages = days.pages
	if menu == null:
		days.pages.write(DayPages.LUNCH)
	lunch.drank.connect(func() -> void:
		notes.tell("Twice the breath underwater for 5 minutes." if menu == null else "A warm meal."))
	var seat: Vector3 = lunch.pot + Vector3(0, 0, 1.25).rotated(Vector3.UP, BayFrame.FACING - 0.95)
	_place(seat + Vector3.UP * 0.25)
	player.face_towards(lunch.pot)
	player.camera_rig.look_along(lunch.pot - seat)
	days.village.lend(RowingMate.WHO, self)
	var rock: Vector3 = lunch.pot + Vector3(-1.88, 0, -2.08).rotated(Vector3.UP, BayFrame.FACING - 0.95)
	rock.y = GroundSnap.height_at(world.get_node(^"Island/Terrain") as Terrain3D, rock.x, rock.z)
	clem.global_position = rock
	clem.face_towards(lunch.pot)
	clem.snap_turn()
	clem.reset_physics_interpolation()
	lunch.net_taken = true
	if menu == null:
		lunch.caught = true
		player.toolbar.add(ItemInstance.new(NetFishing.HERRING))
	else:
		_checkpoint = "user://fireside_%s.save" % menu.id
		_health = (player.get_node(^"Duellist") as Duellist).hearts
		var saved: Dictionary = SaveGame.read(_checkpoint)
		if not saved.is_empty():
			var hands: Dictionary = saved["hands"]
			var work: Dictionary = saved["session"]
			var crafts: Dictionary = saved["crafts"]
			player.toolbar.restore(hands)
			lunch.restore(work)
			Game.crafts.restore(crafts)
			_health.restore(str(saved["health"]).to_int())
		else:
			_health.restore(2)
		lunch.net_taken = true
		lunch.changed.connect(_keep)
		if lunch.cooked and not lunch.simmering:
			_after()
			return
		_supply()
	notes.hide()
	lunch.use()
	if lunch.attending():
		lunch.station.left.connect(_after)


func _keep() -> void:
	if menu == null:
		return
	notes.stock_unread = not lunch.unread.is_empty()
	var state := {"version": SaveGame.VERSION, "hands": player.toolbar.to_dict(),
			"session": lunch.snapshot(), "crafts": Game.crafts.to_dict(), "health": _health.halves}
	if state == _last_saved:
		return
	if SaveGame.put(state, _checkpoint):
		_last_saved = state.duplicate(true)
	else:
		push_warning("Could not save the cooking rehearsal.")


func _supply() -> void:
	if lunch.simmering:
		return
	for item: Item in menu.ingredients:
		if not player.toolbar.has_item(item.id) and not lunch.leftovers.has(String(item.id)):
			player.toolbar.add(ItemInstance.new(item, 2))


func _after() -> void:
	notes.show()
	if menu != null:
		notes.stock_unread = not lunch.unread.is_empty()
		notes.tell("Soup packed. Drink when hurt." if not lunch.simmering else "The pot will keep.")
	else:
		notes.tell("Drink before diving." if lunch.cooked and not lunch.simmering else "The fire will keep.")
	_hint_meal()


func _hint_meal() -> void:
	var drink: String = ""
	var eater := player.get_node(^"Eater") as Eater
	if eater.can_eat():
		drink = "%s  Drink     " % InputGlyphs.name_of(&"use_tool")
	notes.prompt.text = "%s%s  %s" % [drink, InputGlyphs.name_of(&"interact"),
			"Cook again" if lunch.cooked and not lunch.simmering else "Return to the fire"]


func _input(event: InputEvent) -> void:
	if not is_node_ready() or lunch.attending() or get_tree().paused:
		return
	if notes.page.visible:
		if event.is_action_pressed(&"journal") or event.is_action_pressed(&"menu_back") \
				or event.is_action_pressed(&"interact"):
			notes.page.hide()
			world.process_mode = Node.PROCESS_MODE_INHERIT
		get_viewport().set_input_as_handled()
		return
	if menu == null and event.is_action_pressed(&"journal"):
		notes.read_pages(days.pages, days.clock.says())
		if not notes.stock_unread:
			lunch.unread.clear()
		world.process_mode = Node.PROCESS_MODE_DISABLED
		get_viewport().set_input_as_handled()
		return
	if lunch.try_drink(event):
		get_viewport().set_input_as_handled()
		return
	var read_book: bool = menu != null and event.is_action_pressed(&"journal")
	if (not read_book and not event.is_action_pressed(&"interact")) or (player.get_node(^"Eater") as Eater).is_eating():
		return
	get_viewport().set_input_as_handled()
	if menu != null:
		_supply()
		if not lunch.simmering:
			for item: Item in menu.ingredients:
				if not player.toolbar.has_item(item.id) and not lunch.leftovers.has(String(item.id)):
					notes.tell("Make room in your belt for the ingredients.")
					return
	elif lunch.cooked and not lunch.simmering and not player.toolbar.has_item(NetFishing.HERRING.id):
		if not player.toolbar.add(ItemInstance.new(NetFishing.HERRING)):
			notes.tell("Make room for a herring.")
			return
	var seat: Vector3 = lunch.pot + Vector3(0, 0, 1.25).rotated(Vector3.UP, BayFrame.FACING - 0.95)
	_place(seat + Vector3.UP * 0.25)
	player.face_towards(lunch.pot)
	player.camera_rig.look_along(lunch.pot - seat)
	var feedback: String = lunch.use()
	if lunch.attending():
		if read_book:
			lunch.station.read_journal()
		notes.hide()
		lunch.station.left.connect(_after)
	else:
		notes.tell(feedback)


func _process(delta: float) -> void:
	super(delta)
	if is_node_ready() and menu != null and lunch.attending() and lunch.simmering:
		_elapsed_save += delta
		if _elapsed_save >= 2.0:
			_elapsed_save = 0
			_keep()
	if is_node_ready() and not lunch.attending():
		_hint_meal()
