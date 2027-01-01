@tool
class_name BunkBlanket
extends PaintedModel
## A bunk's blanket, which is turned back for somebody getting in and drawn up over them once they
## are down. Its model lies over its own sleeper, with the shape keys Flat (made) and Back (turned
## back to the foot); see [code]sleeping[/code] in tools/props/watch_house.py. [BedRest] moves it.

enum Lies { MADE, TURNED_BACK, DRAWN_UP }

const GROUP: StringName = &"bunk_blankets"
## Seconds to turn it back, and to draw it up.
const TURNS_IN: float = 1.1
const DRAWN_IN: float = 1.7
## How high it billows on its way over somebody, in metres, to clear their knees.
const BILLOWS: float = 0.2

## The mattress it belongs to: the mark somebody lies down on.
@export var mattress: Node3D

var lies: Lies = Lies.MADE

var _flat: float = 1.0
var _back: float = 0.0
var _cloth: MeshInstance3D
## How far over where it lies it is just now, in metres.
var _lift: float = 0.0


func _ready() -> void:
	super()
	add_to_group(GROUP)
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		_cloth = node as MeshInstance3D
	set_process(false)
	_show()


## The blanket on [param bed], or null.
static func on(bed: Node3D) -> BunkBlanket:
	for node: Node in bed.get_tree().get_nodes_in_group(GROUP):
		var blanket: BunkBlanket = node as BunkBlanket
		if blanket != null and blanket.mattress == bed:
			return blanket
	return null


## Has it lie [param how] from now on, moving there unless it's [param at_once].
func lay(how: Lies, at_once: bool = false) -> void:
	lies = how
	if at_once:
		_flat = 1.0 if how == Lies.MADE else 0.0
		_back = 1.0 if how == Lies.TURNED_BACK else 0.0
		_show()
	set_process(not at_once)


func _process(delta: float) -> void:
	var step: float = delta / (DRAWN_IN if lies == Lies.DRAWN_UP else TURNS_IN)
	var flat: float = 1.0 if lies == Lies.MADE else 0.0
	var back: float = 1.0 if lies == Lies.TURNED_BACK else 0.0
	_flat = move_toward(_flat, flat, step)
	_back = move_toward(_back, back, step)
	_show()
	if is_equal_approx(_flat, flat) and is_equal_approx(_back, back):
		set_process(false)


func _show() -> void:
	if _cloth == null:
		return
	for key: Array in [["Flat", _flat], ["Back", _back]]:
		var title: String = key[0]
		var much: float = key[1]
		var at: int = _cloth.find_blend_shape_by_name(title)
		if at >= 0:
			_cloth.set_blend_shape_value(at, smoothstep(0.0, 1.0, much))
	var across: float = smoothstep(0.0, 1.0, _back)
	# Up at once, and down only at the last: their boots are under it from the first pull.
	var lift: float = BILLOWS * sqrt(4.0 * across * (1.0 - across)) * (1.0 - _flat)
	position.y += lift - _lift
	_lift = lift
