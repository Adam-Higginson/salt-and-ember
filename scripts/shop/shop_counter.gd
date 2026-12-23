@tool
class_name ShopCounter
extends Node3D
## A shop counter you put in a scene (#shops): drag in
## [code]scenes/story/shop_counter.tscn[/code], give it a [Shop] (a file in
## [code]data/shops[/code]) and move it where the shopkeeper stands. Facing it,
## Interact opens the shop. On your first visit the shop's greeting plays
## first, if it has one.
##
## The shop itself is the things standing on its counter (#843): the
## [ShopGood]s under [member shopfront]. The player looks along them from the
## child camera [code]View[/code] and picks one up ([ShopDisplay]). There is no
## list to fall back on, so everything the shop sells or buys needs a place; a
## yellow triangle says what is missing. Every rule is in the [ShopSession]. Its
## child [code]Reach[/code] is the [Interactable3D] the player's detector finds;
## [member reach_size] sizes it as the game starts.

## Emitted when the player steps up to the counter.
signal opened

## The group every counter is in, so the goods on it can tell it they changed.
const GROUP: StringName = &"shop_counters"

## The shop it runs: a file in data/shops.
@export var shop: Shop:
	set(value):
		shop = value
		update_configuration_warnings()
## The node its [ShopGood]s are under: the counter, shelves and trays. Empty
## looks under this node.
@export var shopfront: Node3D:
	set(value):
		shopfront = value
		update_configuration_warnings()
## What the prompt says: "Browse the shelves".
@export var prompt: String = "Browse the shelves"
## The box, in metres, you face to use it, centred on this node.
@export var reach_size: Vector3 = Vector3(2.4, 1.8, 1.6)
## How high above this node the focus arrow floats, in metres.
@export var arrow_height: float = 1.2

## What the shop remembers. Tests set their own; otherwise [code]Game.dialogue[/code].
var dialogue: DialogueState = null
## The purse. Tests set their own; otherwise [code]Game.pockets[/code].
var pockets: Pockets = null

## Who keeps the shop: says the greeting, and can be talked to at the counter.
var keeper: Crewmate
## The counter as the customer sees it.
var display: ShopDisplay = null

var _reach: Interactable3D = null
var _player: Player3D = null


func _ready() -> void:
	add_to_group(GROUP)
	if Engine.is_editor_hint():
		return
	add_to_group(HomeKeeper.BUSY)
	_reach = $Reach as Interactable3D
	var holder: CollisionShape3D = get_node_or_null(^"Reach/Shape") as CollisionShape3D
	if holder != null:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = reach_size
		holder.shape = box
	_reach.focus_height = arrow_height
	_reach.interacted.connect(visit)
	_reach.describe_interact = func(_player_in: Player3D) -> String: return prompt
	display = ShopDisplay.new()
	add_child(display)
	# The goods may be ready after this node.
	_set_out.call_deferred()


## Whether a customer is browsing or inspecting a purchase.
func is_open() -> bool:
	return display != null and display.visible


## An open shop stops you saving: what you're holding up isn't yours yet.
func is_busy() -> bool:
	return is_open()


## The customer's view of the counter: select View in the scene and tick
## Preview to see it.
func view() -> Camera3D:
	return get_node_or_null(^"View") as Camera3D


## The places on the counter for [param item]: those it's sold from, or those
## the player's own is put on ([param from_player]).
func goods_for(item: StringName, from_player: bool) -> Array[ShopGood]:
	var found: Array[ShopGood] = []
	for good: ShopGood in _goods():
		if good.item == item and good.from_player == from_player:
			found.append(good)
	return found


## The visit: the shop's errand if there is one, or the greeting the first time
## and then the counter. Returns false when
## there's no shop, a conversation is on, or it's open already.
func visit(player: Player3D) -> bool:
	if shop == null or view() == null or is_open():
		return false
	if not _reach.enabled or get_tree().paused:
		return false
	var conversation: Conversation = get_tree().get_first_node_in_group(
			Conversation.GROUP) as Conversation
	if conversation != null and conversation.is_active():
		return false
	_player = player
	if conversation != null and shop.has_errand(_state()):
		if shop.errand_opens:
			conversation.ended.connect(_open_after_greeting, CONNECT_ONE_SHOT)
		if conversation.begin(shop.errand, player, keeper):
			# You've met now: no welcome the next time.
			_state().set_flag(Shop.met_flag(shop.id))
			return true
		if shop.errand_opens:
			conversation.ended.disconnect(_open_after_greeting)
	if _should_greet(conversation):
		conversation.ended.connect(_open_after_greeting, CONNECT_ONE_SHOT)
		if conversation.begin(shop.greeting, player, keeper):
			_state().set_flag(Shop.met_flag(shop.id))
			return true
		conversation.ended.disconnect(_open_after_greeting)
	_open()
	return true


## What the editor shows beside the node.
func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = PackedStringArray()
	if shop == null:
		warnings.append("Give it a shop: a file from data/shops.")
		return warnings
	for why: String in shop.problems(StoryRegistry.load_default()):
		warnings.append("%s." % why)
	warnings.append_array(_missing())
	return warnings


# What the shop trades in that isn't on the counter, and the other way round.
func _missing() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if view() == null:
		found.append("It needs a Camera3D child called View: what the customer sees.")
	for row: ShopStock in shop.stock:
		if row == null:
			continue
		var places: int = goods_for(row.item, false).size()
		if places < maxi(1, row.stock_count):
			found.append("It sells %d '%s' but %d stand on the counter: add a ShopGood for each."
					% [maxi(1, row.stock_count), row.item, places])
	for want: ShopWant in shop.wants:
		if want != null and goods_for(want.item, true).is_empty():
			found.append(("It buys '%s' but has no spot for the player's: add a ShopGood with"
					+ " From Player on.") % want.item)
	for good: ShopGood in _goods():
		if good.from_player and shop.want_for(good.item) == null:
			found.append("%s: the shop doesn't buy '%s'." % [good.name, good.item])
		elif not good.from_player and shop.row_for(good.item) == null:
			found.append("%s: the shop doesn't sell '%s'." % [good.name, good.item])
	return found


func _goods() -> Array[ShopGood]:
	var found: Array[ShopGood] = []
	var under: Node3D = shopfront if shopfront != null else self
	for node: Node in under.find_children("*", "Node3D", true, false):
		var good: ShopGood = node as ShopGood
		if good != null:
			found.append(good)
	return found


func _set_out() -> void:
	if shop != null and view() != null:
		display.set_out(self, _state())


func _should_greet(conversation: Conversation) -> bool:
	if conversation == null or shop.greeting == &"":
		return false
	var state: DialogueState = _state()
	# Jo has news even if we shopped here before the fleet arrived.
	if shop.greeting == &"home_shops" and state.is_set(&"home_bedtime") \
			and not state.is_set(&"home_twins_asleep"):
		return not state.is_set(&"talked.home_shops.after_vale")
	return not state.is_set(Shop.met_flag(shop.id))


func _open_after_greeting(_tree_id: StringName) -> void:
	_open()


func _open() -> void:
	_set_out()
	var session: ShopSession = ShopSession.new(shop, _state(), _purse())
	session.player = _player
	session.tree = get_tree()
	display.open(session)
	opened.emit()


func _state() -> DialogueState:
	return dialogue if dialogue != null else Game.dialogue


func _purse() -> Pockets:
	return pockets if pockets != null else Game.pockets
