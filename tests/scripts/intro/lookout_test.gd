extends GameTestSuite
## Cancelling, steadying and ignoring the race must all leave a way forward.

const Quay = preload("res://scripts/intro/quay_gathering.gd")
const LampErrand = preload("res://scripts/intro/lamp_errand.gd")
const Ambush = preload("res://scripts/intro/woodland_ambush.gd")
const Notes = preload("res://scripts/reading/voyage_notes.gd")

var _saved: Dictionary
var _pockets: Dictionary


func before_test() -> void:
	_saved = Game.dialogue.to_dict()
	_pockets = Game.pockets.to_dict()
	Game.pockets.reset()
	Game.dialogue.reset()


func after_test() -> void:
	Game.pockets.restore(_pockets)
	Game.dialogue.restore(_saved)


func test_steadying_the_glass_unlocks_nell_before_the_twin_arrives() -> void:
	await _play_lookout(false)


func test_shared_journal_leads_through_the_wood_before_nells_letter() -> void:
	await _play_lookout(true)


func test_with_a_lamp_already_you_go_to_the_gate_together() -> void:
	await _play_lookout(true, true)


func test_skipping_during_the_time_cut_cannot_restart_dialogue() -> void:
	await _play_address(true)


# The flag you carry down is never waved here, and the Returners still tie up.
func test_bedtime_waits_for_the_family_conversation() -> void:
	await _play_address(false)


func _start_island(world: HomeWaters, body: PlayerLook.Body) -> GdUnitSceneRunner:
	OpeningFlow.default_beats()[0].prepare.call(world)
	world.walk.view_talk = HomeWalk.VIEW_TALK
	world.walk.hand_over_seconds = 0.1
	world.walk.hold_seconds = 0.0
	world.title.settle_seconds = 0.05
	world.title.pullback_seconds = 0.1
	world.title.lettering_fade = 0.05
	var runner: GdUnitSceneRunner = scene_runner(world)
	hold_islanders_still(world)
	world.title.press()
	world.title.choice.choose(body)
	await physics_ticks(runner, 45)
	world.walk.conversation.stop()
	await physics_ticks(runner, 45)
	return runner


