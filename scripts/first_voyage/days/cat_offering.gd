extends "res://scripts/first_voyage/days/chore.gd"
## Holding a fish out to the harbour cat, and stroking it once it lets you (#1240). You crouch,
## and it comes to you. Any step gets you up again, and until it has taken the fish nothing is
## spent.
##
## The scene is laid down in front of the twin each time, looking along -Z: where the cat comes
## to, where the fish hangs, and where the hand goes over its head.

const Belongings = preload("res://scripts/first_voyage/home_shelf/belongings.gd")
const HomeCat = preload("res://scripts/first_voyage/days/home_cat.gd")
const CROUCH: StringName = &"Crouch_Offer"
const GETS_DOWN: StringName = &"Crouch_Down"
const GETS_UP: StringName = &"Crouch_Rise"
const STROKING: StringName = &"Crouch_Stroke"
## What it would take from a hand, the one that costs you least first.
const FISH: Array[StringName] = [&"bait_pinch", &"herring", &"mackerel"]
## How near you can hold something out to it, and stroke it, in metres.
const NEAR: float = 2.4
const BESIDE: float = 1.7
## How long you take to get down and up, and how long before a step counts, in seconds.
const DOWN: float = 0.78
const UP: float = 0.65
## How long one pose takes to run on into the next, in seconds.
const RUNS_ON: float = 0.15
const DEAD_ZONE: float = 0.4
## When in its clip it has the fish, and when it has turned it down, in seconds.
const TAKES_AT: float = 1.94
## How long it is stroked before it has had enough for now, in seconds.
const STROKES: float = 7.0
## Where the hand starts on it, over its brow, and how far it goes from there, to the back of its
## head, in metres from the crown. Any further is out of reach.
const BROW: Vector3 = Vector3(0.0, 0.008, 0.045)
const ALONG: Vector3 = Vector3(0.0, 0.026, -0.095)
## How long a stroke takes, and how much of that the hand is on the way out. tools/anim/crouch_clips.py
## moves the shoulder and the chest to the same time.
const STROKE: float = 1.6
const GOING: float = 0.62
## How far the hand lifts off it on the way back, in metres, and turns with its neck, in degrees.
const LIFTS: float = 0.045
const TURNS: float = 18.0
## How far its head stands out of the straight way from brow to nape, in metres.
const ROUNDS: float = 0.01
## How fast the hand goes with the head under it.
const FOLLOWS: float = 12.0
## How far round to the side the view goes while you are down, in degrees, for your own back hides
## the cat, and how much clear room it wants there, in metres.
const ASIDE: float = 62.0
const ROOM: float = 3.0
## How long the view goes with the cat as it sets off to show you something, in seconds.
const SEES_IT_OFF: float = 2.5
## Following it you walk straight at it, and your own back would hide it. So the view is kept
## this far round from it, in degrees, while you come along, and this near, in metres.
const PAST_YOU: float = 24.0
const FOLLOWING: float = 12.0
## How thick what is in the hand is, in metres: a fish by the tail, a cat's head.
const TAIL: float = 0.008
const HEAD: float = 0.1
## How far the fingers close on it before it comes, and off it between strokes, and how fast.
const LOOSE: float = 0.3
const CLOSES: float = 14.0
## Anything longer than this is held by its tail, this much of it in the fist, in metres.
const LONG: float = 0.15
const GRIPPED: float = 0.05

## Whether the animals are yours to see to yet.
var is_open: Callable = func() -> bool: return true

var _player: Player3D
var _home: HomeCat
var _controls: int = 0
var _hold: HandClasp = null
var _shown: Node3D = null
var _offered: Item = null
# Which way the view looks while you are down. Nowhere, once you have turned it yourself.
var _view: Vector3 = Vector3.ZERO
var _seen_off: float = 0.0
# They were turning the view as they got down, which says nothing about the view they want there.
var _was_steering: bool = false
# They have turned it on the way home, and it is theirs for the rest of that walk.
var _is_their_view: bool = false
# Whether a turn they made before it set off is still counting.
var _is_old_turn: bool = false
var _is_stroking: bool = false
var _is_down: bool = false
# How much of getting up is left, in seconds.
var _rising: float = 0.0
var _was_waiting: bool = false
var _gone: float = 0.0
# The stick has been let go since you got down, so a push on it is meant.
var _is_let_go: bool = false
# Counts the crouches, so that what an earlier one set going knows it is over.
var _turn: int = 0

