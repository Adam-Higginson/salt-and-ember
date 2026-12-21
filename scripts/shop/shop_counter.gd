@tool
class_name ShopCounter
extends Node3D
## A shop counter you put in a scene (#shops): drag in
## [code]scenes/story/shop_counter.tscn[/code], give it a [Shop] (a file in
## [code]data/shops[/code]) and move it where the shopkeeper stands. Facing it,
## Interact opens the shop. On your first visit the shop's greeting plays
## first, if it has one.
##
## It connects the player to a [ShopSession] through the goods or a [ShopPanel]. Every rule
## is in the session. Its child [code]Reach[/code] is the [Interactable3D] the
## player's detector finds; [member reach_size] sizes it as the game starts.

## Emitted when the shop window opens.
signal opened

const FishDisplay = preload("res://scripts/shop/fish_display.gd")

## The shop it runs: a file in data/shops.
@export var shop: Shop:
	set(value):
		shop = value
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

## Optional speaker for the greeting.
var keeper: Crewmate
## At the fishmonger the stock itself replaces the shop window.
var display: FishDisplay

var _reach: Interactable3D = null
var _panel: ShopPanel = null
var _player: Player3D = null


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_reach = $Reach as Interactable3D
	var holder: CollisionShape3D = get_node_or_null(^"Reach/Shape") as CollisionShape3D
	if holder != null:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = reach_size
		holder.shape = box
	_reach.focus_height = arrow_height
	_reach.interacted.connect(visit)
	_reach.describe_interact = func(_player_in: Player3D) -> String: return prompt


## Whether a customer is browsing or inspecting a purchase.
func is_open() -> bool:
	return display.visible if display != null else _panel != null and _panel.is_open()


## Only list-based shops create a window, on their first visit.
func panel() -> ShopPanel:
	return _panel


## The visit: the greeting the first time, then the window. Returns false when
## there's no shop, a conversation is on, or it's open already.
func visit(player: Player3D) -> bool:
	if shop == null or is_open():
		return false
	if display != null and (not _reach.enabled or get_tree().paused):
		return false
	var conversation: Conversation = get_tree().get_first_node_in_group(
			Conversation.GROUP) as Conversation
	if conversation != null and conversation.is_active():
		return false
	_player = player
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
	return warnings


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
	var session: ShopSession = ShopSession.new(shop, _state(), _purse())
	session.player = _player
	session.tree = get_tree()
	if display != null:
		display.open(session)
	else:
		if _panel == null:
			_panel = ShopPanel.new()
			add_child(_panel)
		_panel.open(session)
	opened.emit()


func _state() -> DialogueState:
	return dialogue if dialogue != null else Game.dialogue


func _purse() -> Pockets:
	return pockets if pockets != null else Game.pockets
