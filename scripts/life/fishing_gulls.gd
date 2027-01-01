class_name FishingGulls
extends "res://scripts/life/coastal_gulls.gd"
## A small flock that fishes where you can watch it (#1238): see [FishingGull]. Drag its scene in,
## put the markers under [b]Waters[/b] over water deep enough to dive in, and those under
## [b]Landings[/b] where a dropped fish could lie for you to get to first.
##
## There is only ever one fish to follow. It ends up in a gull, in the sea, or in your hands.

## A gull went under at [param at].
signal dived(at: Vector3)
## A fish has come down on dry land. Once for each time [member may_drop] is given.
signal dropped_ashore(fish: Smell)

## How the chase over a fish ends.
enum Ending { KEPT, STOLEN, SEA, ASHORE }

## How big a splash a gull makes going in, in metres: to be seen from the end of a jetty.
const PLUNGE: float = 1.7
const SHY: Appetite = preload("res://data/appetites/gull.tres")
const GRAVITY: float = 9.0
## A fish nobody has picked up is taken from beside you after this long, in seconds: a full
## toolbar, or just watching.
const PATIENCE: float = 14.0
## With nobody to see any of them, they all move on together this often, in seconds.
const RESTING: float = 0.1
## How much room the flock takes up, in metres, to know whether it can be seen.
const SPREAD: float = 44.0
## It only lets the day's fish fall on land with you this near to where, in metres.
const WITHIN_REACH: float = 18.0
## How often it flops where it lies, in seconds.
const FLOPS_EVERY: float = 1.5
const SLAP_DB: float = 0.0

## What they catch.
@export var fish: Item = preload("res://data/items/herring.tres")
## You have arrived when you are this near, in metres.
@export var watched_from: float = 48.0
## How soon after you arrive the first dive is, and how long between the rest, in seconds.
@export var first_dive: Vector2 = Vector2(4.0, 9.0)
@export var dives_every: Vector2 = Vector2(20.0, 42.0)
@export_range(0.0, 1.0) var catches: float = 0.7
@export_range(0.0, 1.0) var squabbles: float = 0.6
## When they are about, 0 to 24.
@export var about_from: float = 5.5
@export var about_to: float = 19.6

## Whether a fish may be dropped on land. Whoever keeps the days gives this once for each.
var may_drop: bool = false
var is_about: bool = true

var _dive_in: float = -1.0
var _unlived: float = 0.0
var _holder: FishingGull = null
var _chaser: FishingGull = null
var _ending: Ending = Ending.KEPT
var _landing: Vector3 = Vector3.ZERO
var _ashore: Smell = null
var _falling: Node3D = null
var _falling_fish: ItemInstance = null
var _falling_to: Vector3 = Vector3.ZERO
var _falling_speed: Vector3 = Vector3.ZERO
var _flops_in: float = 0.0
var _you: Vector3 = Vector3.INF

@onready var _waters: Array[Node] = $Waters.get_children()
@onready var _landings: Array[Node] = $Landings.get_children()
@onready var _plunge: OptionalSound3D = $Plunge
@onready var _wash: OptionalSound3D = $Wash
@onready var _squabble: OptionalSound3D = $Squabble
@onready var _slap: OptionalSound3D = $Slap


func _ready() -> void:
	super()
	add_to_group(Hours.GROUP)
	for gull: Gull in _flock:
		var bird: FishingGull = gull as FishingGull
		bird.plunged.connect(_on_plunged.bind(bird))
		bird.surfaced.connect(_on_surfaced)
		bird.came_up.connect(_on_came_up.bind(bird))
		bird.arrived.connect(_on_arrived.bind(bird))


func show_hour(hour: float) -> void:
	is_about = Hours.is_between(hour, about_from, about_to)


func _hatch() -> Gull:
	return FishingGull.new()


func _wary_of() -> Vector3:
	return _you if _you.is_finite() else Vector3.ZERO


func _process(since: float) -> void:
	_unlived += since
	if _unlived < RESTING and not is_one_up() \
			and InSight.share(self, global_position + Vector3.UP * height, SPREAD) <= 0.0:
		return
	var delta: float = _unlived
	_unlived = 0.0
	# Nobody calls who isn't there, nor into a place that has gone quiet.
	if not is_about or Hush.at(get_tree(), _call.global_position) > 0.5:
		_call_in = maxf(_call_in, 2.0)
	if not is_about and _call.playing:
		_call.stop()
	super(delta)
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	if player != null and is_visible_in_tree():
		step(delta, player.global_position)


