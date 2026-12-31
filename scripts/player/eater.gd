class_name Eater
extends Node
## Eating and drinking what you cooked, to get hearts back (#950). With a
## flask or jar in hand, Use stops you where you stand for a moment, and the
## hearts come at the end of it. A blow, a dodge or a jump breaks it off and
## you still have the food, so what it costs in a fight is the time.
##
## It holds the rules and the timing. What it looks and sounds like listens
## to the signals.

## Emitted as you lift it, with what's inside.
signal began(food: ItemInstance)
## Emitted at the moment the warmth lands, with the half-hearts it gave.
signal healed(halves: int)
## The actual portion, once, only after the interruptible part is over.
signal swallowed(food: ItemInstance)
## Emitted when it's over: [param finished] is false if it was broken off
## before it healed.
signal ended(finished: bool)

## Half-hearts for one, two and three stars. Three fills every heart.
const BY_STARS: Array[int] = [2, 4]

## The body's clip for it.
@export var clip: StringName = &"Drink_Flask"
## How long it takes in all, and how far in the hearts come back, in seconds.
@export var seconds: float = 1.47
@export var heal_at: float = 1.0
## When the cork comes out in the clip, when the hand closes over it at the hip, and
## when the flask is behind the hip and let go of.
@export var cork_at: float = 0.26
@export var pocket_at: float = 1.12
@export var stow_at: float = 1.385
## When the eyes are shut, savouring it, and how long the lids take.
@export var eyes_shut: Vector2 = Vector2(0.55, 1.02)
@export var lid_seconds: float = 0.09
## How long the body takes to stand easy again when nothing else has it.
@export var let_down: float = 0.18

var _food: ItemInstance = null
var _gone: float = 0.0
var _has_healed: bool = false
var _is_uncorked: bool = false
# How far the drink has shut the eyes.
var _lids: float = 0.0

@onready var _player: Player3D = get_parent() as Player3D
@onready var _duellist: Duellist = $"../Duellist"
@onready var _character: CharacterModel = get_node_or_null(^"../Model/Character") as CharacterModel
@onready var _carried: CarriedStack3D = get_node_or_null(^"../CarriedStack") as CarriedStack3D


func _ready() -> void:
	_duellist.hurt.connect(func(_halves: int) -> void: stop())
	_duellist.pan_raised.connect(stop)
	_player.dodged.connect(func(_move: DodgeMove) -> void: stop())
	_player.jumped.connect(stop)
	_player.toolbar.changed.connect(_on_toolbar_changed)


func _process(delta: float) -> void:
	var shut: bool = is_eating() and _gone >= eyes_shut.x and _gone < eyes_shut.y
	if not shut and _lids <= 0.0:
		return
	_lids = move_toward(_lids, 1.0 if shut else 0.0, delta / lid_seconds)
	var face: ShapeFace = _character.get_node_or_null(^"Face") as ShapeFace \
			if _character != null else null
	if face != null:
		face.closed_amount = smoothstep(0.0, 1.0, _lids)


func _physics_process(delta: float) -> void:
	if not is_eating():
		return
	if not _player.controls_enabled:
		stop()
		return
	_gone += delta
	if not _is_uncorked and _gone >= cork_at:
		_is_uncorked = true
		if _carried != null:
			_carried.uncork(true)
	elif _is_uncorked and _gone >= pocket_at and _carried != null:
		_carried.pocket_cork()
	if _gone >= stow_at and _carried != null:
		_carried.stow()
	if not _has_healed and _gone >= heal_at:
		_swallow()
	if _gone >= seconds:
		_finish(true)


## Whether [param item] is something you eat from yourself.
static func is_eaten_from(item: Item) -> bool:
	return item.vessel_shape in [Item.VesselShape.FLASK, Item.VesselShape.JAR]


## How many half-hearts [param food] gives someone with [param most] in all.
static func halves_from(food: ItemInstance, most: int) -> int:
	if food.preparation != &"":
		return food.strength if food.preparation == &"soup" else 0
	if food.item.heals_fully or food.quality > BY_STARS.size():
		return most
	return BY_STARS[food.quality - 1]


## The dish in the flask or jar in hand, or null. Only what somebody cooked does you good.
func food_in_hand() -> ItemInstance:
	var held: ItemInstance = _player.toolbar.top()
	if held == null or not is_eaten_from(held.item):
		return null
	var inside: Array[ItemInstance] = held.contents.get_contents()
	if inside.is_empty() or not Catalog.load_default().is_dish(inside[0].item):
		return null
	return inside[0]


func has_food_in_hand() -> bool:
	return food_in_hand() != null


func is_eating() -> bool:
	return _food != null


## How far through it you are, from 0 to 1 (0 when you aren't).
func progress() -> float:
	return clampf(_gone / seconds, 0.0, 1.0) if is_eating() else 0.0


## Whether Use would start it now: hurt, on your feet and free to.
func can_eat() -> bool:
	var food: ItemInstance = food_in_hand()
	return food != null and not is_eating() \
			and (food.preparation != &"" or not _duellist.hearts.is_full()) \
			and not _duellist.is_down and not _duellist.combo.is_cutting() \
			and _player.can_dodge()


## What Use would do with what's in hand, or "".
func prompt() -> String:
	if not can_eat():
		return ""
	return "Drink" if food_in_hand().item.liquid else "Eat"


## Whether Use is the knife's, whatever's in hand: a story's fight, with no hearts to
## get back.
func gives_way_to_knife() -> bool:
	return _duellist.is_in_story_duel() and _duellist.hearts.is_full() \
			and (not has_food_in_hand() or food_in_hand().preparation == &"")


## Lifts it. Returns whether it started.
func begin() -> bool:
	if not can_eat():
		return false
	_food = food_in_hand()
	_gone = 0.0
	_has_healed = false
	_duellist.combo.reset()
	if _character != null:
		_character.act(clip, 0.0, 0.0, seconds, CharacterModel.Pose.IDLE, 0.12)
	if _carried != null:
		_carried.begin_drink()
	began.emit(_food)
	return true


## Breaks it off. Whatever hasn't been swallowed is still there.
func stop() -> void:
	if is_eating():
		_finish(_has_healed)


func _swallow() -> void:
	_has_healed = true
	var halves: int = halves_from(_food, _duellist.hearts.max_halves)
	var before: int = _duellist.hearts.halves
	_player.toolbar.top().contents.remove_item(_food)
	_duellist.hearts.heal(halves)
	swallowed.emit(_food)
	healed.emit(_duellist.hearts.halves - before)


func _finish(finished: bool) -> void:
	_food = null
	if _character != null:
		_character.stop_acting(clip, let_down)
	_is_uncorked = false
	# The knife comes back to hand, unless you've already chosen something else.
	var held: ItemInstance = _player.toolbar.top()
	if finished and held != null and is_eaten_from(held.item):
		_player.toolbar.select_knife()
	if _carried != null:
		_carried.end_drink()
	ended.emit(finished)


# Changing what you hold puts it down.
func _on_toolbar_changed() -> void:
	var held: ItemInstance = _player.toolbar.top()
	if is_eating() and (held == null or not is_eaten_from(held.item) \
			or not _has_healed and food_in_hand() != _food):
		stop()
