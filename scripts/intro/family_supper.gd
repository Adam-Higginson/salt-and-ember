extends Node3D
## Nell gives you Grandad's knife here, just before you need it (#862), whether
## you talk to her first or go straight to the table. The board owns
## the cut timing, camera, grading and both sets of controls.
const Shopping = preload("res://scripts/intro/shopping.gd")
const COUNTER: PackedScene = preload("res://scenes/prototype/props/counter.tscn")
const KNIFE: HandTool = preload("res://data/tools/chefs_knife.tres")
const HERRING: Item = preload("res://data/items/herring.tres")
const FILLET: Item = preload("res://data/items/herring_fillet.tres")
const THYME: Item = preload("res://data/items/thyme.tres")
const PAN: Item = preload("res://data/items/saucepan.tres")
const STOCK: Item = preload("res://data/items/fish_stock.tres")
const FIRE: Element = preload("res://data/elements/fire.tres")
const Dinner = preload("res://scripts/intro/family_table.gd")
const Serving = preload("res://scripts/visuals/stew_serving.gd")
## The Cooking sources the supper pays into (#743).
const FILLET_XP: StringName = &"herring_fillet"
const STEW_XP: StringName = &"grans_stew"
## How long the pot's bubble hangs before the table when Nell has nothing to
## say, and the longest the table waits for her to finish, in seconds.
const SERVE_SECONDS: float = 2.4
const SERVE_CAP_SECONDS: float = 12.0
## Where the stock stands in Nell's pot, and how wide it is, in metres.
const STOCK_LEVEL: float = 0.133
const STOCK_RADIUS: float = 0.126
const BROTH: Color = Color(0.86, 0.4, 0.07)

var rehearsal: bool = false
var _state: DialogueState
var board: Counter3D
var pot: VesselContents
var table: Interactable3D
var range_area: Interactable3D
var _fillet: ItemInstance
var _previous: int = -1
var _adding: bool = false
## The saucepan Nell's stock is in, and the hob's cooking feel over it (#772).
var _pan: ItemInstance
## What a save says is in the pot, until the pot is set up.
var _saved_pot: Dictionary = {}
var _feel: PanFeel
var _dinner: Dinner
var _over_the_fish: RemarkPlayback = RemarkPlayback.new()
var _more_to_say: bool = false
## What the stock becomes once the fish is in.
var _stew: Node3D
@onready var _player: Player3D = get_node_or_null(^"../../Player") as Player3D
@onready var _stock: Node3D = $"../Dressing/Hearth/BlueStewPot"
@onready var _hands: HandCooking = $HandCooking
@onready var _fire: OptionalSound3D = $RangeFire
@onready var _simmer: OptionalSound3D = $Simmer
@onready var _chime: OptionalSound3D = $GoldenChime
@onready var _eating: OptionalSound3D = $Eating


func _ready() -> void:
	set_process(false)
	if _player == null:
		return
	_state = Game.dialogue
	_pan = make_saucepan()
	pot = _pan.contents
	_state.flag_changed.connect(_changed)
	_state.restored.connect(_refresh)
	visibility_changed.connect(_refresh)
	_refresh()
	Kept.join(self)


## Keep the rehearsal's meal in its own checkpoint. No shopping, campaign flags or XP.
func rehearse(saved: Dictionary) -> void:
	if not rehearsal:
		rehearsal = true
		_state.flag_changed.disconnect(_changed)
		_state.restored.disconnect(_refresh)
		_state = DialogueState.new()
		_state.flag_changed.connect(_changed)
		if board == null:
			_build()
	_previous = -1
	_over_the_fish.stop()
	_more_to_say = false
	_adding = false
	var progress: Dictionary = saved.get("progress", {})
	_state.restore(progress)
	var contents: Dictionary = saved.get("pot", {})
	pot.restore(make_stock().to_dict() if contents.is_empty() else contents)
	_refresh()


