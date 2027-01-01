@tool
class_name HookLine
extends Node3D
## A cargo line you can ride (#873): take hold of the hook at the top, slide
## down, and let go whenever you like, keeping your speed. Food can be hung on
## the hook and sent down instead.
##
## Move the Top and Bottom markers in the editor to change where it runs.

signal ridden
signal let_go(at: Vector3)

enum State { READY, RIDING, SLIDING, WAITING, RETURNING }

const GROUP: StringName = &"hook_lines"
const HANDLE: PackedScene = preload("res://assets/placeholder/home_props/line_handle.glb")
## Paler than other rope, to be seen against leaves and sea.
const PALE: Color = Color("e8d4a8")
const SHADED: Color = Color("8a6440")
## It slows for the bottom, so letting go there doesn't throw you off the far side:
## metres a second at the end, and a second lost each second on the way.
const END_SPEED: float = 5.0
const BRAKE: float = 14.0
## The furthest along you can join it from below.
const LAST_JOIN: float = 0.88
## How far below the line your feet hang, and the food does, in metres.
const HANG: float = 1.95
## The handle waits this far down from the top, clear of the post, in metres.
const REST: float = 0.9
## How far below the line the handle's bar is, in metres.
const BAR: float = 0.53
const FOOD_HANG: float = 0.75
const GRAVITY: float = 9.8
## You can't let go in the same breath as taking hold.
const HOLD_SECONDS: float = 0.25
## How fat the rope is, and how far a rider or some food pulls it down, in metres.
const ROPE: float = 0.045
const RIDER_DIP: float = 0.55
const FOOD_DIP: float = 0.1
## How the rope springs under a weight, and back when it goes.
const SPRING: float = 160.0
const SPRING_LOSS: float = 7.5
## The most a hard arrival swings a rider, in metres per second.
const JOIN_SWING: float = 4.0

@export var top: Marker3D
@export var bottom: Marker3D
@export var reach: Interactable3D
## How far the middle hangs below a straight line, in metres.
@export var sag: float = 1.0
@export var start_speed: float = 4.5
@export var top_speed: float = 17.0
## How fast food slides: slow enough for a crab to follow.
@export var food_speed: float = 3.2
@export var return_speed: float = 14.0
## How long food hangs at the bottom before it drops, in seconds.
@export var drop_seconds: float = 6.0
## Whether food can be hung on the hook and sent down. What hangs there isn't saved, so
## only turn it on where that doesn't matter.
@export var carries_food: bool = true
## A story flag that takes the handle in for the night. Empty is never.
@export var closed_by: StringName = &""
## Lets the rider swing under the hook, and hand over to a launcher (#1141). Empty, they
## hang straight down.
@export var swing: SwingFeel = null

var state: State = State.READY
## How far along the line the hook is, 0 at the top and 1 at the bottom.
var along: float = 0.0
## Metres a second, down the line.
var pace: float = 0.0
var hung: ItemInstance = null

var _controls: int = 0
var _rider: Player3D = null
var _held_at: Vector3 = Vector3.ZERO
var _from: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _hook: Node3D = null
var _food: Node3D = null
var _smell: Smell = null
var _rope: RopeLine = null
var _dip_pace: float = 0.0
var _weight: ChainSwing = null
var _ahead: Vector3 = Vector3.FORWARD


func _ready() -> void:
	add_to_group(GROUP)
	_rope = RopeLine.new()
	_rope.radius = ROPE
	_rope.paint(PALE, SHADED)
	_rope.seed_value = global_position.x + top.global_position.x
	add_child(_rope)
	_string_up()
	# Again once posts that sit themselves on the ground have done it.
	_string_up.call_deferred()
	if Engine.is_editor_hint():
		return
	add_to_group(HomeKeeper.BUSY)
	_make_hook()
	reach.describe_interact = _interact_text
	reach.describe_use = _use_text
	reach.interacted.connect(_on_interacted)
	reach.used.connect(_on_used)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_string_up()
	elif _hook != null:
		_hook.visible = is_open() or state != State.READY
		_hook.global_position = point(maxf(along, REST / length()))
		# Square on to the line, so its wheel runs along it.
		_hook.look_at(_hook.global_position + direction(along).slide(Vector3.UP))
		if _weight != null:
			# The bar hangs the way the rider does.
			_hook.global_basis = Basis(Quaternion(Vector3.UP, _weight.up())) * _hook.global_basis


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	_weigh_down(delta)
	match state:
		State.RIDING:
			_ride(delta)
			# Riding the line past people, they watch you go (#949).
			if state == State.RIDING:
				Commotion.flying(get_tree(), _rider.global_position, direction(along) * pace)
		State.SLIDING:
			along = minf(1.0, along + food_speed * delta / length())
			if along >= 1.0:
				_enter(State.WAITING)
		State.WAITING:
			if hung == null:
				_enter(State.RETURNING)
			elif _time >= drop_seconds:
				var dropped: ItemInstance = hung
				var at: Vector3 = _food.global_position
				_clear_hook()
				ThrownFood.throw(get_parent(), at, Vector3.ZERO, dropped)
				_enter(State.RETURNING)
		State.RETURNING:
			along = maxf(0.0, along - return_speed * delta / length())
			if along <= 0.0:
				_enter(State.READY)


