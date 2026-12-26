class_name Toys
extends Node3D
## What the player can do with the playthings Jo sells (#908), held in the hand: wind up
## the clockwork crab and set it down, or let the kite up and reel it in. Everything else
## in hand belongs to [Thrower], [Grapple] or whatever's in front. They're put away once
## the twins are in bed.

const CRAB: StringName = &"clockwork_crab"
const KITE: StringName = &"kite"
## How far in front the crab is set down, in metres.
const REACH: float = 0.75
## How long the kite stays up once something's in the way, in seconds.
const COVERED: float = 0.8

@export var player: Player3D

var kite: Kite = null

var _covered: float = 0.0

@onready var _detector: InteractionDetector3D = \
		player.get_node(^"InteractionDetector") as InteractionDetector3D
@onready var _carried: CarriedStack3D = player.get_node_or_null(^"CarriedStack") as CarriedStack3D


func _ready() -> void:
	var others: Callable = _detector.describe_miss
	_detector.describe_miss = func(who: Player3D) -> String:
		var mine: String = prompt()
		return mine if not mine.is_empty() \
				else str(others.call(who)) if others.is_valid() else ""


func _unhandled_input(event: InputEvent) -> void:
	if PadPress.pressed(event, &"use_tool") and not prompt().is_empty() \
			and InteractionDetector3D.accepts_event(event, Input.mouse_mode):
		get_viewport().set_input_as_handled()
		use()


func _process(delta: float) -> void:
	if kite == null:
		return
	_covered = 0.0 if _has_sky() else _covered + delta
	if _in_hand() != KITE or _covered > COVERED or Game.dialogue.is_set(KitePost.ASLEEP):
		reel_in()
		return
	var held: Node3D = _carried.shown() if _carried != null else null
	kite.anchor = held.global_position if held != null and _carried.visible \
			else player.global_position + Vector3.UP * 1.3
	if held != null:
		held.visible = false


## What Use would do with what's in hand, or "" if that's not one of these.
func prompt() -> String:
	# In a fight the button is the knife's, whatever is in the hand.
	if not player.controls_enabled or _detector.duelling \
			or Game.dialogue.is_set(KitePost.ASLEEP):
		return ""
	if is_instance_valid(_detector.focused) \
			and not _detector.focused.use_prompt(player).is_empty():
		return ""
	match _in_hand():
		CRAB:
			return "Wind it up"
		KITE:
			if kite != null:
				return "Reel the kite in"
			return "Fly the kite" if _has_sky() else "No room to fly it here"
	return ""


func use() -> void:
	match _in_hand():
		CRAB:
			wind_up()
		KITE:
			if kite != null:
				reel_in()
			elif _has_sky():
				let_up()


## Winds up the crab in hand and sets it down. Returns it, or null without one.
func wind_up() -> ClockworkCrab:
	if _in_hand() != CRAB or not player.is_on_floor():
		return null
	var way: Vector3 = player.facing.slide(Vector3.UP).normalized()
	var at: Vector3 = player.global_position + way * REACH
	# Not into a wall, or over an edge.
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			player.global_position + Vector3.UP * 0.5, at + Vector3.UP * 0.5,
			ClockworkCrab.MASK, [player.get_rid()])
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if not space.intersect_ray(look).is_empty():
		at = player.global_position
	var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.8, ClockworkCrab.MASK, [player.get_rid()])
	var hit: Dictionary = space.intersect_ray(down)
	if hit.is_empty():
		at = player.global_position
	else:
		at = hit["position"]
	return ClockworkCrab.wind_up(player.get_parent(), at + Vector3.UP * 0.02, way,
			player.toolbar.take_top())


func let_up() -> void:
	kite = Kite.new()
	kite.anchor = player.global_position + Vector3.UP * 1.3
	_covered = 0.0
	add_child(kite)


func reel_in() -> void:
	if kite == null:
		return
	kite.queue_free()
	kite = null
	var held: Node3D = _carried.shown() if _carried != null else null
	if held != null:
		held.visible = true


func _in_hand() -> StringName:
	var held: ItemInstance = player.toolbar.top()
	return held.item.id if held != null else &""


func _has_sky() -> bool:
	return Kite.has_room(get_world_3d(), player.global_position + Vector3.UP * 1.6, 4.5, 10.0,
			[player.get_rid()])
