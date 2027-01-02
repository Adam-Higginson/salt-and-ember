class_name GameTestSuite
extends GdUnitTestSuite
## Base class for this project's test suites, with shared helpers.
##
## Movement, collisions and areas update on physics ticks, so tests wait on an
## exact number of ticks. Waiting on rendered frames would depend on machine
## speed and can pass locally but fail in CI.

## The speed, in metres per second, of the player aboard
## [method new_moored_ship_with_player]: the pace the walks through the ship
## were timed for, kept when the game's own pace changes.
const ROUTE_SPEED: float = 5.0

## The most physics ticks a walk that stops on arriving is given: 25 seconds.
const ARRIVE_TICKS: int = 1500
## Where tests keep a voyage when something saves (sleeping), so they never
## touch the real save. run_tests.sh runs several copies of Godot at once and
## gives each a TEST_SHARD number, but that isn't enough on its own: every
## worktree and every run shares the one user folder, so two runs going at
## once (two sessions, or a run beside someone's own) would both use shard 3's
## file and trample each other's saves. The process id makes the file this
## copy's own. (#267)
static var test_prefix: String = "user://test_voyage%s_%d.slot" % [
		OS.get_environment("TEST_SHARD"), OS.get_process_id()]
## The first slot's file, which is the one in use as each suite starts.
static var test_save: String = test_prefix + "_1.save"


func _init() -> void:
	use_test_saves()
	# Tests never build the player from the pack files, so they run the same
	# with or without them (CI has none). CharacterModel's own tests turn it
	# back on with small stand-in files.
	CharacterModel.packs_enabled = false
	# Growing the grass round the camera every frame made each frame on the
	# home island about 20 times slower, with nothing drawn (#333). The
	# grass's own tests grow it themselves.
	IslandGrass.grows_by_itself = false
	# The player's own settings file is never read or written by a test, and
	# whatever it held is undone (#669).
	GameSettings.path = ""
	GameSettings.restore_defaults()
	InputGlyphs.reset()
	ViewButton.reset()
	# A flow's cover lifts after one frame, however busy the machine, so a
	# test's waits come out the same every run. FrameSettle's own tests turn
	# the wait back on (#675).
	FrameSettle.most_seconds = 0.0
	# Models are read on the spot, so a picture or something picked up comes
	# out on the same frame with the art as without it.
	ThirdPartyModel.reads_at_once = true


## Makes [param folder] look like the user's Studio workspace to [SeStudio],
## which checkpoints and updates only there.
static func make_studio_copy(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder.path_join(".git/studio"))
	var head: FileAccess = FileAccess.open(folder.path_join(".git/HEAD"), FileAccess.WRITE)
	head.store_string("ref: refs/heads/studio\n")


## Has the game keep its voyages in this process's own test files, starting in
## the first slot. A test that moves on to another slot or to copies puts it
## back with this.
static func use_test_saves() -> void:
	VoyageSlots.prefix = test_prefix
	VoyageSlots.use(1)


