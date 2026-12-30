extends Node3D
## Tom's net and the twins' pot, beside the path to the wreck. The herring in the
## shallows are real Shoal fish, so a missed throw or an early lunch is recoverable.

const Joinery = preload("res://scripts/first_voyage/bay_joinery.gd")
const FIRE: PackedScene = preload("res://scenes/prototype/props/heather_fire.tscn")
const POT: PackedScene = preload("res://scenes/prototype/dressing/island_cooking_pot.tscn")
const STOCK: Reaction = preload("res://data/reactions/fish_stock.tres")
const GOLD: float = 2.5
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
var _swimmer: ReefSwimmer
var _supper: bool = false
var _player: Player3D
var _tool: NetFishing
var _shoal: Shoal
var _rack: Node3D
var _ring := MeshInstance3D.new()
var _ink: ShaderMaterial
var _herring: Node3D
var _broth: MeshInstance3D
var _seconds: float = 0.0
var _chime := AudioStreamPlayer3D.new()


func setup(world: Node3D, hero: Player3D) -> void:
	_player = hero
	_swimmer = (world as ReefWaters).swimmer
	_tool = world.get_node(^"NetFishing") as NetFishing
	_tool.process_mode = Node.PROCESS_MODE_INHERIT
	# The campaign's CoveCatch would set the first catch aside for Nell.
	_tool.put_by = _keep_catch
	var ground := world.get_node(^"Island/Terrain") as Terrain3D
	net = BayFrame.point(-5.2, 16.3, 0)
	net.y = GroundSnap.height_at(ground, net.x, net.z)
	pot = BayFrame.point(-7.6, 13.9, 0)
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
	for path: String in ["Reach", "GroundSnap", "OnTheFire", "Bunch", "Clearing"]:
		fire.get_node(path).free()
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
	fire.add_child(kettle)
	var liquid := CylinderMesh.new()
	liquid.height = 0.014
	liquid.top_radius = 0.203
	liquid.bottom_radius = 0.20
	_broth = stand.piece(Vector3.UP * 0.66, liquid, stand.colour("efa645", 0.3))
	_herring = Smell.show_food(ItemInstance.new(NetFishing.HERRING))
	_herring.position.y = 0.67
	fire.add_child(_herring)
	_ring.position.y = 0.73
	fire.add_child(_ring)
	_ink = Smell.lay_ring(_ring, 0.56)
	_ink.set_shader_parameter(&"ink", 0.45)
	_ink.set_shader_parameter(&"width", 0.065)
	_chime.position.y = 0.7
	_chime.volume_db = -5.0
	fire.add_child(_chime)


func _keep_catch(count: int) -> int:
	# Award the catch when it actually reaches the bag, after the swing.
	if count > 0:
		caught = true
	return 0


func _process(delta: float) -> void:
	if not simmering or not _player.controls_enabled:
		return
	var before: float = _seconds
	_seconds = minf(STOCK.amount + GOLD, before + delta)
	if before < STOCK.amount and _seconds >= STOCK.amount:
		_sound(preload("res://assets/audio/ui/wood.wav"), 1.4)
	_show_meal()


func _show_meal() -> void:
	_rack.visible = not net_taken
	_ring.visible = simmering
	_herring.visible = simmering and _seconds < STOCK.amount
	_broth.visible = simmering
	if not simmering:
		return
	var ready: bool = _seconds >= STOCK.amount
	var colour: Color = Color("ffbe2c") if ready else Color("9beada")
	if _seconds >= STOCK.amount + GOLD:
		colour = Color("ffe3bd")
	_ink.set_shader_parameter(&"radius", lerpf(0.46, 0.30, minf(_seconds / STOCK.amount, 1)))
	_ink.set_shader_parameter(&"tint", colour)
	_herring.position.y = 0.67 + sin(_seconds * 4.0) * 0.012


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


func action() -> String:
	var feet: Vector3 = _player.global_position
	if net_available and not net_taken and feet.distance_to(net) < REACH:
		return "Take Tom’s net"
	if not hot or cooked or feet.distance_to(pot) >= REACH:
		return ""
	if not simmering:
		return "Add a herring" if _fish_slot() >= 0 else "Look in the pot"
	return "Share lunch with Clem" if _seconds >= STOCK.amount else "Check the stock"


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
	if net_available and not net_taken and _player.global_position.distance_to(net) < REACH:
		if not _player.toolbar.add_tool(NetFishing.TOOL):
			return "Make room for the net first."
		net_taken = true
		_rack.hide()
		return hint()
	learned = true
	if not simmering:
		var slot: int = _fish_slot()
		if slot < 0:
			return "The water’s boiling. Net a herring in the shallows."
		_player.toolbar.take_item(slot)
		simmering = true
		_seconds = 0.0
		_sound(preload("res://assets/audio/reef/bubbles_2.wav"), 1.25)
		_show_meal()
		return "Serve when the ring turns gold."
	if _seconds < STOCK.amount:
		return "Still simmering. Watch for gold."
	var stars: int = 3 if _seconds < STOCK.amount + GOLD else 2
	simmering = false
	cooked = true
	if not _supper:
		_player.stamina.refill()
	set_supper(_supper)
	_show_meal()
	_sound(preload("res://assets/audio/ui/wood.wav"), 0.9)
	var fighter := _player.get_node(^"Duellist") as Duellist
	fighter.hearts.heal(stars)
	Game.crafts.grant(Crafts.COOKING, &"bay_stock", Crafts.share_of_stars(stars), pot + Vector3.UP)
	if _supper:
		return "Two bowls of fish stock. One for each of us."
	return "Fish stock! Twice the breath underwater until supper."


func set_supper(called: bool) -> void:
	_supper = called
	_swimmer.meal_breath = 2.0 if cooked and not called else 1.0


func snapshot() -> Dictionary:
	return {"caught": caught, "learned": learned, "simmering": simmering,
			"seconds": _seconds, "cooked": cooked}


func restore(state: Dictionary) -> void:
	_tool.cancel_scoop()
	net_taken = _player.toolbar.has_tool(NetFishing.TOOL.id)
	caught = state.get("caught", false)
	learned = state.get("learned", false)
	cooked = state.get("cooked", false)
	set_supper(_supper)
	simmering = state.get("simmering", false) and not cooked
	_seconds = clampf(str(state.get("seconds", 0.0)).to_float(), 0.0, STOCK.amount + GOLD)
	_show_meal()
