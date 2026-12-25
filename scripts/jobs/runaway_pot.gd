class_name RunawayPot
extends TugCatch
## One of Tom's crab pots (#1029). Reach for it and the crab inside swims off with the
## whole thing, so you hook it with the launchers and pull it back in. Nothing about it can
## be lost: a yank at the wrong moment only lets out some chain, and it waits within reach.
##
## Children: [code]Cage[/code], the hanging pot, [code]Crab[/code], who sits in it, and
## [code]Reach[/code], the [Interactable3D]. Only somebody with the launchers can start it.

## Emitted when it goes into the water.
signal bolted
## Emitted when it's been pulled in.
signal hauled

enum State { HUNG, JERKING, FALLING, SWIMMING, HOOKED, TAKEN }

const LAUNCHERS: HandTool = preload("res://data/tools/chain_launchers.tres")
## How long it shakes on its rope, and then falls, in seconds.
const JERK_SECONDS: float = 0.7
const FALL_SECONDS: float = 0.55
const PACE: float = 4.5
const IDLE_PACE: float = 0.7
## How far the middle of the pot rides above the water, in metres, so you can pick it out.
const RIDES: float = 0.1
## How far the middle of the pot itself is above its bottom, in metres.
const BODY: float = 0.25
## How often it kicks up spray as it goes, in seconds.
const SPRAY_EVERY: float = 0.35
## How fast the crab in it scrabbles about.
const SCRABBLE: float = 23.0

## What the prompt says.
@export var prompt_text: String = "Haul up the crab pot"
## Where it swims to, from where it hangs. Keep it well inside [constant HookAim.REACH].
@export var swims_to: Vector3 = Vector3(-1.5, 0.0, -8.0)
## How far it wanders once it's there, in metres.
@export var wanders: float = 1.2
## Good yanks to land it: one for the first pot, which teaches it.
@export var pulls: int = 1
@export var sea: Sea

var state: State = State.HUNG

var _home: Transform3D
var _time: float = 0.0
var _from: Vector3 = Vector3.ZERO
# The middle of the pot, in this node's space: the cage hangs below its arm.
var _middle: Vector3 = Vector3.ZERO
var _spray: float = 0.0

@onready var _cage: Node3D = $Cage
@onready var _crab: Node3D = $Crab
@onready var _reach: Interactable3D = $Reach


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group(GROUP)
	_home = transform
	_middle = _find_middle()
	_crab.position = _middle + Vector3.DOWN * 0.15
	if sea == null:
		sea = get_tree().get_first_node_in_group(&"sea") as Sea
	_reach.describe_interact = func(_who: Player3D) -> String:
		return prompt_text if may_start() else ""
	_reach.interacted.connect(func(_who: Player3D) -> void: bolt())
	Kept.join(self)


## Whether reaching for it would set it off: it's hanging there, and you've something to
## fetch it back with.
func may_start() -> bool:
	return state == State.HUNG and Game.dialogue.is_set(LAUNCHERS.owned_flag)


## The crab takes fright and makes off with the pot. Returns whether it did.
func bolt() -> bool:
	if not may_start():
		return false
	_reach.enabled = false
	_enter(State.JERKING)
	return true


func _physics_process(delta: float) -> void:
	_time += delta
	if state not in [State.HUNG, State.TAKEN]:
		_crab.rotation.y = sin(_time * SCRABBLE) * 0.25
	match state:
		State.JERKING:
			var hard: float = _time / JERK_SECONDS
			_cage.rotation = Vector3(sin(_time * 41.0), 0.0, sin(_time * 53.0)) * 0.16 * hard
			if _time >= JERK_SECONDS:
				_cage.rotation = Vector3.ZERO
				_let_go_of_the_arm()
				_from = mouth()
				_enter(State.FALLING)
		State.FALLING:
			var t: float = minf(_time / FALL_SECONDS, 1.0)
			var to: Vector3 = _from + swims_to.normalized() * 1.6
			to.y = surface_at(to)
			var at: Vector3 = _from.lerp(to, t)
			at.y = lerpf(_from.y, to.y, t * t) + sin(t * PI) * 0.35
			lie(at, swims_to, t * 0.5)
			if t >= 1.0:
				WaterSplash.make(get_parent(), to, 1.8)
				bolted.emit()
				_enter(State.SWIMMING)
		State.SWIMMING:
			_swim(delta)


