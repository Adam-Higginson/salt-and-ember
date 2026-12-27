class_name SoupPot
extends Node3D
## The pot on the lost ship's stove, with the food in a pile beside it (#1137). Face
## something in the pile and Interact drops it in; face the pot and Interact puts the lid
## on, and once it's done fills a bowl. Use takes the last thing back out. What makes what
## is [LampSoup]'s.
##
## All of it is seen from over the pot, with the lantern on the table beyond, so what he
## makes of it is in the picture.
##
## The water is in the pot already, and it never runs out of soup, so a bowl that's lost
## can be filled again.

## Emitted as [param food] goes in.
signal dropped_in(food: StringName)
## Emitted when the lid comes off, with what it turned out to be.
signal revealed(dish: Item)

const WATER: Item = preload("res://data/items/rainwater.tres")
const POT: Item = preload("res://data/items/saucepan.tres")
const BOWL: Item = preload("res://data/items/bowl.tres")
const FOODS: Dictionary[StringName, Item] = {
	&"tomato": preload("res://data/items/tomato.tres"),
	&"onion": preload("res://data/items/onion.tres"),
	&"chilli": preload("res://data/items/chilli.tres"),
}
const DISHES: Dictionary[StringName, Item] = {
	LampSoup.TOMATO_SOUP: preload("res://data/items/tomato_soup.tres"),
	LampSoup.SPICY_SOUP: preload("res://data/items/spicy_tomato_soup.tres"),
	LampSoup.DRAGON_SOUP: preload("res://data/items/dragon_soup.tres"),
	LampSoup.CHILLI_WATER: preload("res://data/items/chilli_water.tres"),
	LampSoup.ONION_BROTH: preload("res://data/items/onion_broth.tres"),
}
const PLOP: AudioStream = preload("res://assets/audio/water/pot_dip.wav")
## Every dish is as good as another: there's nothing to get wrong.
const STARS: int = 2
## Where each piece bobs in the pot, from its middle, in metres.
const BOBS: Array[Vector3] = [Vector3(-0.055, 0.0, 0.035), Vector3(0.06, 0.0, 0.03),
		Vector3(0.0, 0.0, -0.06)]
const LID_SECONDS: float = 0.35

## How long it cooks under the lid, in seconds, and how long you look at what it was.
@export var cook_seconds: float = 3.2
@export var look_seconds: float = 2.4
@export var chime: AudioStream
## What hangs in front of the pot when the camera leans in, put out of sight for it.
@export var in_the_way: Array[Node3D] = []:
	set(value):
		in_the_way = value
		if is_node_ready():
			_hands.in_the_way = value

## Whether there's any cooking to be done: off until he's hungry, and once he's fed.
var open: bool = false:
	set(value):
		open = value
		if is_node_ready():
			_set_reaches()

var soup: LampSoup = LampSoup.new()
## Whether you're at it: something in your hand, or watching the lid.
var busy: bool:
	get:
		return _hands.busy or _watching

var _under_the_lid: bool = false
var _watching: bool = false
## What's in the cook's hand, on its way from the pile.
var _in_hand: StringName = &""
var _piles: Dictionary[StringName, Interactable3D] = {}
var _look: Node3D
var _steam: CPUParticles3D
var _bubble: SpeechBubble3D
var _voice: AudioStreamPlayer3D
var _lid_off: Transform3D

@onready var _reach: Interactable3D = $Reach
@onready var _hands: HandCooking = $HandCooking
@onready var _lid: Node3D = $Lid
@onready var _over: Marker3D = $OverThePot


func _ready() -> void:
	_lid_off = _lid.transform
	_hands.in_the_way = in_the_way
	_piles = {&"tomato": $Tomatoes, &"onion": $Onion, &"chilli": $Chillies}
	for food: StringName in _piles:
		_lay_out(food)
	_steam = PanFeel.make_steam()
	add_child(_steam)
	_steam.position = Vector3.UP * 0.16
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 4.0
	_voice.max_polyphony = 3
	add_child(_voice)
	_bubble = SpeechBubble3D.new()
	_bubble.use_face(CookBubble.new())
	add_child(_bubble)
	_reach.interacted.connect(_on_interacted)
	_reach.describe_interact = _interact_words
	_reach.used.connect(func(_who: Player3D) -> void: take_back())
	_reach.tool_used.connect(func(_who: Player3D, _tool: HandTool) -> void: take_back())
	_reach.describe_use = func(_who: Player3D) -> String: return _take_back_words()
	_reach.describe_tool = func(_who: Player3D, _tool: HandTool) -> String: return _take_back_words()
	_draw()
	_set_reaches()
	Kept.join(self)