func _play_address(skip: bool) -> void:
	var world: HomeWaters = OpeningFlow.default_beats()[0].scene.instantiate() as HomeWaters
	auto_free(world)
	var runner: GdUnitSceneRunner = await _start_island(world, PlayerLook.Body.BOY)
	Game.dialogue.set_flag(&"home_journal_shared")
	Game.dialogue.set_flag(&"home_journal")
	_open_the_lookout_errand()
	Game.pockets.restore({"wood_unlocked": true})
	for flag: StringName in [&"find_hideout_spyglass", &"home_wood_trip", &"home_wood_entered",
			&"home_stumpback_defeated", &"home_briar_cleared"]:
		Game.dialogue.set_flag(flag)
	var player: Player3D = world.walk.player
	var hut: Node3D = world.get_node(^"ShrineWood/Hideout") as Node3D
	place_player_3d(runner, hut.to_global(Vector3(1.0, 0.08, 2.28)))
	Game.dialogue.restore(Game.dialogue.to_dict())
	await physics_ticks(runner, 55)
	var cloth: Find = hut.get_node(^"Shelter/OurFlag") as Find
	var pickup: Interactable3D = cloth.get_node(^"Reach") as Interactable3D
	pickup.interact(player)
	var talk: Conversation = world.walk.conversation
	var ambush: Ambush = world.get_node(^"Islanders/Lookout/Ambush") as Ambush
	var heard_family: bool = false
	var skipped: bool = false
	var restored: bool = false
	var flew: bool = false
	var turned_back: bool = false
	for tick: int in 2200:
		await physics_ticks(runner, 1)
		if Game.dialogue.is_set(&"home_bedtime"):
			break
		# Gone once the launch is in, so it's only asked for while it's there.
		if is_instance_valid(ambush.get(&"_wave")):
			flew = true
			# Waved in one of these walks, never touched in the other.
			if skip:
				var flag: Node = ambush.get(&"_wave")
				flag.call(&"wave")
		elif flew and not turned_back:
			# In, and you turn from the launch to Vale.
			var ahead: Vector3 = -(player.get_node(^"Model") as Node3D).global_basis.z
			var to_vale: Vector3 = Quay.FRONT - player.global_position
			assert_float(ahead.slide(Vector3.UP).normalized().dot(
					to_vale.slide(Vector3.UP).normalized())).is_greater(0.7)
			turned_back = true
		if talk.is_active() and talk.section() == &"crossing_on":
			if skip and not restored:
				Game.dialogue.restore(Game.dialogue.to_dict())
				await physics_ticks(runner, 5)
				assert_bool(talk.is_active()).is_true()
				restored = true
			elif skip:
				# Wait until Vale has stopped and the curtain still covers the quay.
				for frame: int in 300:
					if not talk.is_active():
						break
					await physics_ticks(runner, 1)
				assert_bool(talk.is_active()).is_false()
				assert_bool(player.controls_enabled).is_false()
				var pause: PauseScreen = PauseScreen.find(world)
				pause.open(PauseScreen.Page.SHIP)
				assert_bool(pause.is_open()).is_true()
				pause.close()
				_press(ambush, &"skip_cutscene")
				skipped = true
				break
			continue
		if talk.is_active() and talk.shown_speaker() == &"nell" and talk.section() == &"mainland":
			heard_family = true
			assert_bool(player.controls_enabled).is_false()
		if talk.is_waiting_for_player():
			talk.press()
	assert_bool(flew).is_true()
	if skip:
		assert_bool(skipped).is_true()
	else:
		assert_bool(heard_family).is_true()
	if skip:
		await physics_ticks(runner, 340)
	assert_bool(talk.is_active()).is_false()
	assert_bool(player.controls_enabled).is_true()
	assert_bool(Game.dialogue.is_set(&"home_unread_answer")).is_true()
	assert_bool(Game.quests.is_active(&"home_bedtime")).is_true()
	var nell: Crewmate = world.get_node(^"Islanders/Neighbours/Nell") as Crewmate
	assert_bool(nell.is_present()).is_true()
	assert_bool(nell.start_talking(player)).is_true()
	assert_object(talk.partner).is_same(nell)
	talk.stop()
	var shop: ShopCounter = world.get_node(^"GeneralStore/Counter3D") as ShopCounter
	Game.dialogue.set_flag(Shop.met_flag(shop.shop.id))
	assert_bool(shop.visit(player)).is_true()
	assert_object(talk.partner).is_same(shop.keeper)
	talk.stop()
	assert_bool(shop.is_open()).is_true()
	shop.display.close()
	assert_bool(shop.visit(player)).is_true()
	assert_bool(shop.is_open()).is_true()
	shop.display.close()
	assert_bool(Game.quests.is_active(&"home_bedtime")).is_true()


