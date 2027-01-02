@tool
class_name AmbienceZone
extends Node3D
## A place with its own sound (#630): the shrine wood, the clearing in it. A
## box (or ellipse) on the ground that, as the listener walks in, blends in over
## [member blend] metres:
## [br]- its own looping layers ([ZoneLoop] children),
## [br]- a mix state: it pulls named bed layers down ([member ducks]) and
##   muffles them ([member muffles]), such as the sea, wind and village,
## [br]- spot sounds that belong to it ([BedShot] with this as its zone),
## [br]- its own reverb ([member reverb], routed by an [Area3D] it makes; Godot
##   chooses a 3D sound's reverb by where the sound is, so the zone's own spot
##   sounds are kept inside it, see [method inside_point]),
## [br]- optionally a near-silence ([member silence]).
## Place it, size it, tune it from the scene file; the node's own position and
## yaw place the box. Don't scale the node.
##
## The listener is the 3D camera unless [member listener] says otherwise.

## The group every zone is in.
const GROUP: StringName = &"ambience_zones"
## What is left of every other sound at full [member silence]: a hush, not a
## mute, so the bed stays alive underneath.
const SILENCE_FLOOR: float = 0.04

## How far in [method inside_point] puts a sound, as a share of the extents.
const INSIDE: float = 0.9
## How many sides the reverb volume of an ellipse zone has.
const ELLIPSE_SIDES: int = 24

enum Shape { BOX, ELLIPSE }

## The zone's shape on the ground. An ellipse is round in x and z.
@export var shape: Shape = Shape.BOX
## Half the size (x, y, z), in metres.
@export var extents: Vector3 = Vector3(10.0, 6.0, 10.0)
## How many metres inside the edge it takes to be fully in the zone.
@export_range(0.1, 40.0, 0.1) var blend: float = 4.0
## Bed layers to pull down: layer or group name -> the gain left at full weight
## (0 to 1). For example [code]{"sea": 0.35, "wind": 0.5}[/code].
@export var ducks: Dictionary = {}
## Bed layers to muffle: layer or group name -> the cutoff in Hz at full weight
## (lower is duller). For example [code]{"sea": 900.0}[/code].
@export var muffles: Dictionary = {}
## 0 to 1: how close to silence this place pulls everything else (the bed, other
## zones' loops, other spot sounds). 1 leaves [constant SILENCE_FLOOR].
@export_range(0.0, 1.0, 0.01) var silence: float = 0.0
## The reverb of this place: "" for none, or "meadow", "wood" or "clearing"
## (see [BedLayers]).
@export var reverb: String = ""
## Where zones overlap, the higher priority's reverb wins (the clearing over the
## wood).
@export var priority: int = 0
## The weight (0 to 1) at which the zone counts as entered...
@export_range(0.0, 1.0, 0.01) var enter_at: float = 0.5
## ...and the lower weight it must fall to before it counts as left, so
## standing on its edge never flickers.
@export_range(0.0, 1.0, 0.01) var leave_at: float = 0.3
## How many seconds the weight takes to follow the listener, so a cut or a
## teleport glides instead of jumping. Zero: instantly.
@export_range(0.0, 5.0, 0.05) var response: float = 0.6
## Something to listen from instead of the camera. Tests use it.
@export var listener: Node3D

## How far in the listener is now, 0 to 1, smoothed.
var weight: float = 0.0
## Whether the listener counts as in the zone (see [member enter_at]).
var active: bool = false

var _area: Area3D = null

# Every zone in the game now. Each sound asks them all every frame.
static var _about: Array[AmbienceZone] = []


func _enter_tree() -> void:
	add_to_group(GROUP)
	_about.append(self)


func _exit_tree() -> void:
	_about.erase(self)


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_make_reverb_area()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	step(delta, listener_position())


## Moves the smoothed [member weight] towards what [param point] gives, over
## [param delta] seconds, and updates [member active].
func step(delta: float, point: Vector3) -> void:
	var target: float = weight_at(point)
	weight = target if response <= 0.0 else BedMix.approach(weight, target, delta / response)
	active = BedMix.latch(active, weight, enter_at, leave_at)


## Jumps straight to the weight at [param point], for a start or a test.
func snap(point: Vector3) -> void:
	weight = weight_at(point)
	active = BedMix.latch(false, weight, enter_at, leave_at)


## How far inside the zone [param point] (in the world) is: 0 outside or on the
## edge, rising to 1 once [member blend] metres in.
func weight_at(point: Vector3) -> float:
	var local: Vector3 = to_local(point) if is_inside_tree() else point - position
	return BedMix.blend_weight(depth_of(local), blend)


