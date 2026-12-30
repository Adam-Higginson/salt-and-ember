extends Node3D
## Tom's net and the twins' pot, beside the path to the wreck. The herring in the
## shallows are real Shoal fish, so a missed throw or an early lunch is recoverable.

signal changed()
signal all_read
signal discovered()
signal drank()

const Joinery = preload("res://scripts/first_voyage/bay_joinery.gd")
const FIRE: PackedScene = preload("res://scenes/prototype/props/heather_fire.tscn")
const POT: PackedScene = preload("res://scenes/prototype/dressing/island_cooking_pot.tscn")
const STOCK: Reaction = preload("res://data/reactions/fish_stock.tres")
const Session = preload("res://scripts/cooking/cooking_session.gd")
const Recipes = preload("res://scripts/cooking/recipe_session.gd")
const Broth = preload("res://scripts/first_voyage/camp_broth.gd")
const Station = preload("res://scripts/first_voyage/fireside.gd")
const BUFF_SECONDS := 300.0
const BREATH_BONUS := 1.5
const REACH: float = 1.85

var fire: Node3D
var net_available: bool = true
var hot: bool = true
var net: Vector3
var fishing: Vector3
var pot: Vector3
var net_taken: bool = false
var caught: bool = false
var learned: bool = false
var simmering: bool = false
var cooked: bool = false
var eaten: bool = false
var discoveries: Array[StringName] = []
var pages: DayPages
var _eater: Eater
var _swimmer: ReefSwimmer
var seconds_left: float = 0.0
var _recovery: int = 0
var _discount: int = 0
var _player: Player3D
var _tool: NetFishing
var _shoal: Shoal
var _rack: Node3D
var _net_post: Node3D
var menu: Session.Setup
var meal: Session
var unread: Array[StringName] = []
var leftovers: Dictionary = {}
var station: Station
var _tripod: Node3D
var _logs: Node3D
var _chime := AudioStreamPlayer3D.new()


func setup(world: Node3D, hero: Player3D) -> void:
	_player = hero
	_eater = hero.get_node(^"Eater") as Eater
	_eater.swallowed.connect(_eat)
	_swimmer = (world as ReefWaters).swimmer
	# ReefWaters gives each swimmer its own copy. Keep the shorter dive in the bay.
	_swimmer.feel.breath_seconds = 25.0
	_swimmer.feel.kick_seconds = 10.0
	_tool = world.get_node(^"NetFishing") as NetFishing
	_tool.process_mode = Node.PROCESS_MODE_INHERIT
	# The campaign's CoveCatch would set the first catch aside for Nell.
	_tool.put_by = _keep_catch
	var ground := world.get_node(^"Island/Terrain") as Terrain3D
	net = BayFrame.point(-5.2, 16.3, 0)
	net.y = GroundSnap.height_at(ground, net.x, net.z)
	pot = BayFrame.point(-7.6, 13.9, 0) + Vector3(0.86, 0, 0).rotated(Vector3.UP, BayFrame.FACING - 0.95)
	pot.y = GroundSnap.height_at(ground, pot.x, pot.z)
	_shallows(ground)
	_stand()
	_fire()
	_show_meal()


func _shallows(ground: Terrain3D) -> void:
	var cove := FishingCove.new()
	cove.terrain = ground
	cove.level = 0.0
	cove.half_width = 4.6
	cove.reach = 16.0
	cove.position = BayFrame.point(-4.6, 15.4, 0)
	cove.rotation.y = BayFrame.FACING + PI * 0.5
	# Leave movement to the reef swimmer. The cove only supplies depth and net targets.
	add_child(cove)
	var fish := Shoal.new()
	fish.cove = cove
	fish.player = _player
	fish.home = Vector2(0.0, 3.2)
	fish.roam = Vector2(0.95, 0.32)
	fish.appetite = preload("res://data/appetites/shoal.tres")
	fish.glow = 0.95
	cove.add_child(fish)
	_shoal = fish
	# Herring need a pale back to read above the olive seagrass.
	var scales := fish.material_override as ShaderMaterial
	scales.set_shader_parameter(&"back_color", Color("71bfc7"))
	scales.set_shader_parameter(&"belly_color", Color("fff1bf"))
	fishing = cove.to_global(Vector3(0, 0, fish.home.y))