@onready var _cat_spot: Marker3D = $CatSpot
@onready var _stroke_spot: Marker3D = $StrokeSpot
@onready var _fish: Marker3D = $Fish
@onready var _palm: Marker3D = $Palm
@onready var _rustle: AudioStreamPlayer3D = $Rustle
@onready var _palm_rest: Vector3 = _palm.position
@onready var _palm_turn: Basis = _palm.basis


func _ready() -> void:
	set_physics_process(false)


func setup(player: Player3D, home: HomeCat) -> void:
	_player = player
	_home = home


func prompt() -> String:
	if is_busy or not is_open.call() or not _can_be_met():
		return ""
	var gap: float = away()
	if _would_stroke():
		return "Stroke the cat" if gap < BESIDE else ""
	var fish: Item = _in_the_bag()
	if fish != null and gap < NEAR:
		return "Hold out the %s" % fish.display_name.to_lower().trim_prefix("a ")
	return ""


func away() -> float:
	return _player.global_position.distance_to(_home.cat.global_position)


func use() -> void:
	if _would_stroke():
		_get_down(true)
	else:
		_offered = _in_the_bag()
		if _offered != null:
			_get_down(false)


func busy_prompt() -> String:
	return "%s   Get up" % InputGlyphs.name_of(&"back")


func take(event: InputEvent) -> void:
	if event.is_action_pressed(&"menu_back") or event.is_action_pressed(&"ui_cancel"):
		_get_up()


# It sees what is in the bag well before you can hold it out, and stays for it.
func _process(delta: float) -> void:
	if _home == null or is_busy:
		return
	_finish_rising(delta)
	_see_it_off(delta)
	_home.cat.is_hopeful = is_open.call() and not _home.is_fed() and away() < NEAR + 2.0 \
			and _in_the_bag() != null


func _physics_process(delta: float) -> void:
	_gone += delta
	if _hold != null:
		_hold.amount = smoothstep(0.0, DOWN, _gone)
	if not _is_down and _gone > DOWN - RUNS_ON:
		_is_down = true
		_pose(CROUCH, &"loop")
	_look_from_the_side(delta)
	var push: float = Input.get_vector(&"move_left", &"move_right", &"move_up",
			&"move_down").length()
	_is_let_go = _is_let_go or push < DEAD_ZONE * 0.5
	if _is_let_go and push > DEAD_ZONE:
		_get_up()
		return
	if _is_stroking:
		# From its brow back between its ears, and back again clear of it.
		var at: float = fposmod((_gone - DOWN) / STROKE, 1.0)
		var along: float = smoothstep(0.0, GOING, at) if at < GOING \
				else 1.0 - smoothstep(GOING, 1.0, at)
		var clear: float = sin(PI * maxf(0.0, (at - GOING) / (1.0 - GOING))) * LIFTS \
				+ sin(PI * along) * ROUNDS
		var head: Vector3 = to_local(_home.cat.top_of_its_head())
		_palm.position = _palm.position.lerp(head + BROW + ALONG * along + Vector3.UP * clear,
				1.0 - exp(-FOLLOWS * delta))
		if _hold != null:
			_hold.closed = lerpf(_hold.closed, LOOSE if at > GOING else 1.0,
					1.0 - exp(-CLOSES * delta))
		_palm.basis = Basis(Vector3.RIGHT, -deg_to_rad(TURNS) * along) * _palm_turn
		if _gone > STROKES:
			_get_up()


func _would_stroke() -> bool:
	return _home.trust.is_won() and (_home.is_waiting() or _home.is_fed() \
			or _in_the_bag() == null)