func _exit_tree() -> void:
	if state == State.RIDING:
		_free_rider()


## Where the line is, [param at] of the way down it, as it hangs in the wind now.
func point(at: float) -> Vector3:
	return _rope.point(at)


## Which way it runs there, downhill.
func direction(at: float) -> Vector3:
	return (point(minf(1.0, at + 0.01)) - point(maxf(0.0, at - 0.01))).normalized()


func length() -> float:
	return maxf(0.1, top.global_position.distance_to(bottom.global_position))


func is_ridden() -> bool:
	return state == State.RIDING


## Whether [param player] is the one riding, on a line that lets them swing.
func is_carrying(player: Player3D) -> bool:
	return swing != null and is_ridden() and _rider == player


## The middle of the bar, for a launcher's hook to hold.
func bar() -> Vector3:
	# Where it's drawn, not where the last tick put it, or the hook runs ahead of it.
	var drawn: Transform3D = _hook.get_global_transform_interpolated()
	return drawn.origin - drawn.basis.y.normalized() * BAR


## Which way the rider's body lies, from feet to hands.
func lean_of_rider() -> Vector3:
	return _weight.up() if _weight != null else Vector3.UP


## Gives the rider up to a launcher's hook. Returns how fast they were going.
func hand_off() -> Vector3:
	var speed: Vector3 = _weight.velocity
	_free_rider(false)
	_enter(State.RETURNING)
	return speed


## You can't save in mid-air.
func is_busy() -> bool:
	return is_ridden()


## Whether the handle is out to be used.
func is_open() -> bool:
	return closed_by.is_empty() or not Game.dialogue.is_set(closed_by)


## Whether somebody could join it part way along, with a hook of their own.
func can_join() -> bool:
	return is_open() and state in [State.READY, State.RETURNING] and hung == null


## Takes hold and goes, from the top or [param from] of the way down, already
## moving at [param speed]. Returns whether [param player] could.
func ride(player: Player3D, from: float = 0.0, speed: float = 0.0) -> bool:
	if not can_join() or (state != State.READY and from <= 0.0) or hung != null or not player.controls_enabled:
		return false
	_rider = player
	_from = player.global_position
	_held_at = _from
	along = from
	pace = clampf(speed, start_speed, top_speed)
	if swing != null:
		# However hard they came in, only so much of it goes into the swing.
		var going: Vector3 = direction(along) * pace if from > 0.0 else Vector3.ZERO
		_weight = ChainSwing.new(swing, _from,
				going + (player.velocity - going).limit_length(JOIN_SWING), point(along))
		_ahead = player.facing.slide(Vector3.UP).normalized()
	player.reset_motion()
	_controls = player.take_controls()
	# The line moves the player from here, not the ground.
	player.set_physics_process(false)
	_enter(State.RIDING)
	# With the launchers, a hook on the bar takes the weight: [Grapple] poses that.
	_pose(0.0 if _has_launchers() else 1.0)
	var detector: InteractionDetector3D = _detector()
	if detector != null:
		detector.set_busy("" if _has_launchers() else "Let go", "")
	ridden.emit()
	return true


## Lets go, keeping [param share] of the speed. Does nothing if nobody's on it.
func release(share: float = 1.0, hop: float = 4.0) -> void:
	if state != State.RIDING:
		return
	var player: Player3D = _rider
	var speed: Vector3 = direction(along).slide(Vector3.UP).normalized() * pace * share
	if _weight != null:
		speed = _weight.velocity.slide(Vector3.UP) * share
		hop += maxf(0.0, _weight.velocity.y) * share
	_free_rider()
	player.launch(speed + Vector3.UP * hop)
	let_go.emit(player.global_position)
	_enter(State.RETURNING)


## Hangs [param item] on the waiting hook. Returns whether it could.
func hang(item: ItemInstance) -> bool:
	if not carries_food or state != State.READY or hung != null or item == null:
		return false
	hung = item
	_food = Smell.show_food(item)
	_food.position = Vector3.DOWN * FOOD_HANG
	_hook.add_child(_food)
	_smell = Smell.on(_food, item)
	_smell.taken.connect(_clear_hook)
	return true


## Sends the hung food down.
func send() -> bool:
	if state != State.READY or hung == null:
		return false
	_enter(State.SLIDING)
	return true