## The earlier board-only rehearsal could already leave a finished fillet.
func recover_fillet() -> void:
	var food: ItemInstance = _fillet_on_board()
	if food != null:
		_state.set_flag(&"home_fillet_stars", food.quality)
		_state.set_flag(&"home_supper_cut")


func meal_snapshot() -> Dictionary:
	return {"progress": _state.to_dict(), "pot": pot.to_dict()}


func at_table() -> bool:
	return is_instance_valid(_dinner)


func busy() -> bool:
	return _adding or at_table()


func learned_song() -> bool:
	return _has(&"home_grans_song")


func served() -> bool:
	return _has(&"home_supper_served")


func kitchen_action() -> String:
	if busy() or served():
		return ""
	var here: Vector3 = _player.global_position
	if table.enabled and here.distance_to(table.global_position) < 1.65:
		return "Take the fillet" if _has(&"home_supper_cut") else "Fillet the herring"
	if here.distance_to(range_area.global_position) < 1.8:
		if range_area.enabled:
			return _prompt(_player)
	return ""


func use_kitchen() -> void:
	if table.enabled and _player.global_position.distance_to(table.global_position) < 1.65:
		_use_table(_player)
	elif range_area.enabled:
		await _cook(_player)
		if at_table():
			await _dinner.tree_exited
			_dinner = null


func _changed(_id: StringName, _value: int) -> void:
	_refresh()


func _has(flag: StringName) -> bool:
	return _state.is_set(flag)


func _refresh() -> void:
	if _fire.stream != null and _fire.playing != is_visible_in_tree():
		_fire.playing = is_visible_in_tree()
	var active: bool = is_visible_in_tree() and not served()
	if not rehearsal:
		active = active and _has(&"home_family_supper") and _has(&"home_supper_thyme") \
				and Shopping.is_done(_state)
	if active and board == null:
		_build()
		_hand_nell_the_spice()
	if board == null:
		return
	set_process(active)
	_feel.set_process(active)
	if not active:
		_feel.hush()
	_stew.visible = _has(&"home_supper_fish_in") and not _has(&"home_supper_served")
	board.visible = active and not _has(&"home_supper_fish_in")
	table.enabled = board.visible and not _adding and (not _has(&"home_supper_cut") \
			or _fillet_on_board() != null)
	range_area.enabled = active and not _adding and _has(&"home_supper_cut") \
			and (not _has(&"home_supper_thyme_in") or _has(&"home_supper_ready"))


func _area(at: Vector3, action: Callable) -> Interactable3D:
	var area: Interactable3D = Interactable3D.new()
	area.position = at
	area.focus_height = 0.52
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.92, 0.85, 0.69)
	shape.shape = box
	area.add_child(shape)
	area.interacted.connect(action)
	add_child(area)
	return area


## The same carved tabletop and chopping controls in the campaign and the supper rehearsal.
func set_out_board() -> Counter3D:
	for prop: String in ["ChoppedLeek", "CarrotsAndLeeks", "Onion", "SecondOnion"]:
		(get_node("../Dressing/Supper/" + prop) as Node3D).hide()
	var counter: Counter3D = COUNTER.instantiate() as Counter3D
	counter.start_item = preload("res://data/items/chopping_board.tres")
	counter.name = "SupperBoard"
	counter.position = Vector3(0.45, 0, 0.19)
	counter.collision_layer = 0
	for part: String in ["Mesh", "Top", "Plinth", "Meshy"]:
		(counter.get_node(part) as Node3D).hide()
	(counter.get_node("Interactable") as Interactable3D).enabled = false
	for mark: String in ["ChopFeel", "ItemSpot", "ChopShot"]:
		(counter.get_node(mark) as Node3D).position.y -= 0.15
	add_child(counter)
	# The carved board is part of this tabletop. Use just the food from
	# the shared counter, without layering another board over the wood.
	counter.item_shown.connect(_show_food.bind(counter))
	_show_food(counter)
	return counter


