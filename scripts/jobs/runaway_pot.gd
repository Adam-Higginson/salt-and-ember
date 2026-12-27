class_name RunawayPot
extends TugCatch
## One of Tom's crab pots (#1029). Reach for it and the crab inside swims off with the
## whole thing, so you hook it with the launchers and pull it back in. Everybody has to do
## it, so nothing about it can be lost: a yank at the wrong moment only lets out some chain,
## it waits within reach, and each shot that misses makes it easier to hook.
##
## One with a [member route] goes further: it makes off along it and wedges itself at the
## end, out of the hook's reach, so you have to go there and pull it free first.
##
## [member flag] remembers it's in. One still in the water when you leave hangs from its arm
## again, so it can always be fetched.
##
## Children: [code]Cage[/code], the hanging pot, [code]Crab[/code], who sits in it, and
## [code]Reach[/code], the [Interactable3D]. Only somebody with the launchers can start it.

## Emitted when it goes into the water.
signal bolted
## Emitted when it's been pulled in.
signal hauled

enum State { HUNG, JERKING, FALLING, DASHING, WEDGED, SWIMMING, HOOKED, TAKEN }

const LAUNCHERS: HandTool = preload("res://data/tools/chain_launchers.tres")
## How long it shakes on its rope, and then falls, in seconds.
const JERK_SECONDS: float = 0.7
const FALL_SECONDS: float = 0.55
const PACE: float = 4.5
const IDLE_PACE: float = 0.7
const DASH_PACE: float = 7.0
## What each missed shot adds, in degrees, and how many count; and how much nearer it has
## come by the last of them, as a share of the way.
const HELP_EACH: float = 1.5
const HELP_AT_FIRST: float = 1.0
const MOST_MISSES: int = 4
const COMES_NEARER: float = 0.35
## How far the middle of the pot rides above the water, in metres, so you can pick it out.
const RIDES: float = 0.1
## How far the middle of the pot itself is above its bottom, in metres.
const BODY: float = 0.25
## How often it kicks up spray as it goes, in seconds.
const SPRAY_EVERY: float = 0.35
## How fast what was left of how it lay before dies away, per second.
const SETTLE: float = 8.0
## How fast the crab in it scrabbles about.
const SCRABBLE: float = 23.0

## What the prompt says.
@export var prompt_text: String = "Haul up the crab pot"
## The story flag that says it's in.
@export var flag: StringName = &""
## Where it stands once it's in. Without one, it's gone.
@export var stand: Marker3D
## The one to fetch first, if any, and what this one says until then.
@export var after: RunawayPot
@export var wait_text: String = "Fetch the smaller one first"
## Where it makes off to first, one marker after another; it wedges at the last. Above the
## water there, if that's a ledge.
@export var route: Array[Marker3D] = []
@export var free_text: String = "Pull the pot free"
## What the words above the toolbar say while it's wedged and you're not beside it.
@export var follow_text: String = ""
## Where it swims to, from where it hangs, or is pulled free. Keep it well inside [constant HookAim.REACH].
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
var _leg: int = 0
var _freed: bool = false
var _misses: int = 0
# How much higher and more tipped it still is than it should be, from what it did before.
var _fresh: bool = false
var _high: float = 0.0
var _tilt: float = 0.0
# Where it swims about: out from here.
var _base: Vector3 = Vector3.ZERO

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
	_reach.describe_interact = func(_who: Player3D) -> String: return prompt()
	_reach.interacted.connect(func(_who: Player3D) -> void: bolt())
	add_to_group(KeyHint.GROUP)
	Game.dialogue.restored.connect(_go_by_the_flag)
	# Its arm, its stand and the sea may come after it in the tree.
	_go_by_the_flag.call_deferred()


## Whether reaching for it would set it off: it's hanging there, or wedged, and you've
## something to fetch it back with.
func may_start() -> bool:
	return state in [State.HUNG, State.WEDGED] and _has_launchers() and not _must_wait()


func prompt() -> String:
	if not Game.dialogue.is_set(LAUNCHERS.owned_flag):
		return ""
	if state in [State.HUNG, State.WEDGED] and not _has_launchers():
		return "Make room on your toolbar for the launchers"
	match state:
		State.HUNG:
			return wait_text if _must_wait() else prompt_text
		State.WEDGED:
			return free_text
	return ""


## What [KeyHint] says while there's a shot to take.
func hud_hint() -> String:
	if _who() == null or not _who().controls_enabled:
		return ""
	var away: float = _who().global_position.distance_to(mouth())
	if state == State.SWIMMING and away < HookAim.REACH + 4.0:
		return "Hold, aim at the crab pot and fire"
	if state == State.WEDGED and away > 6.0 and away < 30.0:
		return follow_text
	return ""


func hud_hint_action() -> StringName:
	return &"interact"