## For a save: what's in it, and whether it's done (see [Kept]).
func to_dict() -> Dictionary:
	return soup.to_dict()


func restore(data: Dictionary) -> void:
	_under_the_lid = false
	soup.restore(data)
	_draw()
	_set_reaches()


## Whether there's soup to be had.
func is_ready() -> bool:
	return soup.dish != &"" and not _under_the_lid


## Whether it's waiting for the lid.
func wants_lid() -> bool:
	return soup.can_cover()


## Puts one [param food] from the pile in the pot. Returns whether it went.
func drop_in(food: StringName) -> bool:
	if not soup.put_in(food):
		return false
	_draw()
	dropped_in.emit(food)
	return true


## Takes [param food] back out, or whatever went in last. Returns whether anything came out.
func take_back(food: StringName = &"") -> bool:
	if busy:
		return false
	var out: StringName = soup.take_back(food)
	if out == &"":
		return false
	_play(PLOP, -12.0, 1.4)
	_show_pile(out)
	_draw()
	return true


## Puts the lid on, and cooks it. Returns once it's off again. [param player] looks on.
func cover(player: Player3D = null) -> void:
	if not soup.can_cover():
		return
	soup.cover()
	_under_the_lid = true
	_set_reaches()
	_watch(player, true)
	var on: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	on.tween_property(_lid, ^"transform", _lid_on(), LID_SECONDS)
	await on.finished
	var gone: float = 0.0
	_steam.emitting = true
	_bubble.show_beside(_over)
	while gone < cook_seconds:
		await get_tree().process_frame
		# Loaded over, or she's been left.
		if not is_inside_tree() or not _under_the_lid:
			_watch(player, false)
			return
		gone += get_process_delta_time()
		_rattle(gone, gone / cook_seconds)
	_lift_the_lid()
	if player != null:
		await get_tree().create_timer(look_seconds, false).timeout
		_watch(player, false)


## The bowl of soup it gives.
func bowlful() -> ItemInstance:
	var bowl: ItemInstance = ItemInstance.new(BOWL)
	bowl.contents.add_item(ItemInstance.new(DISHES[soup.dish], STARS))
	return bowl


func _on_interacted(player: Player3D) -> void:
	if busy:
		return
	if soup.can_cover():
		player.reach_out()
		cover(player)
	elif is_ready() and not _has_a_bowl(player) and _has_room(player):
		await _hands.ladle(player, ItemModel.build(ItemInstance.new(BOWL)), DISHES[soup.dish].color)
		if is_instance_valid(player) and is_ready():
			player.arms.add(bowlful())


func _interact_words(player: Player3D) -> String:
	if busy:
		return ""
	if soup.can_cover():
		return "Put the lid on"
	if not is_ready() or _has_a_bowl(player):
		return ""
	return "Fill a bowl" if _has_room(player) else "No room to carry a bowl"


func _take_back_words() -> String:
	if busy or not soup.can_cover():
		return ""
	return "Take the %s back out" % _called(soup.inside()[-1])


func _pile_words(food: StringName) -> String:
	if busy or soup.dish != &"":
		return ""
	if soup.is_full():
		return "Take the %s back out" % _called(food) if food in soup.inside() \
				else "The pot's full"
	if soup.left(food) <= 0:
		return ""
	return "Drop in the %s" % _called(food) if soup.left(food) == 1 else "Drop in a %s" % _called(food)


func _called(food: StringName) -> String:
	return FOODS[food].display_name.to_lower()


# One at a time: you've had it in your hands since you filled it.
func _has_a_bowl(player: Player3D) -> bool:
	return player.toolbar.get_items().any(func(item: ItemInstance) -> bool:
			var held: ItemInstance = SupperTable.dish_of(item)
			return held != null and held.item.id == soup.dish)


func _has_room(player: Player3D) -> bool:
	return player.arms.has_room_for(ItemInstance.new(BOWL))


# ------------------------------------------------------------- how it looks