func _play_lookout(shared: bool, has_lamp: bool = false) -> void:
	var world: HomeWaters = OpeningFlow.default_beats()[0].scene.instantiate() as HomeWaters
	auto_free(world)
	var villagers: Node = world.get_node(^"Islanders")
	var lookout: Node = villagers.get_node(^"Lookout")
	var runner: GdUnitSceneRunner = await _start_island(world, PlayerLook.Body.GIRL)
	if shared:
		Game.dialogue.set_flag(&"home_journal_shared")
		Game.dialogue.set_flag(&"home_journal")
		_open_the_lookout_errand()
		# Starting the quest used to write its journal spread; a voyage that has it
		# is what the rest of this walk reads.
		Notes.record(Game.dialogue, Notes.SAILS)
		lookout.call(&"_meet_at_lookout")
	var glass: Find = world.get_node(^"SummitLookout/Spyglass") as Find
	var twin: Crewmate = villagers.get_node(^"Twin") as Crewmate
	var walker: GroundWalker = twin.get_node(^"Walker") as GroundWalker
	var speed: float = walker.speed
	var start: Vector3 = twin.global_position
	var player: Player3D = world.walk.player
	var camera: Camera3D = world.get_viewport().get_camera_3d()
	var hud_was_visible: bool = world.walk.hud.visible
	# Before there's anything to see, it doesn't ask to be used.
	var reach: Interactable3D = glass.get_node(^"Reach") as Interactable3D
	assert_str(reach.interact_prompt(player)).is_empty()
	glass.use(player)
	assert_bool(player.controls_enabled).is_true()
	assert_bool(world.walk.hud.visible).is_equal(hud_was_visible)
	assert_bool(glass.is_found()).is_false()
	Game.dialogue.set_flag(&"home_island_map")
	_open_the_lookout_errand()
	glass.use(player)
	assert_bool(world.walk.hud.visible).is_false()
	assert_bool(player.controls_enabled).is_false()
	assert_bool(glass.is_found()).is_false()
	var lens: Camera3D = world.get_viewport().get_camera_3d()
	var wide: float = lens.fov
	var bearing: Vector3 = lens.global_basis.z
	_press(lookout, &"zoom_in")
	lookout.call(&"_process", 0.1)
	assert_float(lens.fov).is_less(wide)
	assert_bool(lens.global_basis.z.is_equal_approx(bearing)).is_true()
	assert_bool(glass.is_found()).is_false()
	_press(lookout, &"menu_back")
	assert_bool(world.walk.hud.visible).is_equal(hud_was_visible)
	assert_bool(player.controls_enabled).is_true()
	assert_bool(glass.is_found()).is_false()
	assert_object(world.get_viewport().get_camera_3d()).is_same(camera)
	if has_lamp:
		_buy_lamp(player)
	if shared:
		for i: int in Toolbar.SLOT_COUNT:
			if player.toolbar.is_full():
				break
			player.toolbar.add(ItemInstance.new(preload("res://data/items/crab.tres")))
	glass.use(player)
	lens = world.get_viewport().get_camera_3d()
	assert_float(lens.fov).is_equal(wide)
	_press(lookout, &"zoom_in")
	_press(lookout, &"interact")
	await physics_ticks(runner, 60)
	assert_bool(glass.is_found()).is_true()
	assert_bool(world.walk.hud.visible).is_equal(hud_was_visible)
	# Clem says who they are while the ship is still in the glass.
	var talk: Conversation = world.walk.conversation
	assert_bool(talk.is_active()).is_true()
	assert_str(String(talk.shown_speaker())).is_equal("twin")
	assert_object(world.get_viewport().get_camera_3d()).is_same(lens)
	for i: int in 200:
		if world.get_viewport().get_camera_3d() != lens:
			break
		if talk.is_waiting_for_player():
			talk.press()
		await physics_ticks(runner, 2)
	assert_object(world.get_viewport().get_camera_3d()).is_same(camera)
	assert_bool(talk.is_active()).is_true()
	assert_bool(player.controls_enabled).is_false()
	if has_lamp:
		await _hear_out(runner, world.walk.conversation)
		await _together(runner, world, twin, player)
		return
	world.walk.conversation.stop()
	await physics_ticks(runner, 5)
	assert_bool(player.controls_enabled).is_true()
	if shared:
		await _through_gate(runner, world, twin, player)
		return
	assert_bool(walker.is_walking).is_true()
	assert_float(twin.global_position.distance_to(start)).is_greater(40.0)
	assert_bool(Game.dialogue.is_set(&"home_notice")).is_false()
	walker.speed = 100.0
	await physics_ticks(runner, 130)
	assert_bool(walker.is_walking).is_false()
	assert_float(walker.speed).is_equal(speed)
	assert_float(twin.global_position.distance_to(start)).is_less(0.3)