func _build() -> void:
	board = set_out_board()
	board.slot.food_made.connect(_filleted)
	table = _area(Vector3(0.45, 0.79, 0.38), _use_table)
	table.name = "Table"
	table.describe_interact = func(_who: Player3D) -> String:
		if _has(&"home_supper_cut"):
			# Empty when there's no room: a fillet may still join one you carry.
			var take: String = board.slot.take_prompt(_player.toolbar)
			if take.is_empty() and _player.toolbar.is_full():
				return "Free a slot for the fillet"
			return take
		return "Fillet the herring"
	range_area = _area(Vector3(2.04, 0.98, 2.51), _cook)
	range_area.name = "Range"
	range_area.describe_interact = _prompt
	# The hob's cooking feel (steam, ring, glow, chime), on a pot with no hob.
	_feel = PanFeel.new()
	_feel.sizzle_sound = _simmer.stream
	_feel.chime_sound = _chime.stream
	_feel.steams = false # NellsSupper keeps the pot steaming.
	add_child(_feel)
	_feel.global_position = _stock.global_position + Vector3.UP * 0.05
	_feel.follow_pot(_pan, FIRE)
	_stew = Serving.potful(STOCK_RADIUS)
	add_child(_stew)
	_stew.global_position = _stock.global_position + Vector3.UP * STOCK_LEVEL
	pot.golden_opened.connect(_ready_to_serve)
	pot.golden_missed.connect(_missed)
	if rehearsal:
		return
	if _has(&"home_supper_fish_in"):
		pot.add_item(ItemInstance.new(FILLET, _state.value(&"home_fillet_stars")))
	elif _has(&"home_supper_cut"):
		_fillet = ItemInstance.new(FILLET, _state.value(&"home_fillet_stars"))
		# It may still be in your hands, from the save.
		if not _has(&"home_fillet_taken") or not (_player.toolbar.has_item(FILLET.id)
				or _player.toolbar.add(_fillet)):
			board.slot.get_item().contents.add_item(_fillet)
	if _has(&"home_supper_thyme_in"):
		pot.add_item(ItemInstance.new(THYME))
		if _has(&"home_supper_ready"):
			var reactions: Array[ActiveReaction] = pot.get_active_reactions()
			if not reactions.is_empty():
				pot.tick(reactions[0].reaction.amount)
			if _has(&"home_supper_missed"):
				pot.tick(PAN.golden_window)
	if not _saved_pot.is_empty():
		pot.restore(_saved_pot)
		_saved_pot = {}


## For a save: what's in Nell's pot and how far it has cooked (see [Kept]). The
## flags alone would start the simmering again.
func to_dict() -> Dictionary:
	if board == null:
		return _saved_pot
	return {} if _has(&"home_supper_served") else pot.to_dict()


func restore(data: Dictionary) -> void:
	_saved_pot = data
	if board != null and not data.is_empty():
		pot.restore(data)
		_saved_pot = {}


# The fillet, while it's still on the board.
func _fillet_on_board() -> ItemInstance:
	for food: ItemInstance in board.slot.get_item().contents.get_contents():
		if food.item.id == FILLET.id:
			return food
	return null


# It goes in Nell's stock, so it isn't yours to carry about all evening.
func _hand_nell_the_spice() -> void:
	for index: int in Toolbar.SLOT_COUNT:
		while _player.toolbar.get_item(index) != null \
				and _player.toolbar.get_item(index).item.id == &"spice_packet":
			_player.toolbar.take_item(index)


func _show_food(counter: Counter3D) -> void:
	var item: Node3D = counter.get_node("ItemSpot/Item") as Node3D
	var food: Array[ItemInstance] = counter.slot.get_item().contents.get_contents()
	if not food.is_empty() and food[0].item == HERRING:
		# Roll the belly-based model onto its side, then turn it across the blade.
		# Re-centre the flank and rest it on the carved top below the hidden board.
		var fish: Node3D = item.get_node_or_null("Food0/Model") as Node3D
		if fish != null:
			fish.rotation_degrees = Vector3(0, 90, 90)
			fish.position = Vector3(0, -0.007, -0.036)
	for child: Node in item.get_children():
		if child is Node3D and not child.name.begins_with("Food"):
			(child as Node3D).hide()