func _lay_out(food: StringName) -> void:
	var pile: Interactable3D = _piles[food]
	pile.describe_interact = func(_who: Player3D) -> String: return _pile_words(food)
	pile.interacted.connect(func(who: Player3D) -> void:
		if soup.is_full():
			take_back(food)
		else:
			_by_hand(who, food))
	for spot: Node3D in _spots(food):
		spot.add_child(ItemModel.food(FOODS[food], ItemModel.FOOD_SIZE))


# From the pile, over the pot and in, in your hand.
func _by_hand(player: Player3D, food: StringName) -> void:
	if busy or soup.left(food) <= 0:
		return
	_in_hand = food
	_show_pile(food)
	await _hands.drop_in(player, ItemInstance.new(FOODS[food]), drop_in.bind(food))


# The camera leans in over the pot while it cooks, or back out.
func _watch(player: Player3D, on: bool) -> void:
	if not is_instance_valid(player):
		return
	_watching = on
	player.controls_enabled = not on
	player.reset_motion()
	for thing: Node3D in in_the_way:
		thing.visible = not on
	if on:
		player.camera_rig.hold_shot(_hands.shot)
	else:
		player.camera_rig.release_shot()
		_bubble.hush()


func _spots(food: StringName) -> Array[Node3D]:
	var spots: Array[Node3D] = []
	for node: Node in _piles[food].get_children():
		if node is Marker3D:
			spots.append(node as Marker3D)
	return spots


func _show_pile(food: StringName) -> void:
	var spots: Array[Node3D] = _spots(food)
	for i: int in spots.size():
		spots[i].visible = i < soup.left(food) - int(food == _in_hand)


func _set_reaches() -> void:
	_reach.enabled = open and not _under_the_lid
	for food: StringName in _piles:
		_piles[food].enabled = open and soup.dish == &""


# The pot, its water or its soup, and what's bobbing in it.
func _draw() -> void:
	if _look != null:
		_look.hide()
		_look.queue_free()
	_look = ItemModel.build(ItemInstance.new(POT))
	add_child(_look)
	_in_hand = &""
	var done: bool = is_ready()
	_look.add_child(ItemModel.liquid_surface(POT, DISHES[soup.dish] if done else WATER))
	if not done:
		var there: Array[StringName] = soup.inside()
		for i: int in there.size():
			var piece: Node3D = ItemModel.food(FOODS[there[i]], ItemModel.FOOD_ON_VESSEL_SIZE)
			piece.position = BOBS[i] + Vector3.UP * (ItemModel.liquid_level(POT)
					- ItemModel.FOOD_ON_VESSEL_SIZE * ItemModel.SUNK_SHARE)
			_look.add_child(piece)
	for food: StringName in _piles:
		_show_pile(food)
	_steam.emitting = done
	if not _under_the_lid:
		_lid.transform = _lid_off


func _lid_on() -> Transform3D:
	return Transform3D(Basis(), Vector3.UP * _hands.rim)


# It jumps about more the nearer it is to done.
func _rattle(seconds: float, share: float) -> void:
	var hard: float = 0.25 + 0.75 * share
	_lid.transform = _lid_on()
	_lid.position.y += 0.018 * hard * absf(sin(seconds * 19.0))
	_lid.rotation = Vector3(sin(seconds * 23.0), 0.0, cos(seconds * 17.0)) * 0.07 * hard
	(_bubble.face() as CookBubble).show_cooking(share, "", CookBubble.WORDS, -1.0)
	_bubble.refit()


func _lift_the_lid() -> void:
	_under_the_lid = false
	var from: Transform3D = _lid.transform
	_draw()
	_lid.transform = from
	var off: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	off.tween_property(_lid, ^"position", from.origin + Vector3.UP * 0.35, 0.18)
	off.tween_property(_lid, ^"transform", _lid_off, 0.4)
	var dish: Item = DISHES[soup.dish]
	_play(chime, -9.0, 1.0)
	(_bubble.face() as CookBubble).show_cooking(1.0, dish.display_name, PanFeel.GOLD, -1.0)
	_bubble.refit()
	_set_reaches()
	revealed.emit(dish)


func _play(sound: AudioStream, db: float, pitch: float) -> void:
	if sound == null:
		return
	_voice.stream = sound
	_voice.volume_db = db
	_voice.pitch_scale = pitch
	_voice.play()