func _stand() -> void:
	var stand := Joinery.new()
	_net_post = stand
	stand.position = net
	stand.rotation.y = BayFrame.FACING
	add_child(stand)
	stand.rod(Vector3.DOWN * 0.18, Vector3.UP * 1.05, 0.06, stand.oak)
	stand.rod(Vector3(-0.2, 0.85, 0), Vector3(0.2, 0.85, 0), 0.045, stand.oak)
	for i: int in 4:
		stand.ring(Vector3.UP * (0.75 + i * 0.036), 0.068, 0.019, Joinery.ROPE)
	_rack = NetFishing.MODEL.instantiate() as Node3D
	stand.add_child(_rack)
	_rack.position = Vector3(0.08, 0.32, 0.16)
	_rack.rotation.x = PI * 0.45
	_rack.rotation.z = -0.12


func _fire() -> void:
	fire = FIRE.instantiate() as Node3D
	# Keep the painted flames, stones, glow, smoke and collision. CookFire's
	# separate grilling interaction would silently intercept bait near the pot.
	fire.set_script(null)
	for path: String in ["Reach", "GroundSnap", "OnTheFire", "Bunch"]:
		fire.get_node(path).free()
	var clearing := fire.get_node(^"Clearing") as GrassClearing
	clearing.position = Vector3.ZERO
	clearing.half_extents = Vector2(1.9, 1.9)
	fire.position = pot
	add_child(fire)
	var stand := Joinery.new()
	fire.add_child(stand)
	for i: int in 3:
		var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3)
		stand.rod(side * 0.54, -side * 0.07 + Vector3.UP * 1.54, 0.034, stand.bark)
	for i: int in 5:
		stand.ring(Vector3.UP * (1.31 + 0.022 * i), 0.066, 0.015, Joinery.ROPE)
	stand.rod(Vector3.UP * 1.33, Vector3.UP * 0.9, 0.013, stand.bark)
	for side: float in [-1.0, 1.0]:
		stand.rod(Vector3.UP * 0.91, Vector3(side * 0.215, 0.63, 0), 0.012, stand.bark)
	var kettle := POT.instantiate() as Node3D
	kettle.position.y = 0.45
	kettle.scale = Vector3.ONE * 1.65
	stand.add_child(kettle)
	_tripod = stand
	_logs = fire.get_node(^"Model") as Node3D
	_chime.position.y = 0.7
	_chime.volume_db = -5.0
	fire.add_child(_chime)


func _keep_catch(count: int) -> int:
	# Award the catch when it actually reaches the bag, after the swing.
	if count > 0:
		caught = true
	return 0


func _process(delta: float) -> void:
	# Game time only. Menus pause the world and the recipe stand pauses lunch.
	if seconds_left > 0.0 and not attending():
		seconds_left = maxf(0.0, seconds_left - delta)
		if seconds_left == 0.0:
			_apply_meal()
			changed.emit()
	if meal == null or not meal.heating or not attending() or station.reading():
		return
	if meal.off_heat or (meal.ready() and not Session.can_pack(_player.toolbar)):
		return
	var before: bool = meal.ready()
	meal.pan.tick(delta * station.heat)
	if not meal.ready() and meal.pan.get_active_reactions().is_empty():
		meal.heating = false
	if not before and meal.ready():
		_sound(preload("res://assets/audio/ui/wood.wav"), 1.4)
		_discover()
		changed.emit()


func _discover() -> void:
	var key: StringName = meal.preparation()
	if key != &"" and not discoveries.has(key):
		discoveries.append(key)
		unread.append(key)
		discovered.emit()


func _read(key: StringName) -> void:
	if unread.has(key):
		unread.erase(key)
		if unread.is_empty():
			all_read.emit()
		changed.emit()


func attending() -> bool:
	return is_instance_valid(station) and not station.is_queued_for_deletion()


func _show_meal() -> void:
	_rack.visible = not net_taken


