@tool
class_name Fireflies
extends MultiMeshInstance3D
## A swarm of fireflies, placed and tuned from the scene (#631): [member count]
## soft glows, spread over a rectangle round this node, hanging low over the
## ground in a [member height_band] and wandering in slow loops, each blinking
## in its own time. They are the home island's dusk motes ([DuskMotes]) as a
## placeable thing.
##
## Where there is island terrain they hang over the ground (the band is metres
## above it); without terrain the band is above this node.

## How many fireflies.
@export_range(0, 400) var count: int = 40:
	set(value):
		count = value
		_scatter()
## The size (x, z) of the rectangle they are spread over, centred on this node
## and turned with it, in metres.
@export var area: Vector2 = Vector2(20.0, 20.0):
	set(value):
		area = value
		_scatter()
## The lowest and highest they hang above the ground, in metres.
@export var height_band: Vector2 = Vector2(0.4, 1.8):
	set(value):
		height_band = value
		_scatter()
## Their colour. Its brightness is multiplied by each one's blink.
@export var color: Color = Color(1.0, 0.82, 0.4, 1.0)
## How big each glow is, in metres.
@export_range(0.02, 2.0, 0.01) var glow_size: float = 0.25:
	set(value):
		glow_size = value
		if multimesh != null:
			multimesh.mesh = GlowMote.quad(glow_size)
## How far each one wanders from its spot, in metres.
@export_range(0.0, 3.0, 0.05) var wander: float = 0.7
## 1: glowing, 0: gone. Lower it as the evening goes.
@export_range(0.0, 1.0) var dusk: float = 1.0:
	set(value):
		dusk = value
		visible = dusk > 0.02
## Where the swarm is the same from run to run.
@export var seed_value: int = 631:
	set(value):
		seed_value = value
		_scatter()
## Whether they hang over the island's terrain, where there is some.
@export var follow_ground: bool = true:
	set(value):
		follow_ground = value
		_scatter()

## Where each one rests, in this node's own space.
var anchors: PackedVector3Array = PackedVector3Array()

var _phases: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0
var _ground_followed: bool = false
var _scatter_queued: bool = false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = GlowMote.quad(glow_size)
	_scatter()


func _validate_property(property: Dictionary) -> void:
	Unsaved.not_stored(property, [&"multimesh"])


func _notification(what: int) -> void:
	# Over the ground, a moved swarm has to find the ground under it again.
	if what == NOTIFICATION_TRANSFORM_CHANGED and _ground_followed:
		_scatter_later()


func _process(delta: float) -> void:
	_time += delta
	_place()


## Where firefly [param index] is at [param time] seconds: a slow loop round
## its resting spot, in this node's own space.
func position_at(index: int, time: float) -> Vector3:
	var phase: float = _phases[index]
	return anchors[index] + wander * Vector3(
			sin(time * 0.31 + phase), 0.35 * sin(time * 0.43 + phase * 2.0),
			cos(time * 0.27 + phase))


## How bright firefly [param index] is at [param time], 0 to 1.
func glow_at(index: int, time: float) -> float:
	var blink: float = 0.5 + 0.5 * sin(time * 0.9 + _phases[index] * 3.0)
	return dusk * (0.2 + 0.8 * blink * blink)


func _scatter_later() -> void:
	if _scatter_queued:
		return
	_scatter_queued = true
	_scatter.call_deferred()


func _scatter() -> void:
	_scatter_queued = false
	if multimesh == null:
		return
	var terrain: Terrain3D = null
	if follow_ground and is_inside_tree():
		terrain = GroundSnap.terrain_in(get_tree())
	_ground_followed = terrain != null
	set_notify_transform(_ground_followed)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	anchors = PackedVector3Array()
	_phases = PackedFloat32Array()
	var low: float = minf(height_band.x, height_band.y)
	var high: float = maxf(height_band.x, height_band.y)
	for i: int in count:
		var flat: Vector3 = Vector3(rng.randf_range(-0.5, 0.5) * area.x, 0.0,
				rng.randf_range(-0.5, 0.5) * area.y)
		var height: float = rng.randf_range(low, high)
		if terrain != null:
			var world: Vector3 = global_transform * flat
			var ground: float = GroundSnap.height_or_sea(terrain, world.x, world.z)
			flat.y = to_local(Vector3(world.x, ground + height, world.z)).y
		else:
			flat.y = height
		anchors.append(flat)
		_phases.append(rng.randf() * TAU)
	multimesh.instance_count = anchors.size()
	_place()


func _place() -> void:
	if multimesh == null:
		return
	for i: int in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, position_at(i, _time)))
		var tint: Color = color
		tint.a = glow_at(i, _time)
		multimesh.set_instance_color(i, tint)
