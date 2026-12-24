class_name Thunderbolt
extends DirectionalLight3D
## A thunderbolt close by: a double flicker of cold blue that lights the whole ship,
## throws hard shadows across her and tears the fog open while it lasts. Point it the
## way the lightning shines.

## How bright it is at its brightest.
@export var blaze: float = 5.0
## How long it takes to die away, in seconds.
@export var seconds: float = 1.7
## Her name, which catches it.
@export var name_board: NameBoard
## The storm it comes from, and how thin the fog goes at its brightest.
@export var storm: StormWall
@export var torn_fog: float = 0.02

var _since: float = INF
var _fog: float = 0.0


func _ready() -> void:
	visible = false
	set_process(false)


## Strikes now, with a flash from the storm to go with it.
func strike() -> void:
	if not is_striking():
		_fog = storm.thickness
	_since = 0.0
	visible = true
	set_process(true)
	storm.strike_now()
	_shine()


func is_striking() -> bool:
	return _since < seconds


func _process(delta: float) -> void:
	_since += delta
	_shine()
	if not is_striking():
		visible = false
		set_process(false)


func _shine() -> void:
	var bright: float = Lightning.brightness_at(_since, seconds)
	light_energy = blaze * bright
	storm.thickness = lerpf(_fog, minf(torn_fog, _fog), bright)
	# The gold holds the light longest.
	name_board.set_lightning(sqrt(bright))