static func make_saucepan() -> ItemInstance:
	# Nell has already finished the stock. Ordinary saucepan contents load
	# the same catalogue of reactions and quality rules as the ship's hob.
	var saucepan: ItemInstance = ItemInstance.new(PAN)
	saucepan.contents.add_item(ItemInstance.new(STOCK, ItemInstance.MAX_QUALITY))
	saucepan.contents.add_element(FIRE)
	return saucepan


static func make_stock() -> VesselContents:
	return make_saucepan().contents


# Nell's herring was put by for her, bought or netted. Any in your bag are your own.
func _nells_herring() -> ItemInstance:
	return ItemInstance.new(HERRING, _handed_over_quality(HERRING))


# As good as Tom's, wherever it came from, so netting your own never costs you the cut.
func _handed_over_quality(item: Item) -> int:
	var tom: Shop = load("res://data/shops/fishmonger.tres") as Shop
	var row: ShopStock = tom.row_for(item.id) if tom != null else null
	return row.quality if row != null else ItemInstance.MIN_QUALITY


func _can_equip() -> bool:
	var bar: Toolbar = _player.toolbar
	return not bar.is_full() or bar.has_tool(KNIFE.id)


# Nell's herring never had to be carried, so your hands can be full of other
# things here. The last and smallest slot of them goes down at your feet to free one for the knife.
func _make_room() -> void:
	var bar: Toolbar = _player.toolbar
	# The smallest stack, so as little as can be ends up on the floor.
	var least: int = -1
	for index: int in range(Toolbar.SLOT_COUNT - 1, -1, -1):
		if bar.get_item(index) != null and (least == -1 or bar.count(index) < bar.count(least)):
			least = index
	while least != -1 and bar.get_item(least) != null:
		Pickup3D.spawn(_player.get_parent(),
				_player.global_position + _player.global_basis.x * 0.6, bar.take_item(least))


func _use_table(player: Player3D) -> void:
	if board.is_chopping() or not player.controls_enabled or not table.enabled:
		return
	if _has(&"home_supper_cut"):
		if board.slot.take_action(player.toolbar) == CounterSlot.Action.TAKE_FOOD \
				and board.slot.take_into(player.toolbar):
			_previous = -1
			_state.set_flag(&"home_fillet_taken")
			_refresh()
		return
	if not rehearsal and not _has(KNIFE.owned_flag):
		var talk: Conversation = Conversation.find(self)
		if talk != null and not talk.is_active():
			talk.play(&"nells_journal", player, &"knife")
		return
	if not rehearsal and not _can_equip():
		_make_room()
	var contents: VesselContents = board.slot.get_item().contents
	if contents.get_contents().is_empty():
		contents.add_item(_nells_herring())
	var bar: Toolbar = player.toolbar
	_previous = bar.selected_index
	if not bar.add_tool(KNIFE):
		_previous = -1
		return
	for index: int in Toolbar.SLOT_COUNT:
		var tool: HandTool = bar.get_tool(index)
		if tool != null and tool.id == KNIFE.id:
			bar.select(index)
			if board.start_chopping(player, tool):
				var detector: InteractionDetector3D = player.get_node("InteractionDetector") as InteractionDetector3D
				detector.set_busy("Stop chopping", "Cut on gold")
			return


func _filleted(food: ItemInstance) -> void:
	if food.item.id == FILLET.id:
		_fillet = food
		_state.set_flag(&"home_fillet_stars", food.quality)
		_state.set_flag(&"home_supper_cut")
		# Low enough that the words start in the chopping camera's picture.
		if not rehearsal:
			Game.crafts.grant(Crafts.COOKING, FILLET_XP, Crafts.share_of_stars(food.quality),
					board.global_position + Vector3.UP * 1.0)
		_talk_over_the_fish()