## The crab takes fright and makes off with the pot. Returns whether it did.
func bolt() -> bool:
	if not may_start():
		return false
	# Whatever was in your hand, it's these you need now.
	LentTool.take_up(_who(), LAUNCHERS)
	_reach.enabled = false
	_freed = state == State.WEDGED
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
				if route.is_empty() or _freed:
					_enter(State.SWIMMING)
				else:
					_leg = 0
					_enter(State.DASHING)
		State.DASHING:
			_dash(delta)
		State.WEDGED:
			var there: Marker3D = route[route.size() - 1]
			_ride(there.global_position, -there.global_basis.z, sin(_time * 9.0) * 0.12, delta)
		State.SWIMMING:
			_swim(delta)


func _dash(delta: float) -> void:
	var goal: Vector3 = route[_leg].global_position
	var here: Vector3 = mouth()
	var to: Vector3 = (goal - here).slide(Vector3.UP)
	var step: Vector3 = to.limit_length(DASH_PACE * delta)
	var at: Vector3 = here + step
	var last: bool = _leg == route.size() - 1
	# Up onto its ledge at the end.
	at.y = lerpf(goal.y, surface_at(at) + RIDES, smoothstep(0.0, 1.2, to.length())) if last \
			else surface_at(at) + RIDES
	_ride(at, step if step.length() > 0.001 else to, sin(_time * 11.0) * 0.2, delta)
	_kick_up(delta, at, SPRAY_EVERY * 0.5)
	if to.length() > 0.15:
		return
	if last:
		_base = goal
		_reach.enabled = true
		_enter(State.WEDGED)
	else:
		_leg += 1


func _kick_up(delta: float, at: Vector3, every: float) -> void:
	_spray -= delta
	if _spray <= 0.0:
		_spray = every
		WaterSplash.make(get_parent(), Vector3(at.x, surface_at(at), at.z), 0.7, true)


func _swim(delta: float) -> void:
	var goal: Vector3 = _spot() + Vector3(sin(_time * 0.9), 0.0, sin(_time * 1.7) * 0.5) * wanders
	var here: Vector3 = mouth()
	var to: Vector3 = (goal - here).slide(Vector3.UP)
	var pace: float = PACE if to.length() > wanders * 1.5 else IDLE_PACE
	var step: Vector3 = to.limit_length(pace * delta)
	var at: Vector3 = here + step
	at.y = surface_at(at) + RIDES
	_ride(at, step if step.length() > 0.001 else swims_to, sin(_time * 6.0) * 0.1, delta)
	_kick_up(delta, at, SPRAY_EVERY if pace > IDLE_PACE else SPRAY_EVERY * 4.0)


# Lies there, easing out of however it lay when it started this.
func _ride(at: Vector3, way: Vector3, roll: float, delta: float) -> void:
	if _fresh:
		_fresh = false
		_high = mouth().y - at.y
		_tilt = asin(clampf(global_basis.x.normalized().y, -1.0, 1.0)) - roll
	var left: float = exp(-SETTLE * delta)
	_high *= left
	_tilt *= left
	lie(at + Vector3.UP * _high, turned(way, delta), roll + _tilt)


func called() -> String:
	return "the crab pot"


func yanks() -> int:
	return pulls


func is_forgiving() -> bool:
	return true


func needs_room() -> bool:
	return false


func aim_help() -> float:
	return HELP_AT_FIRST + HELP_EACH * _misses


func missed() -> void:
	if state == State.SWIMMING:
		_misses = mini(_misses + 1, MOST_MISSES)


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
	if flag != &"":
		Game.dialogue.set_flag(flag)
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


func _has_launchers() -> bool:
	return Game.dialogue.is_set(LAUNCHERS.owned_flag) and _who() != null \
			and _who().toolbar.has_tool(LAUNCHERS.id)


func _must_wait() -> bool:
	return after != null and after.state != State.TAKEN


func _who() -> Player3D:
	return get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D


# On its stand if it's in, or else hung up on its arm.
func _go_by_the_flag() -> void:
	if not is_inside_tree():
		return
	if flag != &"" and Game.dialogue.is_set(flag):
		_show_taken()
		return
	transform = _home
	_base = global_position
	_misses = 0
	_freed = false
	show()
	_hang(true)
	_reach.enabled = true
	_enter(State.HUNG)


func _show_taken() -> void:
	_enter(State.TAKEN)
	_reach.enabled = false
	_hang(false)
	if stand == null:
		hide()
	else:
		lie(stand.global_position + Vector3.UP * BODY, -stand.global_basis.z, 0.0)


func _enter(next: State) -> void:
	state = next
	_time = 0.0
	_fresh = true


# Where it swims to. It comes nearer to anybody who keeps missing.
func _spot() -> Vector3:
	return _base + swims_to * (1.0 - COMES_NEARER * _misses / MOST_MISSES)


func _let_go_of_the_arm() -> void:
	_hang(false)


# The rope and the sway belong to the arm, not to a pot in the sea.
func _hang(hanging: bool) -> void:
	var lashing: Node3D = _cage.get_node_or_null("Lashing") as Node3D
	if lashing != null:
		lashing.visible = hanging
	var line: Node3D = _cage.find_child("Line", true, false) as Node3D
	if line != null:
		line.visible = hanging
	var swing: Node3D = _cage.get_node_or_null("Swing") as Node3D
	if swing != null:
		swing.set_physics_process(hanging)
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