func _sit() -> void:
	station = Station.new()
	station.position = pot
	station.rotation.y = BayFrame.FACING - 0.95
	_net_post.hide()
	_tripod.hide()
	_logs.hide()
	# Bring the existing painted fire up to the stone footing during cooking.
	for flame: String in ["Flame1", "Flame2", "Flame3", "Glow", "Embers"]:
		var node := _logs.get_parent().get_node(flame) as Node3D
		node.position.y += Station.Board.RISE
		station.fire.append(node)
	add_child(station)
	station.left.connect(_leave)
	station.serve_requested.connect(_pack)
	station.changed.connect(changed.emit)
	station.journal.seen.connect(_read)
	station.journal.unread = unread
	station.begin(_player, meal, discoveries, pages)


func _leave() -> void:
	_net_post.show()
	_tripod.show()
	_logs.show()
	for node: Node3D in station.fire:
		node.position.y -= Station.Board.RISE
		node.scale = Vector3.ONE
		if node is OmniLight3D:
			(node as OmniLight3D).light_energy = 1.6
	station.queue_free()
	changed.emit()


func _sound(clip: AudioStream, pitch: float) -> void:
	_chime.stream = clip
	_chime.pitch_scale = pitch
	_chime.play()


func _fish_slot() -> int:
	for i: int in Toolbar.SLOT_COUNT:
		var food: ItemInstance = _player.toolbar.get_item(i)
		if food != null and food.item.id == NetFishing.HERRING.id:
			return i
	return -1


func _at_net() -> bool:
	var feet: Vector3 = _player.global_position
	return net_available and not net_taken and feet.distance_to(net) < minf(REACH, feet.distance_to(pot))


func action() -> String:
	var feet: Vector3 = _player.global_position
	if _at_net():
		return "Take Tom’s net"
	if not hot or feet.distance_to(pot) >= REACH:
		return ""
	if simmering:
		return "Back to the fire"
	if menu != null:
		return "Cook again" if cooked else "Cook"
	if cooked:
		return "Cook again" if _fish_slot() >= 0 else ""
	return "Cook with Clem" if _fish_slot() >= 0 else "Look in the pot"


## The fish move away from footsteps. Point at the shoal, not its starting place.
func fishing_goal() -> String:
	if _shoal.size() == 0:
		return "More herring will come in with the tide"
	if _tool.is_ready:
		if _tool.highlights(_shoal):
			return "Release to scoop"
		return "Move the ring over the silver fish"
	if not _tool.is_in_hand():
		return "Select the net to catch a herring"
	var to_fish: Vector3 = (_shoal.middle() - _player.global_position).slide(Vector3.UP)
	if to_fish.length() > 6.0:
		return "Look for silver fish beside the jetty"
	if to_fish.length() > 0.6 and _player.facing.dot(to_fish.normalized()) < 0.25:
		return "Turn towards the silver fish by the jetty"
	return "Net a herring in the shallows"


func hint() -> String:
	var use_tool: String = InputGlyphs.name_of(&"use_tool")
	if _tool.is_ready:
		return ""
	if _tool.is_in_hand():
		return "Hold %s over the shallows. Let go to scoop." % use_tool
	var held: ItemInstance = _player.toolbar.top()
	if held != null and held.item == NetFishing.HERRING:
		return "Hold %s to aim a fish past the crab." % use_tool
	return ""


func use() -> String:
	if action().is_empty():
		return ""
	if _at_net():
		if not _player.toolbar.add_tool(NetFishing.TOOL):
			return "Make room for the net first."
		net_taken = true
		_rack.hide()
		return hint()
	if attending():
		return ""
	if menu == null:
		learned = true
	if not simmering:
		if menu != null:
			var next := Recipes.new(menu, _player.toolbar)
			if not leftovers.is_empty():
				next.restore({"places": leftovers})
				leftovers = {}
			meal = next
		else:
			if _fish_slot() < 0:
				return "We need a herring. Try the shallows."
			var broth := Broth.new()
			broth.use_inventory(_player.toolbar)
			meal = broth
		simmering = true
	if not Session.can_pack(_player.toolbar) and menu == null and (meal as Broth).committed:
		return "Make room for a flask, then come back to the pot."
	_sit()
	return ""