## Metres from [param local] (in the zone's own space) to the nearest edge:
## positive inside, negative outside.
func depth_of(local: Vector3) -> float:
	var up: float = extents.y - absf(local.y)
	if shape == Shape.ELLIPSE:
		return minf(BedMix.ellipse_depth(Vector2(local.x, local.z),
				Vector2(extents.x, extents.z)), up)
	return minf(minf(extents.x - absf(local.x), extents.z - absf(local.z)), up)


## [param point] (in the world) moved, if need be, to just inside the zone
## (nine tenths of its extents): where a sound that must take the zone's reverb
## is put, because Godot picks a 3D sound's reverb by where the sound is, not
## where the listener is.
func inside_point(point: Vector3) -> Vector3:
	var local: Vector3 = to_local(point) if is_inside_tree() else point - position
	var room: Vector3 = extents * INSIDE
	if shape == Shape.ELLIPSE:
		var flat: Vector2 = Vector2(local.x / maxf(room.x, 0.001), local.z / maxf(room.z, 0.001))
		if flat.length() > 1.0:
			flat = flat.normalized()
			local.x = flat.x * room.x
			local.z = flat.y * room.z
	else:
		local.x = clampf(local.x, -room.x, room.x)
		local.z = clampf(local.z, -room.z, room.z)
	local.y = clampf(local.y, -room.y, room.y)
	return to_global(local) if is_inside_tree() else local + position


## Where the ears are.
func listener_position() -> Vector3:
	if is_instance_valid(listener):
		return listener.global_position
	if is_inside_tree():
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			return camera.global_position
	return global_position


## The gain, 0 to 1, that the zones under [param tree] leave to a layer called
## any of [param names]: each zone's duck, by how far in the listener is.
static func gain_for(tree: SceneTree, names: PackedStringArray) -> float:
	var gain: float = 1.0
	for zone: AmbienceZone in zones_in(tree):
		for key: Variant in zone.ducks:
			if BedLayers.matches(names, str(key)):
				var left: float = zone.ducks[key]
				gain *= lerpf(1.0, clampf(left, 0.0, 1.0), zone.weight)
	return gain


## The cutoff, in Hz, that the zones leave to a layer called any of
## [param names]: [constant BedLayers.OPEN_HZ] when nothing muffles it.
static func cutoff_for(tree: SceneTree, names: PackedStringArray) -> float:
	var cutoff: float = BedLayers.OPEN_HZ
	for zone: AmbienceZone in zones_in(tree):
		for key: Variant in zone.muffles:
			if BedLayers.matches(names, str(key)):
				var wanted: float = zone.muffles[key]
				# Muffling is felt in octaves, so blend the cutoff that way.
				var blended: float = exp(lerpf(log(BedLayers.OPEN_HZ),
						log(maxf(wanted, 200.0)), zone.weight))
				cutoff = minf(cutoff, blended)
	return cutoff


## How much of the sound is left under the zones' silence, 1 (all) down to
## [constant SILENCE_FLOOR].
static func quiet_factor(tree: SceneTree) -> float:
	var factor: float = 1.0
	for zone: AmbienceZone in zones_in(tree):
		factor = minf(factor, 1.0 - zone.weight * zone.silence * (1.0 - SILENCE_FLOOR))
	if tree != null:
		var bed: SoundBed = tree.get_first_node_in_group(SoundBed.GROUP) as SoundBed
		if bed != null:
			factor *= 1.0 - bed.hush
	return factor


## Every zone in [param tree].
static func zones_in(tree: SceneTree) -> Array[AmbienceZone]:
	var none: Array[AmbienceZone] = []
	return _about if tree != null else none


# Routes the sounds heard from inside the zone through its reverb. Godot does it
# with an Area3D: where the listener stands in one, 3D sounds go through the
# area's reverb bus.
func _make_reverb_area() -> void:
	if reverb.is_empty():
		return
	_area = Area3D.new()
	_area.name = "ReverbArea"
	_area.priority = priority
	_area.reverb_bus_enabled = true
	_area.reverb_bus_name = BedLayers.reverb_bus(reverb)
	_area.reverb_bus_amount = 1.0
	_area.reverb_bus_uniformity = 0.5
	var body: CollisionShape3D = CollisionShape3D.new()
	if shape == Shape.ELLIPSE:
		# A prism with the ellipse's own two radii.
		var points: PackedVector3Array = PackedVector3Array()
		for i: int in ELLIPSE_SIDES:
			var angle: float = TAU * float(i) / float(ELLIPSE_SIDES)
			var round_x: float = cos(angle) * extents.x
			var round_z: float = sin(angle) * extents.z
			points.append(Vector3(round_x, -extents.y, round_z))
			points.append(Vector3(round_x, extents.y, round_z))
		var prism: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		prism.points = points
		body.shape = prism
	else:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = extents * 2.0
		body.shape = box
	_area.add_child(body)
	add_child(_area, false, Node.INTERNAL_MODE_BACK)


## The reverb area this made, or null.
func reverb_area() -> Area3D:
	return _area