func _swim(delta: float) -> void:
	var goal: Vector3 = _spot() + Vector3(sin(_time * 0.9), 0.0, sin(_time * 1.7) * 0.5) * wanders
	var here: Vector3 = mouth()
	var to: Vector3 = (goal - here).slide(Vector3.UP)
	var pace: float = PACE if to.length() > wanders * 1.5 else IDLE_PACE
	var step: Vector3 = to.limit_length(pace * delta)
	var at: Vector3 = here + step
	at.y = surface_at(at) + RIDES
	lie(at, step if step.length() > 0.001 else swims_to, sin(_time * 6.0) * 0.1)
	_spray -= delta
	if _spray <= 0.0:
		_spray = SPRAY_EVERY if pace > IDLE_PACE else SPRAY_EVERY * 4.0
		WaterSplash.make(get_parent(), Vector3(at.x, surface_at(at), at.z), 0.7, true)


func called() -> String:
	return "the crab pot"


func yanks() -> int:
	return pulls


func is_forgiving() -> bool:
	return true


func needs_room() -> bool:
	return false


func can_be_hooked() -> bool:
	return state == State.SWIMMING


func sighted() -> Vector3:
	return mouth()


func mouth() -> Vector3:
	return global_transform * _middle


func hook() -> void:
	_enter(State.HOOKED)


func get_away() -> void:
	if state == State.HOOKED:
		_enter(State.SWIMMING)


func land() -> void:
	_show_taken()
	hauled.emit()


func lie(at: Vector3, way: Vector3, roll: float) -> void:
	var flat: Vector3 = way.slide(Vector3.UP)
	if flat.length() < 0.001:
		flat = Vector3.FORWARD
	# A pot stays more or less upright, however hard it's pulled.
	var turned: Basis = Basis.looking_at(flat.normalized()) * Basis(Vector3.BACK, clampf(roll, -0.5, 0.5))
	global_transform = Transform3D(turned, at - turned * _middle)


func way_out() -> Vector3:
	return swims_to.slide(Vector3.UP).normalized()


func surface_at(at: Vector3) -> float:
	return FloatOnSea.surface_height(sea, at) if sea != null else 0.0


## For a save (see [Kept]): only whether it's in. One still in the water hangs from its
## arm again, so it can always be fetched.
func to_dict() -> Dictionary:
	return {"taken": true} if state == State.TAKEN else {}


func restore(data: Dictionary) -> void:
	if data.has("taken"):
		_show_taken()
		return
	transform = _home
	show()
	_hang(true)
	_reach.enabled = true
	_enter(State.HUNG)


func _show_taken() -> void:
	_enter(State.TAKEN)
	_reach.enabled = false
	hide()


func _enter(next: State) -> void:
	state = next
	_time = 0.0


# Where it swims to, out from where it hung.
func _spot() -> Vector3:
	var hung: Transform3D = (get_parent() as Node3D).global_transform * _home
	return hung.origin + swims_to


func _let_go_of_the_arm() -> void:
	_hang(false)


# The rope and the sway belong to the arm, not to a pot in the sea.
func _hang(hanging: bool) -> void:
	var lashing: Node3D = _cage.get_node_or_null("Lashing") as Node3D
	if lashing != null:
		lashing.visible = hanging
	var swing: Node3D = _cage.get_node_or_null("Swing") as Node3D
	if swing != null:
		swing.set_process(hanging)
		if not hanging:
			swing.rotation = Vector3.ZERO


func _find_middle() -> Vector3:
	var box: AABB = AABB()
	var started: bool = false
	for node: Node in _cage.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.get_path().get_concatenated_names().contains("Lashing"):
			continue
		var here: AABB = (global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		box = box.merge(here) if started else here
		started = true
	if not started:
		return Vector3.ZERO
	# Its rope sticks up a long way, so go by the bottom.
	var centre: Vector3 = box.get_center()
	return Vector3(centre.x, box.position.y + BODY, centre.z)