# Nell and Clem carry on around you while you cook (supper_talk.dlg).
func _talk_over_the_fish() -> void:
	await get_tree().create_timer(1.4, false).timeout
	if is_visible_in_tree() and not _has(&"home_supper_served"):
		_say_together(&"start")


# Clem asks after the two who aren't there, once the first talk has run its course.
func _talk_as_you_serve() -> void:
	_more_to_say = true
	while _more_to_say and _over_the_fish.is_playing():
		await get_tree().process_frame
	if _more_to_say:
		_say_together(&"wherever")
	_more_to_say = false


func _say_together(section: StringName) -> void:
	var tree: DialogueTree = DialogueLibrary.find(&"supper_talk")
	var cast: Dictionary[StringName, Speaker] = {}
	for path: NodePath in [^"../../Islanders/Neighbours/Nell", ^"../../Islanders/Twin"]:
		var actor: Crewmate = get_node_or_null(path) as Crewmate
		if actor != null and actor.head != null and actor.is_present():
			cast[actor.head.who] = actor.head
	if tree == null or cast.size() < 2:
		return
	_over_the_fish.start(Remark.from_section(tree, section), cast, _state)


func _exit_tree() -> void:
	_over_the_fish.stop()


func _process(delta: float) -> void:
	if _previous >= 0 and not board.is_chopping():
		_player.toolbar.select(_previous)
		_previous = -1
	# It thickens as it cooks: what's in it comes up through the stock.
	var cooking: Array[ActiveReaction] = pot.get_active_reactions()
	var through: float = cooking[0].get_fraction() if not cooking.is_empty() \
			else float(_has(&"home_supper_ready"))
	(_stew.get_node(^"Garnish") as Node3D).position.y = lerpf(-0.013, 0.001, through)
	if not _has(&"home_supper_thyme_in") or not _player.controls_enabled:
		return
	pot.tick(delta)


func _prompt(_who: Player3D) -> String:
	if _has(&"home_supper_ready"):
		return "Serve the stew"
	if _has(&"home_supper_fish_in"):
		if _is_ready(THYME) or (rehearsal and _player.toolbar.has_item(THYME.id)):
			return "Add the thyme"
		return "Select the thyme for the stock" if _player.toolbar.has_item(THYME.id) \
				else "Take a sprig of thyme"
	if _is_ready(FILLET) or (rehearsal and _player.toolbar.has_item(FILLET.id)):
		return "Add fillet to %s" % PanFeel.dish_words(pot.get_contents()[0])
	if _fillet_on_board() != null:
		return "Fetch the fillet from the table"
	return "Select the fillet for the stock"


# Only what's in the selected slot goes in the stock.
func _is_selected(item: Item) -> bool:
	var held: ItemInstance = _player.toolbar.top()
	return held != null and held.item.id == item.id


# Hands full of other things can't pick up the fillet or the thyme, and there may
# be nowhere to put them down, so then it goes in from where it is.
func _is_ready(item: Item) -> bool:
	return _is_selected(item) or (_player.toolbar.is_full() \
			and not _player.toolbar.has_item(item.id))


# The harvest is saved but loose food isn't, so after a reload there may be no
# thyme to select. Put the sprig back in your hands rather than in the pot.
func _find_thyme_again() -> void:
	var bar: Toolbar = _player.toolbar
	if not bar.has_item(THYME.id) and not bar.is_full():
		bar.add(ItemInstance.new(THYME))


