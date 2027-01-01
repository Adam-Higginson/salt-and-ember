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
##
## A rhythm can be asked of them (#644), all off by default so an existing
## swarm doesn't change: loose [member group_size] groups, each firefly on its
## own [member blink_cycle], a [member rising] share that drift up into the
## canopy and fade as they go, a [member halo_sharpness] that tightens each glow
## to a small core, and a [member thicken] that gathers them towards +X (so
## "sparse in the meadow, thick by the clearing" is one swarm turned to face
## the clearing, or several swarms). Still one MultiMesh, no lights.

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
## The fewest and most fireflies in a group: (1, 1) leaves each on its own, as
## ever. Members stay within [member group_radius] of their group's middle, and
## [member count] is still the total.
@export var group_size: Vector2i = Vector2i(1, 1):
	set(value):
		group_size = value
		_scatter()
## How far from its group's middle a member can rest, in metres.
@export_range(0.1, 10.0, 0.05, "or_greater") var group_radius: float = 1.2:
	set(value):
		group_radius = value
		_scatter()
## The shortest and longest time, in seconds, of one blink: each firefly has its
## own, so they never beat together. (0, 0) keeps the old single slow pulse.
@export var blink_cycle: Vector2 = Vector2.ZERO:
	set(value):
		blink_cycle = value
		_scatter()
## The share of them, 0 to 1, that now and then drift up into the canopy.
@export_range(0.0, 1.0, 0.01) var rising: float = 0.0:
	set(value):
		rising = value
		_scatter()
## How high a riser climbs, in metres, and how many seconds the climb takes.
@export var rise_height: float = 6.0
@export_range(2.0, 60.0, 0.5, "or_greater") var rise_time: float = 16.0
## 0 is the soft round glow; towards 1 each is a small bright core with a
## much tighter halo.
@export_range(0.0, 1.0, 0.01) var halo_sharpness: float = 0.0:
	set(value):
		halo_sharpness = value
		if multimesh != null:
			multimesh.mesh = GlowMote.quad(glow_size, halo_sharpness)
## 0 spreads them evenly over the area; towards 1 they gather on the +X side,
## the way the clearing lies.
@export_range(0.0, 1.0, 0.01) var thicken: float = 0.0:
	set(value):
		thicken = value
		_scatter()
## Fireflies near the camera shrink and dim (#657), so that up close they stay
## small sparks and never fill the frame: from [code]x[/code] metres away they
## begin to fade, and at [code]y[/code] metres they are gone. Nearer than
## [code]x[/code] only: nothing changes beyond it. (0, 0) turns it off. Needs a
## running camera, so the editor's own view isn't faded.
@export var near_fade: Vector2 = Vector2(2.5, 0.8)
## How small a firefly is made as it fades, as a share of its size (1: the size
## doesn't change, only the brightness).
@export_range(0.0, 1.0, 0.01) var near_shrink: float = 0.25
## Their colour. Its brightness is multiplied by each one's blink.
@export var color: Color = Color(1.0, 0.82, 0.4, 1.0)
## How big each glow is, in metres.
@export_range(0.02, 2.0, 0.01) var glow_size: float = 0.25:
	set(value):
		glow_size = value
		if multimesh != null:
			multimesh.mesh = GlowMote.quad(glow_size, halo_sharpness)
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
## How fast each one blinks (radians a second), and 1 for the ones that rise.
var _rates: PackedFloat32Array = PackedFloat32Array()
var _risers: PackedByteArray = PackedByteArray()
var _time: float = 0.0
# The ball of air they keep to, in this node's own space, and how long since they were drawn.
var _middle: Vector3 = Vector3.ZERO
var _across: float = 1.0
var _unplaced: float = 0.0
var _ground_followed: bool = false
var _scatter_queued: bool = false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = GlowMote.quad(glow_size, halo_sharpness)
	_scatter()


func _validate_property(property: Dictionary) -> void:
	Unsaved.not_stored(property, [&"multimesh"])


func _notification(what: int) -> void:
	# Over the ground, a moved swarm has to find the ground under it again.
	if what == NOTIFICATION_TRANSFORM_CHANGED and _ground_followed:
		_scatter_later()


func _process(delta: float) -> void:
	_time += delta
	# The scatter may hang over ground far above or below this node, so ask about where they are.
	var seen: float = InSight.share(self, global_transform * _middle, _across, 0.0)
	_unplaced += delta
	if seen <= 0.0 or (is_finite(seen) and _unplaced < InSight.SMALL_GAP):
		return
	_unplaced = 0.0
	_place()