func _together(runner: GdUnitSceneRunner, world: HomeWaters, twin: Crewmate,
		player: Player3D) -> void:
	assert_str(String(Game.quests.current_stage(&"home_wood").id)).is_equal("gate")
	var walker: GroundWalker = twin.get_node(^"Walker") as GroundWalker
	place_player_3d(runner, twin.global_position + Vector3(1.0, 0.3, 0.0))
	await physics_ticks(runner, 10)
	assert_bool(walker.is_walking).is_true()
	# Hang back and Clem waits, rather than going on alone.
	await physics_ticks(runner, 300)
	assert_bool(walker.is_walking).is_false()
	place_player_3d(runner, twin.global_position + Vector3(1.0, 0.3, 0.0))
	await physics_ticks(runner, 10)
	assert_bool(walker.is_walking).is_true()
	# Loaded on the way, Clem is at the gate and it opens the same.
	Game.dialogue.restore(Game.dialogue.to_dict())
	await physics_ticks(runner, 10)
	var gate: Node3D = world.get_node(^"ShrineWood/WoodGate") as Node3D
	assert_float(twin.global_position.distance_to(gate.global_position)).is_less(4.0)
	place_player_3d(runner, (gate.get_node(^"Approach") as Marker3D).global_position)
	await physics_ticks(runner, 10)
	(gate.get_node(^"Reach") as Interactable3D).interact(player)
	await _hear_out(runner, world.walk.conversation)
	await _gate_opens(runner)


func _buy_lamp(player: Player3D) -> void:
	var store: Shop = Shop.load_shop(&"general_store")
	Game.pockets.earn(store.row_for(&"lamp").price)
	var visit: ShopSession = ShopSession.new(store)
	visit.player = player
	assert_int(visit.buy(&"lamp")).is_equal(ShopSession.Result.BOUGHT)
	visit.close()


