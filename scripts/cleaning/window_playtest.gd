extends "res://scripts/cleaning/wash_activity.gd"
## Standalone preview with an isolated save.
func _ready() -> void:
	set_process(false)
	set_process_input(false)
	VoyageSlots.prefix = "user://window_playtest_%s" % OS.get_process_id()
	VoyageSlots.use(1)
	_start.call_deferred()


func _start() -> void:
	var beat: BeatPreset = load("res://data/beats/home_ashore.tres") as BeatPreset
	beat.flags[&"home_first_watch"] = 1
	beat.flags[&"home_at_nells"] = 1
	beat.flags[&"once.nells_step"] = 1
	var world: HomeWaters = (load(beat.scene) as PackedScene).instantiate() as HomeWaters
	BeatStarter.prepare(beat, world, Game.dialogue, Game.quests)
	world.walk.first_watch = true
	world.walk.hand_over_seconds = 0.2
	add_child(world)
	await world.walk.came_ashore
	var player: Player3D = world.walk.player
	var door: Node3D = world.get_node("NellsDoor") as Node3D
	(world.get_node("Islanders/Twin") as Crewmate).set_present(false)
	player.global_position = (world.get_node("NellsStepOut") as Node3D).global_position
	player.velocity = Vector3.ZERO
	player.face_towards(door.global_position)
	player.camera_rig.look_along(door.global_position - player.global_position)
	player.reset_physics_interpolation()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for frame: int in 12:
		await get_tree().physics_frame
	var talk: Conversation = Conversation.find(player)
	for frame: int in 150:
		var delta: Vector3 = door.global_position - player.global_position
		delta.y = 0
		if delta.length() < 0.12 or talk.is_active():
			break
		Input.action_press("move_up")
		await get_tree().physics_frame
	Input.action_release("move_up")
	while talk.is_active():
		await get_tree().physics_frame
	var kitchen: Node3D = world.get_node("NellsCottage") as Node3D
	player.global_position = kitchen.to_global(Vector3(-0.68, 0, -1.75))
	player.controls_enabled = false
	player.hide()
	for hud: Node in world.find_children("*", "CanvasLayer", true, false):
		(hud as CanvasLayer).hide()
	pane = kitchen.get_node("Window") as PortalWindow
	if brush:
		pane = make_floor(kitchen, Vector3(.45,.006,-2.04))
		for actor: NodePath in [^"Islanders/Twin", ^"Islanders/Neighbours/Nell"]:
			var person: Node3D = world.get_node(actor) as Node3D
			person.process_mode = Node.PROCESS_MODE_DISABLED
			person.hide()
	begin()