func _pack() -> void:
	if not simmering or meal == null or not meal.ready() or not Session.can_pack(_player.toolbar):
		return
	_discover()
	var slot: int = Session.empty_flask(_player.toolbar)
	var flask: ItemInstance = _player.toolbar.take_item(slot) if slot >= 0 else null
	if flask == null:
		flask = ItemInstance.new(preload("res://data/items/flask.tres"))
	var stars: int = meal.serve()
	flask.contents.add_item(meal.portion)
	_player.toolbar.add(flask)
	simmering = false
	cooked = true
	if menu != null:
		leftovers = meal.snapshot().get("places", {})
	_sound(preload("res://assets/audio/ui/wood.wav"), 0.9)
	Game.crafts.grant(Crafts.COOKING, menu.xp_source if menu != null else &"bay_stock", Crafts.share_of_stars(stars), pot + Vector3.UP)
	changed.emit()


func try_drink(event: InputEvent) -> bool:
	if not PadPress.pressed(event, &"use_tool") or attending() or _swimmer.is_swimming():
		return false
	var food: ItemInstance = _eater.food_in_hand()
	return food != null and (food.preparation != &"" or (menu != null and menu.for_item(food.item) != null)) and _eater.begin()


func _eat(food: ItemInstance) -> void:
	if food.preparation == &"":
		if menu != null and menu.for_item(food.item) != null:
			drank.emit()
			changed.emit()
		return
	eaten = true
	_recovery = food.strength * 10 if food.preparation == &"stock" else 0
	_discount = food.strength * 10 if food.preparation == &"stew" else 0
	seconds_left = BUFF_SECONDS
	_player.stamina.refill()
	_apply_meal()
	drank.emit()
	changed.emit()


func _apply_meal() -> void:
	var active: bool = seconds_left > 0.0
	_swimmer.meal_breath = BREATH_BONUS if active else 1.0
	_swimmer.meal_swim_cost = 1.0 - _discount / 100.0 if active else 1.0
	_player.stamina.meal_recovery = 1.0 + _recovery / 100.0 if active else 1.0


func snapshot() -> Dictionary:
	return {"unread": unread.duplicate(), "leftovers": leftovers, "seconds_left": seconds_left, "eaten": eaten, "discoveries": discoveries.duplicate(), "recovery": _recovery, "discount": _discount,
			"caught": caught, "learned": learned, "simmering": simmering,
			"meal": meal.snapshot() if simmering and meal != null else {}, "cooked": cooked}


func restore(state: Dictionary) -> void:
	_tool.cancel_scoop()
	net_taken = _player.toolbar.has_tool(NetFishing.TOOL.id)
	caught = state.get("caught", false)
	learned = state.get("learned", false)
	_eater.stop()
	cooked = state.get("cooked", false)
	# Earlier outings ate at the pot.
	eaten = cooked and state.get("eaten", cooked)
	discoveries.clear()
	unread.clear()
	leftovers = state.get("leftovers", {})
	for entry: Variant in state.get("discoveries", []):
		var key := StringName(str(entry))
		var known: bool = menu.by_id(key) != null if menu != null else ItemInstance.PREPARATIONS.has(key)
		if known and not discoveries.has(key):
			discoveries.append(key)
			var unseen: Array = state.get("unread", [])
			if unseen.has(String(key)) or unseen.has(key):
				unread.append(key)
	# Health is saved by the outing. Only ongoing modifiers are restored here.
	_recovery = clampi(str(state.get("recovery", 0)).to_int(), 0, 40) if cooked else 0
	_discount = clampi(str(state.get("discount", 0)).to_int(), 0, 40) if cooked else 0
	seconds_left = clampf(str(state.get("seconds_left", 0)).to_float(), 0, BUFF_SECONDS) if eaten else 0.0
	_apply_meal()
	simmering = state.get("simmering", false)
	meal = null
	if simmering:
		var saved: Dictionary = state.get("meal", {})
		if menu != null:
			meal = Recipes.new(menu, _player.toolbar)
			meal.restore(saved)
			_show_meal()
			return
		var broth := Broth.new(str(saved.get("quality", 1)).to_int())
		meal = broth
		meal.inventory = _player.toolbar
		if saved.is_empty():
			# A whole fish was already in the pot in the earlier rehearsal.
			for i: int in int(Broth.CUTS.amount):
				broth.cut()
			meal.pour(1.0)
			broth.slide_in()
			meal.pan.tick(minf(str(state.get("seconds", 0.0)).to_float(), STOCK.amount))
		else:
			meal.restore(saved)
	_show_meal()