func _through_gate(runner: GdUnitSceneRunner, world: HomeWaters, twin: Crewmate,
		player: Player3D) -> void:
	var gate: Node3D = world.get_node(^"ShrineWood/WoodGate") as Node3D
	assert_bool(Game.quests.is_active(&"home_wood")).is_true()
	assert_str(String(Game.quests.current_stage(&"home_wood").id)).is_equal("lamp")
	assert_bool(Game.dialogue.is_set(&"home_unread_sails")).is_true()
	# Clem has gone on ahead, however far away you are fetching the lamp.
	var walker: GroundWalker = twin.get_node(^"Walker") as GroundWalker
	var store: ShopCounter = world.get_node(^"GeneralStore/Counter3D") as ShopCounter
	place_player_3d(runner, store.global_position)
	await physics_ticks(runner, 60)
	assert_float(twin.global_position.distance_to(player.global_position)).is_greater(7.0)
	assert_bool(walker.is_walking).is_true()
	Game.dialogue.set_flag(Shop.met_flag(store.shop.id))
	var talk: Conversation = world.walk.conversation
	# Jo says her piece before the counter opens (#862). Leave without it for now.
	assert_bool(store.visit(player)).is_true()
	assert_bool(talk.is_active()).is_true()
	assert_bool(store.is_open()).is_false()
	talk.stop()
	assert_bool(LampErrand.has_lamp(Game.dialogue)).is_false()
	walker.speed = 30.0
	await physics_ticks(runner, 320)
	assert_float(twin.global_position.distance_to(gate.global_position)).is_less(4.0)
	assert_float(gate.to_local(twin.global_position).z).is_less(0.0)
	Game.dialogue.restore(Game.dialogue.to_dict())
	await physics_ticks(runner, 5)
	assert_float(twin.global_position.distance_to(gate.global_position)).is_less(4.0)
	var approach: Marker3D = gate.get_node(^"Approach") as Marker3D
	place_player_3d(runner, approach.global_position)
	await physics_ticks(runner, 10)
	var reach: Interactable3D = gate.get_node(^"Reach") as Interactable3D
	# Without a lamp Clem says so, and the gate stays shut.
	reach.interact(player)
	assert_bool(talk.is_active()).is_true()
	await _hear_out(runner, talk)
	assert_bool(Game.pockets.wood_unlocked()).is_false()
	# Bought with your hands full it goes on your belt; short, Jo takes what you have.
	assert_bool(player.toolbar.is_full()).is_true()
	var without: Dictionary = Game.dialogue.to_dict()
	var coins: int = Game.pockets.coins
	assert_bool(store.visit(player)).is_true()
	await _hear_out(runner, talk)
	await physics_ticks(runner, 4)
	assert_bool(store.is_open()).is_true()
	var buying: ShopSession = ShopSession.new(store.shop)
	buying.player = player
	assert_int(buying.buy(&"lamp")).is_equal(ShopSession.Result.BOUGHT)
	buying.close()
	store.display.close()
	await physics_ticks(runner, 4)
	assert_bool(LampErrand.has_lamp(Game.dialogue)).is_true()
	assert_int(Game.pockets.coins).is_equal(maxi(0, coins - store.shop.row_for(&"lamp").price))
	# Loading a voyage from before you had it, Clem doesn't light one you haven't got.
	var given: Dictionary = Game.dialogue.to_dict()
	Game.dialogue.restore(without)
	await physics_ticks(runner, 5)
	twin.start_talking(player)
	await _hear_out(runner, talk)
	assert_bool(Game.dialogue.is_set(LampErrand.LIT)).is_false()
	assert_bool(Game.pockets.wood_unlocked()).is_false()
	Game.dialogue.restore(given)
	await physics_ticks(runner, 5)
	assert_str(String(Game.quests.current_stage(&"home_wood").id)).is_equal("gate")
	Game.dialogue.restore(Game.dialogue.to_dict())
	await physics_ticks(runner, 5)
	# Loading in the middle of showing it leaves the gate shut, to try again.
	reach.interact(player)
	assert_bool(talk.is_active()).is_true()
	talk.stop()
	assert_bool(Game.pockets.wood_unlocked()).is_false()
	# Going up to Clem does the same as going up to the gate.
	twin.start_talking(player)
	await _hear_out(runner, talk)
	assert_bool(Game.dialogue.is_set(LampErrand.LIT)).is_true()
	await _gate_opens(runner)
	await physics_ticks(runner, 220)
	assert_float(gate.to_local(twin.global_position).z).is_greater(0.0)
	assert_bool(Game.quests.is_done(&"home_wood")).is_false()
	place_player_3d(runner, gate.to_global(Vector3(1.0, 0.3, 1.0)))
	await physics_ticks(runner, 8)
	assert_bool(Game.quests.is_done(&"home_wood")).is_true()
	assert_bool(Game.quests.is_active(&"home_sail")).is_true()

	var seed: Driftseed = world.get_node(^"ShrineWood").find_children(
			"*", "Driftseed", true, false)[0] as Driftseed
	var conversation: Conversation = world.walk.conversation
	seed.startled.emit()
	assert_bool(conversation.is_active()).is_false()
	assert_bool(player.controls_enabled).is_true()
	assert_bool(twin.head.is_busy()).is_true()
	assert_bool(Game.dialogue.is_set(&"home_driftseeds")).is_true()
	Game.dialogue.restore(Game.dialogue.to_dict())
	await physics_ticks(runner, 5)
	twin.head.hush()
	seed.startled.emit()
	assert_bool(twin.head.is_busy()).is_false()
	await _first_duel(runner, world, player)