func _can_be_met() -> bool:
	return _home.cat.is_present() and _home.cat.mood in [Cat.Mood.SETTLED, Cat.Mood.WAITING] \
			and absf(_player.global_position.y - _home.cat.global_position.y) < 0.8


func _in_the_bag() -> Item:
	for fish: StringName in FISH:
		if Belongings.carried(_player, fish) > 0:
			return load("res://data/items/%s.tres" % fish) as Item
	return null


func _get_down(to_stroke: bool) -> void:
	is_busy = true
	_turn += 1
	_gone = 0.0
	_is_let_go = false
	_is_stroking = false
	_is_down = false
	_rising = 0.0
	_was_waiting = _home.is_waiting()
	_controls = _player.take_controls()
	_player.velocity = Vector3.ZERO
	_put_aside(true)
	var cat: Cat = _home.cat
	_player.face_towards(cat.global_position)
	var way: Vector3 = (cat.global_position - _player.global_position).slide(Vector3.UP)
	global_transform = Transform3D(Basis.looking_at(way.normalized()), _player.global_position)
	_view = _clear_side(way.normalized())
	_was_steering = _player.camera_rig != null and _player.camera_rig.is_steered()
	_rustle.play()
	var body: CharacterModel = _body()
	if body != null:
		body.direct(GETS_DOWN, &"hold", 0.0, RUNS_ON)
	if not to_stroke:
		_show_fish()
	_clasp(_palm if to_stroke else _fish, HEAD if to_stroke else TAIL)
	if _hold != null and to_stroke:
		_hold.closed = LOOSE
	set_physics_process(true)
	var spot: Transform3D = (_stroke_spot if to_stroke else _cat_spot).global_transform
	spot.origin.y = Footing.under(cat, spot.origin)
	cat.come_to(spot, (_stroke if to_stroke else _offer).bind(_turn))


func _offer(turn: int) -> void:
	if turn != _turn or not is_busy:
		_home.cat.let_go()
		return
	var cat: Cat = _home.cat
	if _home.is_fed():
		cat.show_held(&"turn_away", func() -> void:
			cat.let_go()
			_get_up_from(turn))
		return
	cat.show_held(&"take")
	await get_tree().create_timer(TAKES_AT, false).timeout
	if turn == _turn and is_busy:
		_it_takes_it()


func _it_takes_it() -> void:
	# The fish and the day go together, so no saved voyage has one without the other.
	if not Belongings.take(_player, _offered.id):
		_get_up()
		return
	_home.count()
	var cat: Cat = _home.cat
	var fish: Node3D = _shown
	_shown = null
	cat.carry(fish)
	_get_up(false)
	var eat: Callable = cat.eat_up.bind(_home.thank)
	if _home.trust.count() == 1:
		cat.take_it_away(_player.global_position, eat)
	else:
		eat.call()


func _stroke(turn: int) -> void:
	if turn != _turn or not is_busy:
		_home.cat.let_go()
		return
	_is_stroking = true
	_is_down = true
	_gone = DOWN
	_pose(STROKING, &"loop")
	_home.cat.be_held(&"stroked", _player.global_position)
	_home.cat.purr()


func _get_up_from(turn: int) -> void:
	if turn == _turn and is_busy:
		_get_up()


func _get_up(lets_go: bool = true) -> void:
	_turn += 1
	var was_stroked: bool = _is_stroking
	_is_stroking = false
	set_physics_process(false)
	if _hold != null:
		_hold.queue_free()
		_hold = null
	if _shown != null:
		_shown.queue_free()
		_shown = null
	_palm.position = _palm_rest
	_palm.basis = _palm_turn
	_rising = UP
	_rustle.play()
	_pose(GETS_UP, &"hold")
	_put_aside(false)
	_player.give_back_controls(_controls)
	is_busy = false
	if was_stroked:
		_home.greeted(_was_waiting)
	elif lets_go:
		_home.sit_up_again(_was_waiting)
	worth_keeping.emit()