## Decides what they do next, with the player at [param you].
func step(delta: float, you: Vector3) -> void:
	_you = you
	_come_and_go()
	_drop_on(delta)
	_flop(delta)
	_tempt()
	if not is_about or you.distance_to(global_position) > watched_from:
		_dive_in = -1.0
		return
	if _dive_in < 0.0:
		_dive_in = _random.randf_range(first_dive.x, first_dive.y)
	elif not is_one_up():
		_dive_in -= delta
		if _dive_in <= 0.0:
			_dive_in = _random.randf_range(dives_every.x, dives_every.y)
			send_one(you)


## Whether there is a fish, or a dive for one, going on now.
func is_one_up() -> bool:
	return _falling != null or _ashore_still() \
			or _flock.any(func(gull: Gull) -> bool: return (gull as FishingGull).is_busy())


## Sends the gull nearest to a good piece of water down on it.
func send_one(you: Vector3) -> FishingGull:
	if _waters.is_empty() or _flock.is_empty():
		return null
	var spot: Vector3 = _water_for(you)
	var bird: FishingGull = _nearest_idle(spot)
	if bird != null:
		bird.fish_at(spot, ItemInstance.new(fish) if _random.randf() < catches else null)
	return bird


# At night they are away to their roosts, and never go or come while you are looking.
func _come_and_go() -> void:
	for gull: Gull in _flock:
		var bird: FishingGull = gull as FishingGull
		if bird.is_busy() or bird.visible == is_about:
			continue
		if InSight.share(bird, bird.global_position, Gull.SPAN) <= 0.0:
			bird.visible = is_about


# The water most in front of you, neither at your feet nor too far off to see.
func _water_for(you: Vector3) -> Vector3:
	var eye: Camera3D = get_viewport().get_camera_3d()
	var best: Vector3 = (_waters[0] as Node3D).global_position
	var most: float = -INF
	for node: Node in _waters:
		var at: Vector3 = (node as Node3D).global_position
		var score: float = _random.randf_range(0.0, 0.6) - absf(at.distance_to(you) - 16.0) / 16.0
		if eye != null and eye.is_position_in_frustum(at + Vector3.UP * 3.0):
			score += 1.5 if _is_open(eye.global_position, at) else 0.5
		if score > most:
			most = score
			best = at
	return best


# Whether nothing stands between the camera and where the white water will be.
func _is_open(eye: Vector3, at: Vector3) -> bool:
	var ask: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			eye, at + Vector3.UP * PLUNGE * 0.5)
	return get_world_3d().direct_space_state.intersect_ray(ask).is_empty()


func _nearest_idle(at: Vector3) -> FishingGull:
	var best: FishingGull = null
	for gull: Gull in _flock:
		var bird: FishingGull = gull as FishingGull
		if bird.visible and not bird.is_busy() and (best == null
				or bird.position.distance_to(at) < best.position.distance_to(at)):
			best = bird
	return best


func _on_plunged(at: Vector3, _bird: FishingGull) -> void:
	var sea: SeaSplashes = get_tree().get_first_node_in_group(&"sea_splashes") as SeaSplashes
	WaterSplash.plunge(self, at, PLUNGE, sea)
	_plunge.global_position = at
	_plunge.pitch_scale = _random.randf_range(0.94, 1.07)
	_plunge.play()
	# The crack of it going in, and the weight of water after.
	_wash.global_position = at
	_wash.pitch_scale = _plunge.pitch_scale
	_wash.play()
	dived.emit(at)


func _on_surfaced(at: Vector3) -> void:
	var sea: SeaSplashes = get_tree().get_first_node_in_group(&"sea_splashes") as SeaSplashes
	WaterSplash.plunge(self, at, PLUNGE * 0.45, sea)


func _on_came_up(bird: FishingGull) -> void:
	if bird.prize == null:
		return
	_holder = bird
	_chaser = _nearest_idle(bird.position) if _random.randf() < squabbles or may_drop else null
	if _chaser == null:
		_holder = null
		return
	_chaser.chase(bird)
	_squabble.reparent(_chaser, false)
	_squabble.pitch_scale = _random.randf_range(0.94, 1.06)
	_squabble.play()
	var roll: float = _random.randf()
	_ending = Ending.STOLEN if roll < 0.4 else (Ending.SEA if roll < 0.75 else Ending.KEPT)
	if may_drop and not _landings.is_empty():
		_landing = _landing_for(bird.position)
	if may_drop and not _landings.is_empty() and _landing.distance_to(_you) < WITHIN_REACH:
		_ending = Ending.ASHORE
		bird.flee_to(_landing + Vector3.UP * 6.5)
	else:
		var way: Vector2 = Vector2.from_angle(_random.randf() * TAU) * 15.0
		bird.flee_to(bird.position + Vector3(way.x, 3.0, way.y))