func _ride(delta: float) -> void:
	# A defeat or a scene moved them: they aren't on the line any more.
	if not is_instance_valid(_rider) or _rider.global_position.distance_to(_held_at) > 3.0:
		if is_instance_valid(_rider):
			_free_rider()
		_enter(State.RETURNING)
		return
	if not _rider.holds_controls(_controls):
		# A conversation or a scene wants them.
		release(0.0, 0.0)
		return
	var down: Vector3 = direction(along)
	pace = clampf(pace - down.y * GRAVITY * delta, start_speed, top_speed)
	var left: float = (1.0 - along) * length()
	var ending: float = swing.line_end_speed if swing != null else END_SPEED
	pace = minf(pace, sqrt(ending * ending + 2.0 * BRAKE * left))
	along = minf(1.0, along + pace * delta / length())
	# Swing in under the hook from wherever you took hold.
	if _weight != null:
		_weight.step(point(along), swing.line_length if _has_launchers() else HANG, Vector3.ZERO, swing.line_damping, delta)
		_held_at = _weight.at
		_rider.global_position = _held_at
		var turn: float = _ahead.signed_angle_to(down.slide(Vector3.UP), Vector3.UP)
		_ahead = _ahead.rotated(Vector3.UP, turn * (1.0 - exp(-10.0 * delta)))
		ChainSwing.lean(_rider.get_node(^"Model") as Node3D, _weight.up(), _ahead, 16.0, delta)
	else:
		_held_at = _from.lerp(point(along) + Vector3.DOWN * HANG, smoothstep(0.0, 0.25, _time))
		_rider.global_position = _held_at
		_rider.face_towards(_held_at + down)
	if along >= 0.99:
		release(0.5 if _weight == null else 0.9, 3.0 if _weight == null else 1.5)
	elif _time >= HOLD_SECONDS and (Input.is_action_just_pressed("jump")
			or (Input.is_action_just_pressed("interact") and not _has_launchers())):
		release()


# Then the interact button aims, and only jumping lets go.
func _has_launchers() -> bool:
	var tool: HandTool = _rider.toolbar.selected_tool()
	return swing != null and tool != null and tool.id == Grapple.TOOL.id


func _free_rider(stand_up: bool = true) -> void:
	_pose(0.0)
	if _weight != null and stand_up:
		ChainSwing.stand_up(_rider.get_node(^"Model") as Node3D)
	_weight = null
	var detector: InteractionDetector3D = _detector()
	if detector != null:
		detector.clear_busy()
	_rider.set_physics_process(true)
	_rider.give_back_controls(_controls)
	_rider = null


func _enter(next: State) -> void:
	state = next
	_time = 0.0


func _detector() -> InteractionDetector3D:
	return _rider.get_node_or_null("InteractionDetector") as InteractionDetector3D


func _pose(arms: float) -> void:
	var model: CharacterModel = _rider.get_node_or_null("Model/Character") as CharacterModel
	if model != null:
		model.hold_up = arms


func _interact_text(_player: Player3D) -> String:
	if state != State.READY or not is_open():
		return ""
	return "Ride the line" if hung == null else "Send it down"


func _use_text(player: Player3D) -> String:
	var held: ItemInstance = player.toolbar.top()
	if not carries_food or not is_open() or state != State.READY or hung != null \
			or held == null or held.is_vessel():
		return ""
	return "Hang %s on the hook" % held.item.display_name


func _on_interacted(player: Player3D) -> void:
	if hung != null:
		send()
	else:
		ride(player)


func _on_used(player: Player3D) -> void:
	if not _use_text(player).is_empty():
		hang(player.toolbar.take_top())


func _clear_hook() -> void:
	hung = null
	if is_instance_valid(_food):
		_food.queue_free()
	_food = null
	_smell = null


func _make_hook() -> void:
	var handle: PaintedModel = PaintedModel.new()
	handle.model = HANDLE
	_hook = handle
	add_child(_hook)


func _string_up() -> void:
	if top != null and bottom != null and is_inside_tree():
		_rope.lay(top.global_position, bottom.global_position, sag, sag)


# The rope gives under whatever hangs on it, and twangs when it's let go.
func _weigh_down(delta: float) -> void:
	var weight: float = 0.0
	if state == State.RIDING:
		weight = RIDER_DIP
	elif hung != null:
		weight = FOOD_DIP
	if weight > 0.0:
		_rope.dip_at = clampf(along, 0.02, 0.98)
		# Less give near the masts.
		weight *= 4.0 * along * (1.0 - along)
	_dip_pace += ((weight - _rope.dip) * SPRING - _dip_pace * SPRING_LOSS) * delta
	_rope.dip += _dip_pace * delta