## Removes this process's test saves when the suite is freed, so runs don't
## leave a file each behind. Safe if there isn't one.
static func erase_test_save() -> void:
	for stem: String in [test_prefix, test_prefix + "_preview"]:
		var in_use: String = VoyageSlots.prefix
		VoyageSlots.prefix = stem
		for slot: int in range(1, VoyageSlots.COUNT + 1):
			VoyageSlots.erase(slot)
		VoyageSlots.prefix = in_use
		SaveGame.erase(stem + "_tried.save")
		if FileAccess.file_exists(stem + "_last.txt"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(stem + "_last.txt"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		erase_test_save()
		# Or the next suite is still playing this one's voyage, and trying a lost fight
		# again loads a save instead.
		VoyageSlots.being_played = false


## Keeps everyone in [param world] where they live: no rounds, so nobody
## wanders into a walk, or into what's in focus, on a random clock (#592). Call
## it as soon as the scene is running. They stay solid, so somebody who stands
## in a path at home still fails the walk. An islander on the move in your way
## is islander_test's job, on a seeded clock.
func hold_islanders_still(world: Node) -> void:
	var held: int = 0
	for node: Node in world.find_children("*", "Node", true, false):
		if node is Islander:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			held += 1
	assert_int(held).override_failure_message("No islanders to hold still.").is_greater(0)


## Holds [param action] until [param arrived] says they're there, then lets go
## and waits two ticks so the player has stopped. For walks whose time depends
## on the pace (stairs): the limit is only there to fail one that never arrives.
func walk_until(runner: GdUnitSceneRunner, action: String, arrived: Callable,
		max_ticks: int = ARRIVE_TICKS) -> bool:
	runner.simulate_action_press(action)
	var there: bool = false
	for tick: int in max_ticks:
		await physics_ticks(runner, 1)
		there = arrived.call()
		if there:
			break
	runner.simulate_action_release(action)
	await physics_ticks(runner, 2)
	return there


## Waits for exactly [param ticks] physics ticks.
func physics_ticks(runner: GdUnitSceneRunner, ticks: int) -> void:
	var tree: SceneTree = runner.scene().get_tree()
	for i: int in ticks:
		await tree.physics_frame


## Waits until [param emitted] fires or [param ticks] physics ticks pass, and
## returns whether it fired. For what the game's own clock times (a cutscene
## step, lamps coming on): a busy machine runs the same ticks, only more
## slowly. [method wait_for_signal] is for what takes real time.
func signal_within_ticks(runner: GdUnitSceneRunner, emitted: Signal, ticks: int) -> bool:
	# A Dictionary, because a lambda gets a copy of a plain bool.
	var state: Dictionary[String, bool] = {"fired": false}
	var on_emitted: Callable = func(..._args: Array) -> void:
		state["fired"] = true
	emitted.connect(on_emitted)
	for tick: int in ticks:
		if state["fired"]:
			break
		await physics_ticks(runner, 1)
	if is_instance_valid(emitted.get_object()) and emitted.is_connected(on_emitted):
		emitted.disconnect(on_emitted)
	return state["fired"]


## Waits until [param emitted] fires or [param seconds] of real time pass,
## and returns whether it fired. Keeps counting while the game is paused,
## unlike gdUnit's own waits, which stall then.
func wait_for_signal(emitted: Signal, seconds: float = 2.0) -> bool:
	# A Dictionary, because a lambda gets a copy of a plain bool.
	var state: Dictionary[String, bool] = {"fired": false}
	var on_emitted: Callable = func(..._args: Array) -> void:
		state["fired"] = true
	emitted.connect(on_emitted)
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not state["fired"] and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	# The emitter may have freed itself after emitting (a customer leaving).
	if is_instance_valid(emitted.get_object()) and emitted.is_connected(on_emitted):
		emitted.disconnect(on_emitted)
	return state["fired"]


## Runs [param work] (which may [code]await[/code]) and returns whether it
## finished within [param seconds] of real time, so a test fails rather than
## hangs if it never does. Keeps counting while the game is paused.
func finishes_within(work: Callable, seconds: float = 2.0) -> bool:
	var state: Dictionary[String, bool] = {"done": false}
	var run: Callable = func() -> void:
		await work.call()
		state["done"] = true
	run.call()
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not state["done"] and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return state["done"]


## Waits until every navigation region in the running scene is on its map,
## so paths can be found, and returns whether that happened. Maps update in
## the background: a new region first joins the map empty, and its floor
## arrives a tick or two later.
##
## It waits at least [param max_ticks] physics ticks and at least
## [param seconds] of real time before giving up. The map is built on another
## thread, and with --fixed-fps the ticks alone can all pass in a few
## milliseconds, before that thread has had its turn on a busy machine.
func wait_for_navigation(runner: GdUnitSceneRunner, max_ticks: int = 60,
		seconds: float = 3.0) -> bool:
	var regions: Array[NavigationRegion2D] = []
	for node: Node in runner.scene().find_children("*", "NavigationRegion2D", true, false):
		regions.append(node as NavigationRegion2D)
	var tree: SceneTree = runner.scene().get_tree()
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	var ticks: int = 0
	while ticks < max_ticks or Time.get_ticks_msec() < deadline:
		if _regions_are_on_their_maps(regions):
			return true
		await tree.physics_frame
		ticks += 1
	return _regions_are_on_their_maps(regions)


## Holds [param action] for [param ticks] physics ticks, then releases it and
## waits two more ticks so the player has stopped.
func walk(runner: GdUnitSceneRunner, action: String, ticks: int) -> void:
	runner.simulate_action_press(action)
	await physics_ticks(runner, ticks)
	runner.simulate_action_release(action)
	await physics_ticks(runner, 2)


## Walks the 3D [param player] towards [param target] the way a hand on the
## stick would: it pushes the move actions each physics tick, aimed by the
## camera's yaw, so the real collision and floor rules apply. Returns whether
## it got within [param reach] metres (across the ground) in [param max_ticks].
func walk_to_3d(runner: GdUnitSceneRunner, player: Player3D, target: Vector3,
		max_ticks: int = 240, reach: float = 1.0) -> bool:
	var rig: CameraRig = player.get_node(^"CameraRig") as CameraRig
	var arrived: bool = false
	for i: int in max_ticks:
		var flat: Vector3 = target - player.global_position
		flat.y = 0.0
		if flat.length() <= reach:
			arrived = true
			break
		var stick: Vector3 = flat.normalized().rotated(Vector3.UP, -rig.view_yaw)
		Input.action_press("move_right", maxf(stick.x, 0.0))
		Input.action_press("move_left", maxf(-stick.x, 0.0))
		Input.action_press("move_down", maxf(stick.z, 0.0))
		Input.action_press("move_up", maxf(-stick.z, 0.0))
		await physics_ticks(runner, 1)
	for action: String in ["move_right", "move_left", "move_down", "move_up"]:
		Input.action_release(action)
	await physics_ticks(runner, 2)
	return arrived


## Presses and releases [param action] once, then waits two physics ticks so
## the scene has handled it.
func press(runner: GdUnitSceneRunner, action: String) -> void:
	runner.simulate_action_pressed(action)
	await physics_ticks(runner, 2)


## Taps the controller's View button, or holds it past [constant ViewButton.HOLD_SECONDS].
## It goes in at the window, which is where [ViewButton] listens.
func view_button(held: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_BACK
		event.pressed = pressed
		get_tree().root.window_input.emit(event)
		for i: int in 40 if held and pressed else 3:
			await get_tree().physics_frame
	for i: int in 3:
		await get_tree().process_frame


## Brings [param person] in through the restaurant's door to [param table]'s
## seat, ordering [param order] priced from [param menu], and waits until they
## sit down. Needs the main scene with its navigation ready.
func seat_customer(runner: GdUnitSceneRunner, table: Table, person: Person, order: Item,
		menu: Menu, eat_seconds: float = Customer.EAT_SECONDS) -> Customer:
	var door: Marker2D = runner.find_child("Door") as Marker2D
	var seat: Marker2D = table.get_node("Seat") as Marker2D
	var scene: PackedScene = load("res://scenes/customer.tscn") as PackedScene
	var customer: Customer = scene.instantiate() as Customer
	customer.menu = menu
	customer.eat_seconds = eat_seconds
	customer.setup(person, order, seat.global_position, door.global_position)
	customer.position = door.global_position
	table.seat(customer)
	runner.scene().add_child(customer)
	await wait_for_signal(customer.seated, 6.0)
	return customer


## Finds the node named "Player" in the running scene and moves it to [param pos].
func place_player(runner: GdUnitSceneRunner, pos: Vector2) -> Player:
	var player: Player = runner.find_child("Player") as Player
	player.position = pos
	return player


## Finds the 3D player (the node named "Player") in the running scene, stops
## it, and puts it at [param pos] in world space.
func place_player_3d(runner: GdUnitSceneRunner, pos: Vector3) -> Player3D:
	var player: Player3D = runner.find_child("Player") as Player3D
	player.global_position = pos
	player.velocity = Vector3.ZERO
	# A jump, not a move: draw it there at once rather than gliding over.
	player.reset_physics_interpolation()
	return player


## A 3D player standing at the origin on a big flat floor, in a small world
## that's freed after the test. Hand the world (its parent) to scene_runner.
func new_player_3d_on_floor() -> Player3D:
	var world: Node3D = Node3D.new()
	auto_free(world)
	world.add_child(static_box(Vector3(40, 1, 40), Vector3(0, -0.5, 0)))
	var scene: PackedScene = load("res://scenes/prototype/player.tscn") as PackedScene
	var player: Player3D = scene.instantiate() as Player3D
	world.add_child(player)
	return player


## Puts a fishing rod on [param ship]'s starboard rail, where it stood before
## it came off the deck (#207), and returns it. Fishing is kept for later.
func add_rod(ship: Ship) -> FishingSpot:
	var rod: FishingSpot = (load("res://scenes/prototype/props/fishing_spot.tscn") \
			as PackedScene).instantiate() as FishingSpot
	rod.position = Vector3(5.62, 5.3, 4.3)
	ship.get_node("Visuals/UpperDeck/Dressing").add_child(rod)
	return rod


## A moored ship at the origin facing -Z (so ship space is world space here),
## with the 3D player at [param pos], in a world that's freed after the test.
## Returns [ship, player]. Hand the ship's parent to scene_runner to start it;
## call [method Ship.set_sail] to sail 200 m straight ahead.
func new_moored_ship_with_player(pos: Vector3) -> Array[Node3D]:
	var world: Node3D = Node3D.new()
	auto_free(world)
	var route: Path3D = Path3D.new()
	route.curve = Curve3D.new()
	route.curve.add_point(Vector3.ZERO)
	route.curve.add_point(Vector3(0, 0, -200))
	world.add_child(route)
	var ship_scene: PackedScene = load("res://scenes/prototype/ship.tscn") as PackedScene
	var ship: Ship = ship_scene.instantiate() as Ship
	ship.route = route
	ship.sail_on_ready = false
	world.add_child(ship)
	var player_scene: PackedScene = load("res://scenes/prototype/player.tscn") as PackedScene
	var player: Player3D = player_scene.instantiate() as Player3D
	player.position = pos
	# The walks through the ship are timed in ticks at this pace, so they test
	# the ship's walkways, not how fast you jog.
	player.speed = ROUTE_SPEED
	world.add_child(player)
	return [ship, player]


## [param player]'s lantern, told to follow at their shoulder rather than
## stay at his home on the ship, for tests of how he follows and what he
## says when he's beside you.
func lantern_at_shoulder(player: Node3D) -> LanternSpirit:
	var spirit: LanternSpirit = player.get_node("LanternSpirit") as LanternSpirit
	spirit.leave_home()
	return spirit


## A [Crab] at [param pos] in [param player]'s world, so it's freed with
## it. Add it before the scene runs.
func new_crab(player: Player3D, pos: Vector3) -> Crab:
	var scene: PackedScene = load("res://scenes/prototype/creatures/crab.tscn") as PackedScene
	var crab: Crab = scene.instantiate() as Crab
	crab.position = pos
	player.get_parent().add_child(crab)
	return crab


## Keeps [param player] where they stand when a blow lands, instead of being
## thrown back, so a crab in front stays within knife reach: for tests about
## striking, not about being knocked back.
func stand_firm(player: Player3D) -> void:
	duellist_of(player).knockback_speed = 0.0


## [param player]'s [Duellist]: their hearts, knife strike and pan parry.
func duellist_of(player: Player3D) -> Duellist:
	return player.get_node("Duellist") as Duellist


## Waits for the game over screen after a lost fight in a scene with a HUD, and
## picks its first choice: with no voyage being played, to try the fight again.
func try_again(runner: GdUnitSceneRunner) -> void:
	var over: GameOver = GameOver.find(get_tree())
	assert_object(over).is_not_null()
	if over == null:
		return
	over.guard_seconds = 0.0
	over.lift_seconds = 0.05
	await over.asked
	over.carry_on()
	await physics_ticks(runner, 2)


## Taps the knife and waits until the cut lands (a moment into its swing),
## for up to 30 physics ticks. Returns whether a cut started.
func strike_and_land(runner: GdUnitSceneRunner, player: Player3D) -> bool:
	var duellist: Duellist = duellist_of(player)
	var landed: Array[bool] = [false]
	var on_struck: Callable = func(_hit: bool) -> void: landed[0] = true
	duellist.struck.connect(on_struck)
	var started: bool = duellist.strike()
	for tick: int in 30:
		if landed[0] or not started:
			break
		await physics_ticks(runner, 1)
	duellist.struck.disconnect(on_struck)
	return started


## Holds [param action] down and waits two physics ticks, without letting go
## (for buttons that are held, like lock-on). Let go with [method release].
func hold(runner: GdUnitSceneRunner, action: String) -> void:
	runner.simulate_action_press(action)
	await physics_ticks(runner, 2)


## Lets go of [param action] and waits two physics ticks.
func release(runner: GdUnitSceneRunner, action: String) -> void:
	runner.simulate_action_release(action)
	await physics_ticks(runner, 2)


## The first line of each of the lantern's remarks for [param moment] (in
## data/dialogue/moments.dlg): one of these is what he's saying just after
## that moment.
func moment_lines(moment: StringName) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for remark: Remark in DialogueLibrary.remarks(LanternSpirit.MOMENTS):
		if remark.moment != moment:
			continue
		for step: DialogueStep in Remark.steps_of(remark.tree, remark.section):
			if step.kind == DialogueStep.Kind.LINE:
				lines.append(step.text)
				break
	return lines


## A [Conversation] added to [param player]'s world, so it's freed with it.
## Add it before the scene runs.
func new_conversation(player: Player3D) -> Conversation:
	var conversation: Conversation = Conversation.new()
	conversation.name = "Conversation"
	player.get_parent().add_child(conversation)
	return conversation


## Reads [param script] (written as a .dlg file is) and plays it as a
## cutscene for [param player] from [param section], failing the test if the
## script has mistakes or doesn't start.
func play_cutscene(conversation: Conversation, player: Player3D, script: String,
		section: StringName = DialogueTree.START) -> void:
	var tree: DialogueTree = DialogueScript.parse(script, &"test")
	assert_array(tree.errors).is_empty()
	assert_bool(conversation.play_tree(tree, player, section)).is_true()


## A [Marker3D] called [param marker_name] in [param group], added to
## [param world] at [param at]: a shot for the camera or a mark to stand on.
func new_marker(world: Node, group: StringName, marker_name: String,
		at: Transform3D) -> Marker3D:
	var marker: Marker3D = Marker3D.new()
	marker.name = marker_name
	marker.transform = at
	marker.add_to_group(group)
	world.add_child(marker)
	return marker


## A [Hud3D] for [param player], added to the player's world, so it's freed
## with it. Add it before the scene runs.
func new_hud_3d(player: Player3D) -> Hud3D:
	var hud: Hud3D = (load("res://ui/hud_3d.tscn") as PackedScene).instantiate() as Hud3D
	hud.player = player
	player.get_parent().add_child(hud)
	return hud


## A [CameraZone] filling a box of [param size] centred at [param pos], with
## its fixed shot at [param shot] (in the zone's own space). Add it to the
## test world before the scene runs.
func new_camera_zone(size: Vector3, pos: Vector3, shot: Transform3D) -> CameraZone:
	var zone: CameraZone = CameraZone.new()
	zone.position = pos
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	zone.add_child(shape)
	var marker: Marker3D = Marker3D.new()
	marker.name = "Shot"
	marker.transform = shot
	zone.add_child(marker)
	return zone


## A solid, unmoving box of [param size] centred at [param pos], for test worlds.
func static_box(size: Vector3, pos: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.position = pos
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body


# Whether each region's floor is on its map: the map's nearest polygon to one
# of the region's own vertices belongs to the region.
func _regions_are_on_their_maps(regions: Array[NavigationRegion2D]) -> bool:
	for region: NavigationRegion2D in regions:
		var vertices: PackedVector2Array = region.navigation_polygon.get_vertices()
		if vertices.is_empty():
			return false
		var point: Vector2 = region.to_global(vertices[0])
		var map: RID = region.get_navigation_map()
		# Querying a map that has never updated is an error.
		if NavigationServer2D.map_get_iteration_id(map) == 0:
			return false
		if NavigationServer2D.map_get_closest_point_owner(map, point) != region.get_rid():
			return false
	return true


## Talks to [param crewmate] through [param conversation] to the end,
## picking the last reply (usually goodnight) whenever there's a choice.
## Returns whether the conversation ended.
func talk_through(runner: GdUnitSceneRunner, conversation: Conversation, crewmate: Crewmate,
		player: Player3D) -> bool:
	var offered: Array[bool] = [false]
	var on_offered: Callable = func() -> void: offered[0] = true
	conversation.choices_offered.connect(on_offered)
	assert_bool(crewmate.start_talking(player)).is_true()
	for i: int in 400:
		if not conversation.is_active():
			break
		if offered[0]:
			offered[0] = false
			# The last reply: round from the first, backwards.
			conversation.move_choice(-1 - conversation.selected_choice())
		conversation.press()
		await physics_ticks(runner, 2)
	conversation.choices_offered.disconnect(on_offered)
	return not conversation.is_active()


## A small Terrain3D for tests that need ground but not the home island: flat
## at [param height], covering [param regions] (in region units, each 128 m at
## the home island's half-metre spacing; the default is x from -128 to 128 and
## z from -128 to 256, enough for the home island), in the
## [code]ground[/code] group so [GroundSnap] finds it. [param shape] may
## reshape the heights: it gets the world x, z of each vertex and returns the
## height. Added to the suite (so freed with it). (#330)
func new_test_terrain(height: float = 0.0, shape: Callable = Callable(),
		regions: Rect2i = Rect2i(-1, -1, 2, 3)) -> Terrain3D:
	var terrain: Terrain3D = auto_free(Terrain3D.new())
	terrain.vertex_spacing = 0.5
	terrain.add_to_group(GroundSnap.GROUND_GROUP)
	add_child(terrain)
	var size: int = terrain.region_size
	for rx: int in range(regions.position.x, regions.end.x):
		for rz: int in range(regions.position.y, regions.end.y):
			var region: Terrain3DRegion = terrain.data.add_region_blank(Vector2i(rx, rz), false)
			var map: Image = region.get_height_map()
			if shape.is_valid():
				for px: int in size:
					for pz: int in size:
						var x: float = (float(rx * size + px)) * 0.5
						var z: float = (float(rz * size + pz)) * 0.5
						var h: float = shape.call(x, z)
						map.set_pixel(px, pz, Color(h, 0.0, 0.0, 1.0))
			else:
				map.fill(Color(height, 0.0, 0.0, 1.0))
	terrain.data.update_maps(Terrain3DRegion.TYPE_HEIGHT, true, false)
	return terrain


## Puts a plate in every free slot of [param toolbar]: plates never stack, so this fills it.
func fill_toolbar(toolbar: Toolbar) -> void:
	while not toolbar.is_full():
		toolbar.add(ItemInstance.new(preload("res://data/items/plate.tres")))


## Fights the Chainkeeper with the knife alone: gets out of the way of each attack as it is
## committed, and closes in on the openings. Returns whether he was beaten.
func fight_chainkeeper(runner: GdUnitSceneRunner, player: Player3D, keeper: Chainkeeper) -> bool:
	var fighter: Duellist = player.get_node(^"Duellist") as Duellist
	var last: StringName
	var evaded: bool = false
	var dodge_at: Dictionary[StringName, float] = {
		&"sweep": 0.91, &"punch": 0.46, &"backhand": 0.39, &"drag": 0.77,
		&"smash": 1.31, &"charge": 0.23, &"spin": 0.28, &"shove": 0.31, &"cast": 0.33,
		&"stomp": 0.53, &"belly_slam": 1.19, &"knee": 0.23,
	}
	# Budget the same number of exchanges per point of armour as the fight grows.
	for beat: int in 6 * Chainkeeper.HEALTH:
		if keeper.life == 0:
			break
		if last != keeper.phase:
			last = keeper.phase
			evaded = false
		var target: Vector3 = keeper.global_position
		var gap: float = player.global_position.distance_to(target)
		player.face_towards(target)
		if dodge_at.has(last) and not evaded and keeper.elapsed >= dodge_at[last]:
			var away: Vector3 = Duellist.flat_direction(target, player.global_position)
			if last in [&"spin", &"stomp", &"belly_slam"]:
				evaded = player.dodge(preload("res://data/combat/backflip.tres"), away)
			else:
				var side: Vector3 = away.cross(Vector3.UP)
				if side.dot(keeper.anchor + keeper.retry_offset - player.global_position) < 0.0:
					side = -side
				if last in [&"cast", &"smash", &"punch", &"shove", &"knee"]:
					side = (side - away * 0.72).normalized()
				evaded = player.dodge(preload("res://data/combat/sidehop.tres"), side)
		# At a sliver of life even a glancing cut can finish the fight.
		var press: bool = keeper.takes_full_damage() or keeper.life <= Chainkeeper.HEALTH / 20
		if press or last in [&"idle", &"rage", &"recovery", &"pursue"]:
			if gap > 1.7:
				await walk_to_3d(runner, player, target, 8, 1.45)
			elif press:
				fighter.strike()
		await physics_ticks(runner, 4)
	if keeper.life > 0:
		fail("Could not beat the keeper, life %s, phase %s, player %s" % [
				keeper.life, keeper.phase, player.global_position])
		return false
	return true
