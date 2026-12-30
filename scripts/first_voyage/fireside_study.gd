extends "res://scripts/first_voyage/island.gd"
## F6 study. Start with a real catch in a fresh, separate rehearsal.
## The opening uses the same station with its own inventory and saves.
const Lunch = preload("res://scripts/first_voyage/bay_lunch.gd")
var lunch := Lunch.new()


func _ready() -> void:
	continue_voyage = false
	book.prefix = "user://fireside_study"
	await super()
	_ready_to_play = false
	days.go_to(16 * 60)
	days.clock.pause(self)
	world.add_child(lunch)
	lunch.setup(world, player)
	notes.prompt.offset_top = -68
	notes.prompt.offset_bottom = -49
	notes.note.offset_top = -92
	notes.note.offset_bottom = -73
	notes.variations = lunch.discoveries
	lunch.discovered.connect(func() -> void:
		notes.stock_unread = true
		notes.recipe_badge.flash())
	lunch.pages = days.pages
	days.pages.write(DayPages.LUNCH)
	lunch.drank.connect(func() -> void:
		notes.tell("Twice the breath underwater until supper."))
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
	lunch.caught = true
	player.toolbar.add(ItemInstance.new(NetFishing.HERRING))
	notes.hide()
	lunch.use()
	if lunch.attending():
		lunch.station.left.connect(_after)


func _after() -> void:
	notes.show()
	notes.tell("Drink before diving." if lunch.cooked else "The fire will keep.")
	_hint_meal()


func _hint_meal() -> void:
	var drink: String = ""
	var eater := player.get_node(^"Eater") as Eater
	if eater.has_food_in_hand() and not eater.is_eating():
		drink = "%s  Drink     " % InputGlyphs.name_of(&"use_tool")
	notes.prompt.text = "%s%s  %s" % [drink, InputGlyphs.name_of(&"interact"),
			"Cook again" if lunch.cooked else "Return to the fire"]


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
	if event.is_action_pressed(&"journal"):
		notes.read_pages(days.pages, days.clock.says())
		world.process_mode = Node.PROCESS_MODE_DISABLED
		get_viewport().set_input_as_handled()
		return
	if lunch.try_drink(event):
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed(&"interact") or (player.get_node(^"Eater") as Eater).is_eating():
		return
	get_viewport().set_input_as_handled()
	if lunch.cooked:
		for slot: int in Toolbar.SLOT_COUNT:
			var held: ItemInstance = player.toolbar.get_item(slot)
			if held != null and held.item.id == &"flask" and held.contents.get_contents().is_empty():
				player.toolbar.take_item(slot)
		if not player.toolbar.add(ItemInstance.new(NetFishing.HERRING)):
			notes.tell("Drink a flask to make room.")
			return
		lunch.restore({"caught": true, "discoveries": lunch.discoveries.duplicate()})
		lunch.net_taken = true
	var seat: Vector3 = lunch.pot + Vector3(0, 0, 1.25).rotated(Vector3.UP, BayFrame.FACING - 0.95)
	_place(seat + Vector3.UP * 0.25)
	player.face_towards(lunch.pot)
	player.camera_rig.look_along(lunch.pot - seat)
	var feedback: String = lunch.use()
	if lunch.attending():
		notes.hide()
		lunch.station.left.connect(_after)
	else:
		notes.tell(feedback)


func _process(delta: float) -> void:
	super(delta)
	if is_node_ready() and not lunch.attending():
		_hint_meal()