func _pose(clip: StringName, mode: StringName) -> void:
	var body: CharacterModel = _body()
	if body != null:
		body.direct(clip, mode, 0.0, RUNS_ON)


# You can walk off before you are quite up: the walk takes over from there.
func _finish_rising(delta: float) -> void:
	if _rising <= 0.0:
		return
	_rising -= delta
	var walks: bool = _player.velocity.slide(Vector3.UP).length() > 0.3
	if _rising > 0.0 and not walks:
		return
	_rising = 0.0
	var body: CharacterModel = _body()
	if body != null:
		body.release_pose(RUNS_ON * 1.5)


# It can set off any way, and the view may have been left looking another.
func _see_it_off(delta: float) -> void:
	var rig: CameraRig = _player.camera_rig
	if _home.cat.mood != Cat.Mood.LEADING:
		_seen_off = 0.0
		_is_their_view = false
		_is_old_turn = rig != null and rig.is_steered()
		return
	if rig == null or away() > FOLLOWING:
		return
	_is_old_turn = _is_old_turn and rig.is_steered()
	_is_their_view = _is_their_view or (rig.is_steered() and not _is_old_turn)
	if _is_their_view:
		return
	var way: Vector3 = (_home.cat.global_position - _player.global_position).slide(Vector3.UP)
	# On whichever side of you it is already.
	var side: float = signf(angle_difference(CameraRig.yaw_along(way), rig.yaw))
	var look: Vector3 = way.rotated(Vector3.UP, deg_to_rad(PAST_YOU) * (side if side else 1.0))
	if _seen_off < SEES_IT_OFF:
		_seen_off += delta
		rig.ease_towards(look, delta)
	elif _player.velocity.slide(Vector3.UP).normalized().dot(way.normalized()) > 0.5:
		rig.follow_heading(look, delta)


func _look_from_the_side(delta: float) -> void:
	var rig: CameraRig = _player.camera_rig
	if rig == null or _view == Vector3.ZERO:
		return
	_was_steering = _was_steering and rig.is_steered()
	if rig.is_steered() and not _was_steering:
		_view = Vector3.ZERO
	else:
		rig.ease_towards(_view, delta)


# To look along, so as to see past yourself to what is [param way]: the side with room for the
# camera, or the nearer if they both have.
func _clear_side(way: Vector3) -> Vector3:
	var rig: CameraRig = _player.camera_rig
	if rig == null:
		return Vector3.ZERO
	var best: Vector3 = Vector3.ZERO
	var least: float = INF
	var eyes: Vector3 = _player.global_position + Vector3.UP
	for side: float in [ASIDE, -ASIDE]:
		var look: Vector3 = way.rotated(Vector3.UP, deg_to_rad(side))
		var turn: float = absf(angle_difference(rig.yaw, CameraRig.yaw_along(look)))
		if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
				eyes, eyes - look * ROOM, 0xFFFFFFFF, [_player.get_rid()])).is_empty():
			turn += PI
		if turn < least:
			least = turn
			best = look
	return best


func _show_fish() -> void:
	_shown = ItemModel.build(ItemInstance.new(_offered))
	_fish.add_child(_shown)
	var size: AABB = ThrownFood.bounds(_shown)
	if size.size.z > LONG:
		# A whole fish hangs by its tail, out of the bottom of the fist.
		_shown.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0),
				Vector3.DOWN * (-size.position.z - GRIPPED))


func _clasp(what: Node3D, thick: float) -> void:
	var body: CharacterModel = _body()
	if body == null:
		return
	_hold = HandClasp.close_on(body, false, what, thick)
	if _hold != null:
		_hold.body = self
		_hold.elbow_pole = Vector3(0.6, -0.7, 0.3)


# What they were carrying, while the hand is wanted.
func _put_aside(aside: bool) -> void:
	var stack: CarriedStack3D = _player.get_node_or_null(^"CarriedStack") as CarriedStack3D
	if stack != null:
		stack.put_aside = aside


func _body() -> CharacterModel:
	return _player.get_node_or_null(^"Model/Character") as CharacterModel