func _first_duel(runner: GdUnitSceneRunner, world: HomeWaters, player: Player3D) -> void:
	var flag: Find = world.get_node(^"ShrineWood/Hideout/Shelter/OurFlag") as Find
	var pickup: Interactable3D = flag.get_node(^"Reach") as Interactable3D
	pickup.interact(player)
	assert_bool(flag.is_found()).is_false()
	var ambush: Node = world.get_node(^"Islanders/Lookout/Ambush")
	var centre: Vector3 = ambush.get(&"centre")
	var fighter: Duellist = player.get_node(^"Duellist") as Duellist
	var lock: LockOn = player.get_node(^"LockOn") as LockOn
	var detector: InteractionDetector3D = player.get_node(^"InteractionDetector") as InteractionDetector3D
	var clem: Crewmate = world.get_node(^"Islanders/Twin") as Crewmate
	clem.head.say("A passing remark")
	clem.head.say("A queued remark")
	place_player_3d(runner, centre + Vector3(0, 0.3, -2))
	await physics_ticks(runner, 45)
	assert_bool(clem.head.is_busy()).is_false()
	assert_bool(clem.head.bubble.is_drawing()).is_false()
	for i: int in 660:
		if world.walk.conversation.is_active():
			break
		await physics_ticks(runner, 1)
	assert_bool(world.walk.conversation.is_active()).is_true()
	assert_bool(player.controls_enabled).is_false()
	_press(ambush, &"skip_cutscene")
	await physics_ticks(runner, 4)
	assert_bool(world.walk.conversation.is_active()).is_false()
	assert_object(fighter.woodland_opponent).is_not_null()
	Game.dialogue.restore(Game.dialogue.to_dict())
	assert_object(fighter.woodland_opponent).is_null()
	await physics_ticks(runner, 24)
	_press(ambush, &"skip_cutscene")
	await physics_ticks(runner, 4)
	var enemy: Stumpback = fighter.woodland_opponent
	assert_object(enemy).is_not_null()
	if enemy == null:
		return
	assert_bool(player.controls_enabled).is_true()
	assert_bool(detector.duelling).is_true()
	assert_bool(player.toolbar.is_full()).is_true()
	assert_bool(fighter.is_knife_out()).is_true()
	lock.press()
	assert_object(lock.target).is_same(enemy)
	assert_bool(enemy.cut(1000)).is_false()
	var combat_paid: int = Game.crafts.times_paid(Crafts.COMBAT, Ambush.XP_SOURCE)
	fighter.receive_hit(fighter.hearts.max_halves, enemy.global_position)
	await try_again(runner)
	# A lost attempt pays no Combat XP (#743).
	assert_int(Game.crafts.times_paid(Crafts.COMBAT, Ambush.XP_SOURCE)).is_equal(combat_paid)
	assert_bool(player.toolbar.is_full()).is_true()
	# Losing costs neither the lamp nor the way in.
	assert_bool(LampErrand.has_lamp(Game.dialogue)).is_true()
	assert_bool(Game.dialogue.is_set(LampErrand.LIT)).is_true()
	assert_bool(Game.pockets.wood_unlocked()).is_true()
	# Everyone's back on their marks for another go.
	assert_bool(player.controls_enabled).is_true()
	assert_bool(player.is_stumbling()).is_false()
	assert_int(enemy.life).is_equal(enemy.whole())
	# Locked on when you fell, so still locked on for the next try.
	assert_object(lock.target).is_same(enemy)
	assert_bool(Game.dialogue.is_set(&"home_page_briar")).is_false()
	var dodge: Dodge = player.get_node(^"Dodge") as Dodge
	# Start side-on. The first step must turn partway without sliding sideways.
	enemy.rotation.y += PI * 0.5
	var sideways: float = enemy.rotation.y
	var planted: Vector3 = enemy.global_position
	for i: int in 180:
		await physics_ticks(runner, 1)
		if not is_equal_approx(sideways, enemy.rotation.y):
			break
	var turned: float = absf(angle_difference(sideways, enemy.rotation.y))
	assert_float(turned).is_greater(0.0)
	assert_float(turned).is_less(PI * 0.5)
	assert_vector(enemy.global_position).is_equal_approx(planted, Vector3.ONE * 0.001)
	await _evade(runner, enemy, dodge)
	assert_int(enemy.phase).is_equal(Stumpback.Phase.STUCK)
	var bearing: Vector3 = Duellist.flat_direction(enemy.global_position, player.global_position)
	assert_float(enemy.global_basis.z.dot(bearing)).is_less(0.95)
	assert_int(fighter.hearts.halves).is_equal(fighter.hearts.max_halves)
	place_player_3d(runner, enemy.global_position + Vector3(0, 0.15, -1.4))
	player.face_towards(enemy.global_position)
	var before: int = enemy.life
	var use: InputEventAction = InputEventAction.new()
	use.action = &"use_tool"
	use.pressed = true
	detector.call(&"_unhandled_input", use)
	use.pressed = false
	fighter.call(&"_unhandled_input", use)
	await physics_ticks(runner, 18)
	assert_int(enemy.life).is_less(before)
	var combat_xp: int = Game.crafts.xp(Crafts.COMBAT)
	# An ordinary knife flurry must force another exchange before it can finish the fight.
	var light_cut: int = before - enemy.life
	_finish_opening(enemy, light_cut)
	var exchanges: int = 1
	while enemy.phase != Stumpback.Phase.FALL and exchanges < 10:
		exchanges += 1
		assert_int(enemy.phase).is_equal(Stumpback.Phase.RISE)
		assert_bool(enemy.cut(light_cut)).is_false()
		assert_object(lock.target).is_same(enemy)
		await _evade(runner, enemy, dodge)
		_finish_opening(enemy, light_cut)
	assert_int(exchanges).is_greater(2)
	assert_int(enemy.phase).is_equal(Stumpback.Phase.FALL)
	# The film that follows goes on from the recoil, instead of standing it up again.
	var eyes: Node3D = enemy.rig._eyes
	var thrown: Vector3 = eyes.position
	await physics_ticks(runner, 1)
	assert_vector(eyes.position).is_equal_approx(thrown, Vector3.ONE * 0.03)
	# Winning pays Combat once (#743).
	assert_int(Game.crafts.times_paid(Crafts.COMBAT, Ambush.XP_SOURCE)).is_equal(combat_paid + 1)
	assert_int(Game.crafts.xp(Crafts.COMBAT)).is_greater(combat_xp)
	assert_object(lock.target).is_null()
	assert_bool(detector.duelling).is_false()
	assert_bool(Game.dialogue.is_set(&"home_unread_briar")).is_false()
	_press(ambush, &"skip_cutscene")
	await physics_ticks(runner, 5)
	assert_bool(player.controls_enabled).is_true()
	assert_bool(Game.dialogue.is_set(&"home_stumpback_defeated")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_unread_briar")).is_false()
	Game.dialogue.restore(Game.dialogue.to_dict())
	await physics_ticks(runner, 12)
	assert_object(fighter.woodland_opponent).is_null()
	assert_bool(player.controls_enabled).is_true()
	assert_bool(Game.dialogue.is_set(&"home_briar_cleared")).is_false()
	var path: Path3D = world.get_node(^"ShrineWood/WayToTheShrine") as Path3D
	# Arrive long before Clem. She must still reach us without backtracking.
	var end: Vector3 = path.to_global(path.curve.get_point_position(path.curve.point_count - 1))
	place_player_3d(runner, end + Vector3.UP * 0.2)
	for i: int in 800:
		if world.walk.conversation.is_active():
			break
		await physics_ticks(runner, 1)
	assert_bool(world.walk.conversation.is_active()).is_true()
	assert_bool(Game.dialogue.is_set(&"home_unread_briar")).is_false()
	_press(ambush, &"skip_cutscene")
	await physics_ticks(runner, 5)
	assert_bool(Game.dialogue.is_set(&"home_unread_briar")).is_true()
	Game.dialogue.restore(Game.dialogue.to_dict())
	await physics_ticks(runner, 8)
	assert_bool(Game.dialogue.is_set(&"home_briar_cleared")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_unread_flag")).is_false()
	assert_bool(pickup.enabled).is_true()
	place_player_3d(runner, flag.global_position + Vector3(-0.95, 0.1, 0))
	await physics_ticks(runner, 35)
	player.face_towards(flag.global_position)
	await physics_ticks(runner, 5)
	assert_str(detector.interact_prompt()).is_equal(flag.prompt())
	pickup.interact(player)
	assert_bool(world.walk.conversation.is_active()).is_true()
	_press(ambush, &"skip_cutscene")
	await physics_ticks(runner, 5)
	var nell: Crewmate = world.get_node(^"Islanders/Neighbours/Nell") as Crewmate
	var vale: Crewmate = world.get_node(^"Islanders/Landing/Vale") as Crewmate
	var otis: Crewmate = world.get_node(^"Islanders/Neighbours/Otis") as Crewmate
	assert_bool(vale.is_present()).is_true()
	assert_bool(otis.directed).is_true()
	assert_float(player.global_position.distance_to(nell.global_position)).is_less(16.0)
	assert_bool(Game.pockets.has(flag.id)).is_true()
	assert_bool(player.toolbar.is_full()).is_true()
	assert_bool(Game.dialogue.is_set(&"home_unread_flag")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_unread_briar")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_notice")).is_false()
	Game.dialogue.restore(Game.dialogue.to_dict())
	await physics_ticks(runner, 5)
	Game.pockets.restore(Game.pockets.to_dict())
	assert_bool(Game.pockets.has(flag.id)).is_true()
	assert_bool(flag.taken_node.visible).is_false()
	assert_bool(pickup.enabled).is_false()
	assert_bool(otis.directed and vale.is_present()).is_true()
	assert_bool(Game.dialogue.is_set(&"home_unread_answer")).is_true()
	assert_bool(Game.dialogue.is_set(&"home_quay_heard")).is_true()
	assert_bool(Game.quests.is_active(&"home_bedtime")).is_true()
	# Nell's jetty conversation and Before they land are cut (#761).
	assert_bool(Game.dialogue.is_set(&"home_notice")).is_false()
	assert_bool(vale.is_present()).is_true()
	assert_object(fighter.woodland_opponent).is_null()
	assert_bool(player.controls_enabled).is_true()


# Its next attack, whichever it is, dodged when it warns you. Leaves it lying open.
func _evade(runner: GdUnitSceneRunner, enemy: Stumpback, dodge: Dodge) -> void:
	for i: int in 700:
		if enemy.lock_sign() == LockOn.Sign.DODGE and (enemy.phase != Stumpback.Phase.PAW):
			break
		await physics_ticks(runner, 1)
	assert_int(enemy.lock_sign()).is_equal(LockOn.Sign.DODGE)
	Input.action_press(&"move_right")
	var dodged: bool = dodge.try_dodge()
	Input.action_release(&"move_right")
	assert_bool(dodged).is_true()
	for i: int in 200:
		if enemy.is_open():
			break
		await physics_ticks(runner, 1)
	assert_bool(enemy.is_open()).is_true()


func _finish_opening(enemy: Stumpback, damage: int) -> void:
	if damage <= 0:
		return
	for i: int in enemy.life:
		if not enemy.cut(damage):
			break


func _hear_out(runner: GdUnitSceneRunner, talk: Conversation) -> void:
	for i: int in 400:
		if not talk.is_active():
			break
		if talk.is_waiting_for_player():
			talk.press()
		await physics_ticks(runner, 2)
	assert_bool(talk.is_active()).is_false()


# The lit lamp is looked at for a few seconds before the gate is unlocked (#995).
func _gate_opens(runner: GdUnitSceneRunner) -> void:
	for i: int in 600:
		if Game.pockets.wood_unlocked():
			break
		await physics_ticks(runner, 1)
	assert_bool(Game.pockets.wood_unlocked()).is_true()


## As Clem going ahead from the supper table does.
func _open_the_lookout_errand() -> void:
	Game.quests.start(&"home_sail")


func _press(lookout: Node, action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	lookout.call(&"_input", event)
