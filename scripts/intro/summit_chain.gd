class_name SummitChain
extends Node3D
## The top of the great chain, at the mooring on the home island's summit
## (#297): the chain-tender's part of the evening round. Interact ("Put a
## hand on the chain") and it hums, slow and steady: the same [ChainHum] as
## at the buoy (#228), sound, controller rumble and all, so when you row out
## and touch it there it's something you know, and the break (#229) is that
## hum stopping.
##
## Here nothing is amiss with the hum: it swells while your hand is on it, holds for
## a few throbs, and once you step away it fades and stops (gently, unlike
## the break). [signal touched] is emitted every time you put your hand on
## it; [HomeErrand] turns the first into the [code]home_chain[/code] flag. A
## [ChainKnock] under this node adds the one knock of the first time (#440).
##
## It stands wherever the mooring is: at [member hand_at] in [member
## mooring]'s own space (the foot of the iron post the chain runs from, at
## chest height), placed when the scene starts, so it follows
## the island being reshaped.
##
## Scene: [code]Interactable[/code] (an [Interactable3D]) and [code]Hum[/code]
## (a [ChainHum]).

## Emitted when you put a hand on the chain.
signal touched
## Emitted when the hum has faded away again.
signal settled

## The mooring this is the top of. Unset, it stays where it was put.
@export var mooring: Node3D
## Where your hand goes, in the mooring's own space: the post's foot, about
## chest high above the ground you stand on (the plinth has no collision, so
## you stand at the mooring's own height).
@export var hand_at: Vector3 = Vector3(-0.6, 1.3, 0.0)
## Seconds the hum holds at the least, once you've put your hand on it.
@export var hold_seconds: float = 5.0
## How far away you must be, in metres, for the hum to start fading.
@export var reach: float = 3.0
## Seconds the hum takes to fade.
@export var fade_seconds: float = 2.0

## Whether it's humming now.
var is_humming: bool:
	get:
		return _hum.is_humming

var _held: float = 0.0
var _toucher: Node3D = null
var _fade: Tween = null
var _loudness: float = 0.5

@onready var _interactable: Interactable3D = $Interactable
@onready var _hum: ChainHum = $Hum


func _ready() -> void:
	_loudness = _hum.loudness
	_interactable.describe_interact = prompt
	_interactable.interacted.connect(touch)
	_stand_at_mooring.call_deferred()


func _physics_process(delta: float) -> void:
	if not _hum.is_humming or _fade != null:
		return
	_held += delta
	var away: bool = _toucher == null or not is_instance_valid(_toucher) \
			or _toucher.global_position.distance_to(global_position) > reach
	if _held >= hold_seconds and away:
		_fade_out()


## Whether whoever touched it is still here with it: humming, not fading, and
## within [member reach].
func is_held() -> bool:
	return _hum.is_humming and _fade == null and _toucher != null \
			and is_instance_valid(_toucher) \
			and _toucher.global_position.distance_to(global_position) <= reach


## What Interact would do: "Put a hand on the chain", or "" while it hums.
func prompt(_player: Player3D) -> String:
	return "" if _hum.is_humming and _fade == null else "Put a hand on the chain"


## Puts [param player]'s hand on the chain: it hums.
func touch(player: Player3D) -> void:
	if _fade != null:
		_fade.kill()
		_fade = null
	_hum.loudness = _loudness
	_held = 0.0
	_toucher = player
	if player != null:
		player.face_towards(global_position)
	_hum.start_humming()
	touched.emit()


# Fades the hum to nothing, then stops it.
func _fade_out() -> void:
	_fade = create_tween()
	_fade.tween_property(_hum, ^"loudness", 0.0, fade_seconds)
	_fade.tween_callback(_on_faded)


func _on_faded() -> void:
	_hum.stop_humming()
	_hum.loudness = _loudness
	_fade = null
	settled.emit()


# Stands at [member hand_at] on the mooring.
func _stand_at_mooring() -> void:
	# Put off from _ready: the scene may be gone again by now.
	if mooring != null and is_inside_tree():
		global_position = mooring.to_global(hand_at)
