@tool
class_name Grip
extends StaticBody3D
## A post with an iron ring for the chain launchers (#904): hook it and you're
## swung up and set on your feet beside it. Every one looks the same, so that
## seeing cream rope round a post means "this leads somewhere".
##
## Drag [code]scenes/props/home/grip.tscn[/code] to the edge of something high,
## turn it so the ring faces where you'd fire from, and put its Landing where
## you should end up. It and the Landing sit themselves on the ground. Keep it
## 12 metres or less from there (the chain reaches 15), unless it's meant to be
## out of reach until you have the longer chain.

const GROUP: StringName = &"grips"
## How far out from the ring, and above where you land, the chain swings you, so
## that you clear the edge.
const CLEAR: float = 0.9
const LIFT: float = 0.45
## How far above and below the marker the ground to land on may be, in metres.
const ABOVE: float = 2.5
const BELOW: float = 4.0

## The ring the view turns to once you're set down here, where the next hop is overhead
## and you'd not see it.
@export var shows: Grip
## How much further off the middle of the view it can still be hooked, in degrees, for one
## that everybody has to manage.
@export_range(0.0, 8.0, 0.5) var help: float = 0.0
## Whether you hang from the ring itself, and go wherever it goes, rather than being set down.
@export var hangs: bool = false
## Whether it carries you somewhere. A press that isn't aimed won't drop you from it while the
## next ring is in view, even when it has stopped for a moment.
@export var travels: bool = false

@onready var _ring: Marker3D = $Ring
@onready var _landing: Marker3D = $Landing


func _ready() -> void:
	add_to_group(GROUP)


## Where the hook bites.
func ring() -> Vector3:
	return _ring.global_position


## Which way the ring faces, flat along the ground.
func out() -> Vector3:
	return global_basis.z.slide(Vector3.UP).normalized()


## Where you're set down, whoever of [param ignoring] is standing there.
func landing(ignoring: Array[RID] = []) -> Vector3:
	var at: Vector3 = _landing.global_position
	if not is_inside_tree() or Engine.is_editor_hint():
		return at
	var past: Array[RID] = [get_rid()]
	past.append_array(ignoring)
	var look: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			at + Vector3.UP * ABOVE, at + Vector3.DOWN * BELOW, HookAim.SOLID, past)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(look)
	if not hit.is_empty():
		at = hit["position"]
	return at


## What hooking it does.
func caught(who: Player3D = null) -> HookCatch:
	var found: HookCatch = HookCatch.new()
	found.kind = HookCatch.Kind.LAND
	found.point = ring()
	if hangs:
		found.kind = HookCatch.Kind.HANG
		found.out = out()
		found.goal = found.point + found.out * HookAim.OUT + Vector3.DOWN * HookAim.HANG
		found.help = help
		found.carrier = self
		return found
	var ignoring: Array[RID] = []
	if who != null:
		ignoring.append(who.get_rid())
	found.goal = landing(ignoring)
	found.out = out()
	found.has_over = true
	found.is_ring = true
	found.shows = shows
	found.help = help
	found.over = Vector3(found.point.x, found.goal.y + LIFT, found.point.z) + found.out * CLEAR
	return found