func _cook(player: Player3D) -> void:
	if _adding or not player.controls_enabled or not range_area.enabled:
		return
	if _has(&"home_supper_ready"):
		pot.remove_element(FIRE)
		_adding = true
		_refresh()
		var stew: ItemInstance = pot.get_contents()[0]
		_hands.shot = _hands.get_node(^"WhileYouServe") as Marker3D
		_talk_as_you_serve()
		await _hands.ladle(player, Serving.empty_bowl(), BROTH)
		player.controls_enabled = false
		# Nobody is cut off for being quick with the ladle.
		var patience: SceneTreeTimer = get_tree().create_timer(SERVE_CAP_SECONDS, false)
		while (_over_the_fish.is_playing() or _more_to_say) and patience.time_left > 0.0:
			await get_tree().process_frame
		_more_to_say = false
		_over_the_fish.stop()
		_state.set_flag(&"home_stew_stars", stew.quality)
		if not rehearsal:
			Game.crafts.grant(Crafts.COOKING, STEW_XP, Crafts.share_of_stars(stew.quality),
					_stock.global_position + Vector3.UP * 0.7)
		# The pot's bubble names the dish, gold only if the moment was caught.
		_feel.show_done(stew, PanFeel.DONE_COLOUR if _has(&"home_supper_missed") else PanFeel.GOLD)
		await _nell_says_it()
		_state.set_flag(&"home_supper_served")
		_dinner = Dinner.new()
		_dinner.rehearsal = rehearsal
		if rehearsal:
			_dinner.song_learned.connect(_state.set_flag.bind(&"home_grans_song"))
		add_child(_dinner)
		_dinner.serve(get_parent() as Node3D, player)
		if rehearsal:
			_adding = false
		if _eating.stream != null:
			_eating.play(0.0)
		return
	var thyme: bool = _has(&"home_supper_fish_in")
	var wanted: Item = THYME if thyme else FILLET
	if rehearsal:
		for index: int in Toolbar.SLOT_COUNT:
			var held: ItemInstance = player.toolbar.get_item(index)
			if held != null and held.item.id == wanted.id:
				player.toolbar.select(index)
				break
		if not _is_selected(wanted):
			return
	if not _is_ready(wanted):
		if thyme:
			_find_thyme_again()
		return
	var food: ItemInstance = null
	if _is_selected(wanted):
		food = player.toolbar.take_item(player.toolbar.selected_index)
	elif thyme:
		food = ItemInstance.new(THYME)
	else:
		food = _fillet_on_board()
		if food != null:
			board.slot.get_item().contents.remove_item(food)
	if food == null:
		return
	_adding = true
	_refresh()
	if thyme:
		await _hands.add(player, food)
	else:
		await _hands.drop_in(player, food)
	pot.add_item(food)
	_adding = false
	_state.set_flag(&"home_supper_thyme_in" if thyme else &"home_supper_fish_in")


# Nell's line over the pot, by how the stew came out (supper_serve.dlg).
# Returns once she has finished it (or after the cap), so the table scene
# starts in silence.
func _nell_says_it() -> void:
	var nell: Crewmate = get_node_or_null(^"../../Islanders/Neighbours/Nell") as Crewmate
	var tree: DialogueTree = DialogueLibrary.find(&"supper_serve")
	var lines: Array[DialogueStep] = []
	if nell != null and nell.head != null and tree != null:
		lines = RemarkPlayback.lines_of(Remark.from_section(tree, &"start"), _state)
	if lines.is_empty():
		await get_tree().create_timer(SERVE_SECONDS, false).timeout
		return
	var finished: Array[int] = [0]
	nell.head.said.connect(func(_line: String) -> void: finished[0] += 1)
	for line: DialogueStep in lines:
		nell.head.say(line.text, Speaker.style_for(line.tag))
	var cap: SceneTreeTimer = get_tree().create_timer(SERVE_CAP_SECONDS, false)
	while finished[0] < lines.size() and cap.time_left > 0.0:
		await get_tree().process_frame


func _ready_to_serve(_moment: GoldenMoment) -> void:
	_state.set_flag(&"home_supper_ready")


func _missed(_moment: GoldenMoment) -> void:
	_state.set_flag(&"home_supper_missed")
