class_name Hush
extends Node
## How quiet the living things of a place have gone because of a noise (#1238). Put one under an
## [AmbienceZone]: 0 is settled, with everything calling, and 1 is not a sound. It fills back in
## slowly, and sooner if you sit still.
##
## Walking and creeping don't trouble anything. A jog makes the calls thinner and never stops
## them. A sprint, a hard landing, the knife, something thrown or a bell stops them all.
##
## Every call in the place asks [method at] or [method of] as it sounds: [WildVoice] always, and
## a [BedShot], [ZoneLoop] or [BedLoop] with [code]living[/code] on. It isn't
## [member SoundBed.hush], which a cutscene uses to turn the whole mix down.
##
## A story can keep a place silent with [method hold].

const GROUP: StringName = &"hushes"
## Steps that carry less than this far, in metres, trouble nothing.
const SOFT: float = 2.5
## A jog carries this far, and brings the hush up to [constant THIN].
const JOG: float = 5.0
const THIN: float = 0.5
## Anything that carries this far stops everything at once.
const LOUD: float = 7.0
## Above this nothing calls at all.
const SILENT: float = 0.9
## How long a jog takes to thin the calls as far as it can, in seconds.
const THINS_IN: float = 2.0

## Seconds from silence back to settled, and with somebody sitting still to listen.
@export var settles_in: float = 40.0
@export var settles_in_sitting: float = 20.0

## How quiet it has gone, 0 to 1.
var amount: float:
	get:
		return 1.0 if is_held() else _amount
## Whether somebody is sitting listening here.
var is_sitting: bool = false

var _amount: float = 0.0
var _heard: float = 0.0
var _held: Dictionary[StringName, bool] = {}
var _zone: AmbienceZone = null


## How quiet it is at [param where] in the world: the quietest place it is in, or 0.
static func at(tree: SceneTree, where: Vector3) -> float:
	var most: float = 0.0
	if tree == null:
		return most
	for node: Node in tree.get_nodes_in_group(GROUP):
		var hush: Hush = node as Hush
		if hush != null and hush.covers(where):
			most = maxf(most, hush.amount)
	return most


## Says somebody has sat down at [param where] to listen, or got up again.
static func sit(tree: SceneTree, where: Vector3, sitting: bool) -> void:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var hush: Hush = node as Hush
		if hush != null and (not sitting or hush.covers(where)):
			hush.is_sitting = sitting


## The hush of the place [param where] is in if somebody is sitting there to listen, or null.
static func where_sat(tree: SceneTree, where: Vector3) -> Hush:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var hush: Hush = node as Hush
		if hush != null and hush.is_sitting and hush.covers(where):
			return hush
	return null


## The hush of [param zone], or null if it has none.
static func of(zone: AmbienceZone) -> Hush:
	if zone != null:
		for child: Node in zone.get_children():
			if child is Hush:
				return child as Hush
	return null


## How often a call comes with the place this quiet, 0 to 1: thinner up to a jog's worth, and
## not at all in silence.
static func rate(quiet: float) -> float:
	return 0.0 if quiet >= SILENT else 1.0 - quiet


## How quiet a noise that carries [param metres] makes a place.
static func stir(metres: float) -> float:
	if metres < SOFT:
		return 0.0
	if metres <= JOG:
		return remap(metres, SOFT, JOG, 0.0, THIN)
	return minf(remap(metres, JOG, LOUD, THIN, 1.0), 1.0)


func _ready() -> void:
	_zone = get_parent() as AmbienceZone
	add_to_group(GROUP)
	add_to_group(Sneaker.EARS)
	add_to_group(Commotion.WILD)


func _physics_process(delta: float) -> void:
	step(delta)


## Moves on by [param delta] seconds.
func step(delta: float) -> void:
	if _heard >= _amount:
		_amount = 1.0 if _heard >= 1.0 else move_toward(_amount, _heard, THIN / THINS_IN * delta)
	else:
		_amount = move_toward(_amount, 0.0,
				delta / maxf(settles_in_sitting if is_sitting else settles_in, 0.01))
	_heard = 0.0


## A noise at [param where] that carries [param metres] (see [method Sneaker.noise]).
func hear(where: Vector3, metres: float) -> void:
	if covers(where, metres):
		_heard = maxf(_heard, stir(metres))


## Something sudden at [param where] that carries [param metres] (see [constant Commotion.WILD]).
func alarmed(_kind: Commotion.Kind, where: Vector3, metres: float) -> void:
	if covers(where, metres):
		_heard = 1.0


## Whether [param where] is in this place, or no more than [param near] metres outside it.
func covers(where: Vector3, near: float = 0.0) -> bool:
	return _zone != null and _zone.depth_of(_zone.to_local(where)) > -near


## Keeps the place silent, for [param reason], until [method release].
func hold(reason: StringName) -> void:
	_held[reason] = true


## Lets go of [param reason]. With none left it fills back in from silence.
func release(reason: StringName) -> void:
	if _held.erase(reason) and _held.is_empty():
		_amount = 1.0


func is_held() -> bool:
	return not _held.is_empty()


## Settled at once, or silent: for a start, a sleep or a test.
func snap(to: float) -> void:
	_amount = to
	_heard = 0.0
