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
	notes.tell("Twice the breath underwater until supper." if lunch.cooked else "The fire will keep.")
	notes.prompt.text = "%s  %s" % [InputGlyphs.name_of(&"interact"),
			"Cook again" if lunch.cooked else "Return to the fire"]


func _input(event: InputEvent) -> void:
	if not is_node_ready() or lunch.attending() or not event.is_action_pressed(&"interact"):
		return
	get_viewport().set_input_as_handled()
	if lunch.cooked:
		get_tree().reload_current_scene()
	elif not lunch.action().is_empty():
		notes.hide()
		lunch.use()
		if lunch.attending():
			lunch.station.left.connect(_after)
