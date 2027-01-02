class_name WildVoice
extends OptionalSound3D
## An animal's voice (#1238). Put it under a [WildAnimal], where its mouth is. It only sounds
## while that animal is there and up, so a near call always leads to whoever made it: never
## use a recording from one of these in a [BedShot] as well. A test checks.
##
## It keeps its own time: the animal asks [method is_due] each step, and answers with
## [method call_out]. It thins and stops with the [Hush] of the place, and sits in the mix as
## the rest of the bed does ([AmbienceZone]).

## It has started to sound.
signal sounded

## What it says, one at random each time. Without any there is [member recording].
@export_file("*.ogg") var recordings: Array[String] = []
## How far off it can be heard, in metres.
@export var carries: float = 30.0
## The shortest and longest wait between calls, in seconds, in a settled place.
@export var gaps: Vector2 = Vector2(8.0, 16.0)
## How far the pitch varies, as a share.
@export_range(0.0, 0.3) var pitch_spread: float = 0.03
## Whether a noise quietens it ([Hush]). Off for what an animal says when it is frightened.
@export var minds_hush: bool = true
## A name [AmbienceZone]s can turn it down by.
@export var layer: String = "wild"

## Sounds made so far, heard or not: a clone without the art counts them too.
var calls: int = 0

var _takes: Array[AudioStream] = []
var _wait: float = 0.0
var _opens_in: float = -1.0
var _pitch: float = 1.0
var _loud: float = 0.0
# How much of it is left as it dies away, and how long that takes, in seconds.
var _left: float = 1.0
var _dies_in: float = 0.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _animal: WildAnimal = _owner_of(self)


func _ready() -> void:
	super()
	Seeding.apply(_random, self, &"wild_voice")
	for path: String in recordings:
		if ResourceLoader.exists(path):
			_takes.append(load(path) as AudioStream)
	if _takes.is_empty() and stream != null:
		_takes.append(stream)
	bus = Ambience.BUS
	_loud = volume_db
	unit_size = maxf(carries * 0.25, 1.0)
	max_distance = carries * 1.5
	# The usual muffling with distance would take the top off a small bird, which is all top.
	attenuation_filter_db = 0.0
	_wait = _random.randf_range(0.0, gaps.y)
	set_physics_process(false)


# Only from being asked to sound until it has finished.
func _physics_process(delta: float) -> void:
	if _opens_in >= 0.0:
		_opens_in -= delta
		if _opens_in < 0.0:
			_sound()
	if playing:
		if _dies_in > 0.0:
			_left -= delta / _dies_in
			if _left <= 0.0:
				cut_off()
				return
		_mix()
	elif _opens_in < 0.0:
		set_physics_process(false)


## Whether its wait is over, [param delta] seconds on. [param often] is how much oftener than
## its gaps it wants to call.
func is_due(delta: float, often: float = 1.0) -> bool:
	_wait -= delta * often * (Hush.rate(quiet()) if minds_hush else 1.0)
	return _wait <= 0.0 and can_call()


## Whether anybody is there to say it.
func can_call() -> bool:
	return _animal != null and _animal.is_present() and _animal.is_up


## Says it, [param after] seconds from now: when its beak opens in the clip it plays.
## [param pitch] is how high, for a bird with a tune. Returns whether it will.
func call_out(after: float = 0.0, pitch: float = 1.0) -> bool:
	_wait = _random.randf_range(gaps.x, gaps.y)
	if _animal == null or not _animal.is_present():
		return false
	_pitch = pitch
	_opens_in = after
	set_physics_process(true)
	return true


## Waits at least [param seconds] more.
func hold_for(seconds: float) -> void:
	_wait = maxf(_wait, seconds)


## Breaks off.
func cut_off() -> void:
	_opens_in = -1.0
	stop()


## Dies away over [param seconds].
func die_away(seconds: float) -> void:
	_opens_in = -1.0
	_dies_in = seconds


## How quiet its place has gone.
func quiet() -> float:
	return Hush.at(get_tree(), global_position) if is_inside_tree() else 0.0


func _sound() -> void:
	calls += 1
	sounded.emit()
	if _takes.is_empty():
		return
	stream = _takes[_random.randi() % _takes.size()]
	_left = 1.0
	_dies_in = 0.0
	pitch_scale = _pitch * (1.0 + _random.randf_range(-pitch_spread, pitch_spread))
	_mix()
	play()


func _mix() -> void:
	var left: float = AmbienceZone.gain_for(get_tree(), [name, layer]) \
			* AmbienceZone.quiet_factor(get_tree())
	volume_db = _loud + linear_to_db(maxf(left * _left, 0.0001)) \
			+ (Indoors.WALLS_DB if Indoors.shut_out(self) else 0.0)


static func _owner_of(node: Node) -> WildAnimal:
	while node != null and not node is WildAnimal:
		node = node.get_parent()
	return node as WildAnimal