func _landing_for(from: Vector3) -> Vector3:
	var best: Vector3 = (_landings[0] as Node3D).global_position
	for node: Node in _landings:
		var at: Vector3 = (node as Node3D).global_position
		if at.distance_to(from) < best.distance_to(from):
			best = at
	return best


func _on_arrived(bird: FishingGull) -> void:
	bird.give_over()
	if bird != _holder:
		return
	match _ending:
		Ending.STOLEN:
			if bird.prize != null and is_instance_valid(_chaser):
				_chaser.hold(bird.let_go())
		Ending.SEA:
			_let_fall(bird, Vector3(bird.position.x, 0.0, bird.position.z))
		Ending.ASHORE:
			may_drop = false
			_let_fall(bird, _landing)
	if is_instance_valid(_chaser) and _ending != Ending.STOLEN:
		_chaser.give_over()
	elif is_instance_valid(_chaser):
		_chaser.errand = FishingGull.Errand.NONE
	_holder = null


func _let_fall(bird: FishingGull, to: Vector3) -> void:
	_falling_fish = bird.let_go()
	if _falling_fish == null:
		return
	_falling = Smell.show_food(_falling_fish)
	_falling.scale = Vector3.ONE * FishingGull.HOLDS_AT
	add_child(_falling)
	_falling.global_position = bird.global_position
	# Its silver side to you as it turns over.
	_falling.rotation.y = atan2(_you.x - bird.position.x, _you.z - bird.position.z)
	_falling_to = to
	var seconds: float = sqrt(2.0 * maxf(bird.position.y - to.y, 0.2) / GRAVITY)
	_falling_speed = (to - bird.global_position) * Vector3(1, 0, 1) / seconds


func _drop_on(delta: float) -> void:
	if _falling == null:
		return
	_falling_speed.y -= GRAVITY * delta
	_falling.global_position += _falling_speed * delta
	_falling.rotate_object_local(Vector3.BACK, 7.0 * delta)
	_falling.scale = _falling.scale.move_toward(Vector3.ONE * Smell.SHOWN, 1.6 * delta)
	if _falling.global_position.y > _falling_to.y:
		return
	_falling.queue_free()
	_falling = null
	if _ending == Ending.SEA:
		WaterSplash.make(self, _falling_to, 0.35)
		return
	_ashore = Smell.lay(self, _falling_to, _falling_fish)
	_flops_in = FLOPS_EVERY
	_slap_down(0.25, 0.0)
	dropped_ashore.emit(_ashore)


# It is still alive, and it lies where it fell.
func _flop(delta: float) -> void:
	if not _ashore_still():
		return
	_flops_in -= delta
	if _flops_in <= 0.0:
		_flops_in = FLOPS_EVERY * _random.randf_range(0.8, 1.3)
		_slap_down(0.07, -6.0)


# A hop [param high] metres up and a smaller one after it, with a wet slap as it lands.
func _slap_down(high: float, quieter: float) -> void:
	_slap.global_position = _ashore.global_position
	_slap.volume_db = SLAP_DB + quieter
	_slap.pitch_scale = _random.randf_range(1.4, 1.6)
	_slap.play()
	var shown: Node3D = _ashore.get_parent().get_node_or_null(^"Item") as Node3D
	if shown == null:
		return
	var hops: Tween = shown.create_tween()
	for hop: float in [high, high * 0.45]:
		var up: float = hop / Smell.SHOWN
		var turns: float = shown.rotation.y + deg_to_rad(40.0) * signf(_random.randf() - 0.5)
		hops.tween_method(func(along: float) -> void:
				shown.position.y = up * 4.0 * along * (1.0 - along), 0.0, 1.0,
				2.0 * sqrt(2.0 * hop / GRAVITY))
		hops.parallel().tween_property(shown, ^"rotation:y", turns, 2.0 * sqrt(2.0 * hop / GRAVITY))


func _ashore_still() -> bool:
	# Taken or picked up, it leaves the group at once, and goes a moment later.
	return is_instance_valid(_ashore) and _ashore.is_in_group(Smell.GROUP)


# One gull comes down for it. It waits for you to keep your distance, but not for ever.
func _tempt() -> void:
	if not _ashore_still() or _ashore.age < SHY.waits_seconds:
		return
	var bold: bool = _ashore.age > PATIENCE
	for gull: Gull in _flock:
		var bird: FishingGull = gull as FishingGull
		if bird.is_after(_ashore):
			if bold and bird.appetite == SHY:
				bird.appetite = _bold()
			return
	if not bold and not SHY.wants(_ashore, _you):
		return
	var thief: FishingGull = _nearest_idle(_ashore.global_position)
	if thief != null:
		thief.go_for(_ashore, _bold() if bold else SHY)


func _bold() -> Appetite:
	var taste: Appetite = SHY.duplicate() as Appetite
	taste.shy_of_you = 0.0
	return taste
