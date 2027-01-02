class_name GulletPlate
extends HeavyBlock
## Something bolted to the Gullet that has to be torn off it (#1180). Hang from an anchor by one
## hook, put the other through its ring, and hold the button: the strain builds, it cracks in
## stages, and then it comes away. Letting go loses only what has built since the last crack.

signal gripped
## It has cracked, and how many times now.
signal cracked(times: int)
signal torn
signal lost_grip
## The anchor has taken all it can.
signal anchor_gave

## How long it holds out against somebody pulling all the time, in seconds.
@export var holds: float = 2.7
@export var cracks: int = 3
## How long the anchor stands being pulled while the creature pulls back, in seconds.
@export var anchor_holds: float = 3.0

## Whether the creature has left it open to be hooked.
var is_exposed: bool = false
## Whether the creature is pulling back: nothing gains, and the anchor wears.
var is_braced: bool = false
var strain: float = 0.0
## How worn the anchor is, from 0 to 1.
var wear: float = 0.0
var is_gripped: bool = false
var is_torn: bool = false
var is_pulled: bool = false
var pulled_from: Vector3 = Vector3.ZERO
var _cracked: int = 0


func _ready() -> void:
	stops = []
	stands_off = true
	super()


func is_moving() -> bool:
	return is_gripped


func can_be_hooked() -> bool:
	return is_exposed and not is_torn and super()


func lets_go() -> bool:
	return true


func says() -> String:
	if is_braced:
		return "Ease off!" if is_pulled else "Wait..."
	return "" if is_pulled else "Hold to pull"


func haul_towards(puller: Vector3) -> bool:
	if not can_be_hooked():
		refused.emit()
		return false
	is_gripped = true
	pulled_from = puller
	started.emit()
	gripped.emit()
	return true


## How far it had got, for a fight taken up again.
func set_cracked(times: int) -> void:
	_cracked = clampi(times, 0, cracks - 1)
	strain = _cracked / float(cracks)


func times_cracked() -> int:
	return _cracked


func drop() -> void:
	if not is_gripped:
		return
	is_gripped = false
	is_pulled = false
	lost_grip.emit()


## Off it comes without the work, for a fight taken up after it.
func be_gone() -> void:
	is_torn = true
	is_gripped = false
	is_exposed = false
	strain = 1.0
	hide()
	collision_layer = 0


func mend() -> void:
	is_torn = false
	is_gripped = false
	is_exposed = false
	is_braced = false
	strain = 0.0
	wear = 0.0
	_cracked = 0
	show()
	collision_layer = 1


func _physics_process(delta: float) -> void:
	is_pulled = is_gripped and Input.is_action_pressed(&"use_tool")
	if is_gripped and not can_be_hooked():
		drop()
	if not is_gripped:
		wear = move_toward(wear, 0.0, delta / 4.0)
		strain = move_toward(strain, _cracked / float(cracks), delta)
		return
	step(is_pulled, delta)


## One tick on the end of the chain.
func step(pulling: bool, delta: float) -> void:
	if is_braced:
		wear = move_toward(wear, 1.0 if pulling else 0.0, delta / anchor_holds)
		if wear >= 1.0:
			wear = 0.0
			anchor_gave.emit()
			drop()
		return
	wear = move_toward(wear, 0.0, delta / 2.5)
	if not pulling:
		strain = move_toward(strain, _cracked / float(cracks), delta / holds)
		return
	strain = move_toward(strain, 1.0, delta / holds)
	var now: int = floori(strain * cracks + 0.0001)
	if now <= _cracked:
		return
	_cracked = now
	if _cracked < cracks:
		cracked.emit(_cracked)
		return
	is_torn = true
	is_gripped = false
	is_exposed = false
	torn.emit()