## Where firefly [param index] is at [param time] seconds: a slow loop round
## its resting spot, in this node's own space.
func position_at(index: int, time: float) -> Vector3:
	var phase: float = _phases[index]
	var spot: Vector3 = anchors[index] + wander * Vector3(
			sin(time * 0.31 + phase), 0.35 * sin(time * 0.43 + phase * 2.0),
			cos(time * 0.27 + phase))
	if _risers[index] == 1:
		spot.y += rise_height * ease(_climb(index, time), 0.6)
	return spot


## How bright firefly [param index] is at [param time], 0 to 1.
func glow_at(index: int, time: float) -> float:
	var blink: float = 0.5 + 0.5 * sin(time * _rates[index] + _phases[index] * 3.0)
	var glow: float = dusk * (0.2 + 0.8 * blink * blink)
	if _risers[index] == 1:
		# A riser fades in at the bottom of its climb and out at the top.
		glow *= sin(_climb(index, time) * PI)
	return glow


## How far through its climb a riser is, 0 to 1 (the climb repeats).
func _climb(index: int, time: float) -> float:
	return fposmod(time / rise_time + _phases[index] / TAU, 1.0)


## How much of itself a firefly [param distance] metres from the camera keeps,
## 0 to 1: all of it from [member near_fade]'s start outwards, none at its end.
func near_factor(distance: float) -> float:
	if near_fade.x <= near_fade.y:
		return 1.0
	return smoothstep(near_fade.y, near_fade.x, distance)


## How much of itself firefly [param index] keeps at [param time] seen from
## [param camera] (a world point): see [method near_factor].
func near_factor_at(index: int, time: float, camera: Vector3) -> float:
	var world: Vector3 = global_transform * position_at(index, time)
	return near_factor(world.distance_to(camera))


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
	_rates = PackedFloat32Array()
	_risers = PackedByteArray()
	# The rhythm's own draws, apart from the swarm's, so turning it off leaves
	# an old swarm exactly where it was.
	var extra: RandomNumberGenerator = RandomNumberGenerator.new()
	extra.seed = seed_value + 7919
	var grouped: bool = group_size.y > 1
	var left_in_group: int = 0
	var middle: Vector3 = Vector3.ZERO
	var low: float = minf(height_band.x, height_band.y)
	var high: float = maxf(height_band.x, height_band.y)
	for i: int in count:
		var across: float = rng.randf_range(-0.5, 0.5)
		var flat: Vector3 = Vector3(across * area.x, 0.0, rng.randf_range(-0.5, 0.5) * area.y)
		var height: float = rng.randf_range(low, high)
		if thicken > 0.0:
			# Towards +X: the same draw, bent so more of them land that side.
			var bent: float = pow(across + 0.5, 1.0 / (1.0 + 3.0 * thicken))
			flat.x = (bent - 0.5) * area.x
		if grouped:
			if left_in_group <= 0:
				left_in_group = extra.randi_range(maxi(group_size.x, 1), group_size.y)
				middle = flat
			else:
				var turn: float = extra.randf() * TAU
				var out: float = sqrt(extra.randf()) * group_radius
				flat = middle + Vector3(cos(turn) * out, 0.0, sin(turn) * out)
				height = clampf(height, low, high)
			left_in_group -= 1
		if terrain != null:
			var world: Vector3 = global_transform * flat
			var ground: float = GroundSnap.height_or_sea(terrain, world.x, world.z)
			flat.y = to_local(Vector3(world.x, ground + height, world.z)).y
		else:
			flat.y = height
		anchors.append(flat)
		_phases.append(rng.randf() * TAU)
		var fast: float = 0.9
		if blink_cycle.y > 0.0:
			var cycle: float = extra.randf_range(maxf(minf(blink_cycle.x, blink_cycle.y), 0.2),
					maxf(blink_cycle.x, blink_cycle.y))
			fast = TAU / cycle
		_rates.append(fast)
		_risers.append(1 if rising > 0.0 and extra.randf() < rising else 0)
	multimesh.instance_count = anchors.size()
	if not anchors.is_empty():
		var room: AABB = AABB(anchors[0], Vector3.ZERO)
		for spot: Vector3 in anchors:
			room = room.expand(spot)
		room.size.y += rise_height if rising > 0.0 else 0.0
		_middle = room.get_center()
		_across = room.size.length() + 2.0 * wander
	_place()


func _place() -> void:
	if multimesh == null:
		return
	var viewer: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	for i: int in multimesh.instance_count:
		var keeps: float = 1.0
		if viewer != null:
			keeps = near_factor_at(i, _time, viewer.global_position)
		var shrunk: Basis = Basis.IDENTITY.scaled(Vector3.ONE * lerpf(near_shrink, 1.0, keeps))
		multimesh.set_instance_transform(i, Transform3D(shrunk, position_at(i, _time)))
		var tint: Color = color
		tint.a = glow_at(i, _time) * keeps
		multimesh.set_instance_color(i, tint)
