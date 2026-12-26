@tool
class_name StairFlight
extends Node3D
## Where the treads of a staircase really are, so the player's boots land on
## them. Drawn stairs are walked on as a smooth slope (a step's edge would
## catch the capsule), so without this the feet follow the slope and go
## through the steps. Any straight flight with even steps can have one.
##
## Put this node on the floor at the front edge of the bottom tread, in the
## middle, turned so its -Z climbs the stairs. Then press [b]Fit To The
## Steps[/b] in the Inspector: it measures the drawn steps and fills in the
## rest. The game draws nothing for it; the editor shows it as lines.

const GROUP: StringName = &"stair_flights"
## How far past the first and last treads the flight still has a say, so the
## first step up and the last one off are part of it.
const APPROACH: float = 0.5
## How far above or below the treads somebody can be and still be on them,
## rather than on the floor above or under the stairs.
const NEAR: float = 0.55

## How many treads there are, leaving out the floor at the top.
@export_range(1, 60) var steps: int = 12:
	set(value):
		steps = value
		_redraw()
## How much higher each tread is than the one before.
@export_range(0.02, 0.5, 0.0001, "suffix:m") var step_height: float = 0.18:
	set(value):
		step_height = value
		_redraw()
## How far on each tread's front edge is from the one before.
@export_range(0.1, 1.5, 0.0001, "suffix:m") var step_depth: float = 0.28:
	set(value):
		step_depth = value
		_redraw()
## How high the bottom tread is above the floor.
@export_range(0.0, 0.5, 0.0001, "suffix:m") var first_height: float = 0.18:
	set(value):
		first_height = value
		_redraw()
## How high the floor at the top is above the floor at the bottom.
@export_range(0.0, 20.0, 0.0001, "suffix:m") var landing_height: float = 2.16:
	set(value):
		landing_height = value
		_redraw()
@export_range(0.3, 10.0, 0.01, "suffix:m") var width: float = 1.2:
	set(value):
		width = value
		_redraw()
@export_tool_button("Fit To The Steps", "Snap") var _fit_button: Callable = fit

var _lines: MeshInstance3D


func _ready() -> void:
	add_to_group(GROUP)
	_redraw()


## The flight that [param point] (in the world) is on or stepping onto, or null.
static func at(tree: SceneTree, point: Vector3) -> StairFlight:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var flight: StairFlight = node as StairFlight
		if flight != null and flight.holds(flight.to_local(point)):
			return flight
	return null


## How far the treads run along the floor.
func run() -> float:
	return steps * step_depth


## Whether [param local] (in this node's space) is on the flight or a step from it.
func holds(local: Vector3) -> bool:
	var along: float = -local.z
	return along > -APPROACH and along < run() + APPROACH and absf(local.x) < width * 0.5 + 0.15 \
			and absf(local.y - line_at(local)) < NEAR


## The height of whatever a boot at [param local] would stand on.
func top_at(local: Vector3) -> float:
	var index: int = floori(-local.z / step_depth)
	if index < 0:
		return 0.0
	return landing_height if index >= steps else first_height + index * step_height


## The height of the even line through the middle of every tread.
func line_at(local: Vector3) -> float:
	var index: float = -local.z / step_depth - 0.5
	return clampf(first_height + index * step_height, 0.0, landing_height)


## How steep the flight is, in degrees.
func steepness() -> float:
	return rad_to_deg(atan2(step_height, step_depth))


## Measures the steps drawn here and sets everything from them, moving this
## node to the front edge of the bottom one. Returns whether it found any.
func fit() -> bool:
	var found: Dictionary[StringName, float] = measure()
	if found.is_empty():
		push_warning("%s: no steps found. Put it at the foot of the stairs, -Z up them." % name)
		return false
	position += basis * Vector3(0.0, 0.0, -found[&"start"])
	steps = int(found[&"steps"])
	step_height = found[&"step_height"]
	step_depth = found[&"step_depth"]
	first_height = found[&"first_height"]
	landing_height = found[&"landing_height"]
	if Engine.is_editor_hint():
		# So Godot asks to save it. By name, as a build has no editor.
		Engine.get_singleton(&"EditorInterface").call(&"mark_scene_as_unsaved")
	return true


## What the steps drawn ahead of this node measure: [code]start[/code] (how far
## on the first one is) and the properties by name. Empty if there are none.
func measure() -> Dictionary[StringName, float]:
	const EVERY: float = 0.01
	# How far onto the landing its height is taken: what stands further on isn't it.
	const ONTO: float = 0.3
	var tops: PackedFloat32Array = _profile(EVERY)
	# Where the height jumps is the front of a tread, and its middle its height.
	var fronts: PackedFloat32Array = []
	var heights: PackedFloat32Array = []
	var from: int = 0
	for i: int in range(1, tops.size() + 1):
		if i < tops.size() and absf(tops[i] - tops[i - 1]) < 0.05:
			continue
		# A lip narrower than a boot is trim, not a tread.
		if i - from >= 9:
			var top: float = tops[mini((from + i) / 2, from + roundi(ONTO / EVERY))]
			if heights.is_empty() or top - heights[-1] > 0.05:
				fronts.append(from * EVERY - APPROACH)
				heights.append(top)
			elif top - heights[-1] < -0.05:
				break
		from = i
	# The first flat is the floor. The treads after it are evenly spaced, so the
	# landing is the one with nothing where the next should be. Whatever comes
	# after that, a bench or another flight, isn't part of this one.
	if heights.size() < 3:
		return {}
	var spacing: float = fronts[2] - fronts[1]
	var landing: int = 2
	while landing + 1 < fronts.size() \
			and absf(fronts[landing + 1] - fronts[landing] - spacing) < spacing * 0.3:
		landing += 1
	var treads: int = landing - 1
	return {
		&"start": fronts[1],
		&"steps": float(treads),
		&"step_depth": (fronts[landing] - fronts[1]) / treads,
		&"step_height": (heights[treads] - heights[1]) / (treads - 1.0) if treads > 1 \
				else heights[2] - heights[1],
		&"first_height": heights[1],
		&"landing_height": heights[landing],
	}


# The height of what's drawn every so often up the middle of the flight, in this
# node's space. It climbs as it goes, so a ceiling or a floor above isn't it.
func _profile(every: float) -> PackedFloat32Array:
	const LONGEST: float = 24.0
	var count: int = int(LONGEST / every)
	# At each sample, every height something is drawn at.
	var hits: Array[PackedFloat32Array] = []
	hits.resize(count)
	var top_node: Node = owner if owner != null else get_parent()
	for node: Node in top_node.find_children("*", "MeshInstance3D", true, false):
		var drawn: MeshInstance3D = node as MeshInstance3D
		if drawn == _lines or drawn.mesh == null or not drawn.is_visible_in_tree():
			continue
		var to_here: Transform3D = global_transform.affine_inverse() * drawn.global_transform
		# Along two lines, as one alone can run down the gap between two planks.
		for aside: float in [0.0, 0.07]:
			_cross(to_here.translated(Vector3.LEFT * aside), drawn.mesh, every, hits)
	var tops: PackedFloat32Array = []
	var last: float = 0.0
	for heights: PackedFloat32Array in hits:
		var top: float = -INF
		for height: float in heights:
			if height > last - 0.3 and height < last + 0.45:
				top = maxf(top, height)
		if top == -INF:
			# The floor at the bottom may be the ground, which isn't a mesh.
			top = last
		tops.append(top)
		last = top
	return tops


# Adds the heights at which [param mesh] crosses the middle of the flight.
func _cross(to_here: Transform3D, mesh: Mesh, every: float, hits: Array[PackedFloat32Array]) -> void:
	var box: AABB = to_here * mesh.get_aabb()
	if box.position.x > 0.0 or box.end.x < 0.0 or box.position.z > APPROACH:
		return
	var faces: PackedVector3Array = mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = to_here * faces[i]
		var b: Vector3 = to_here * faces[i + 1]
		var c: Vector3 = to_here * faces[i + 2]
		if maxf(a.x, maxf(b.x, c.x)) < 0.0 or minf(a.x, minf(b.x, c.x)) > 0.0:
			continue
		var area: float = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(area) < 1e-9:
			continue
		var first: int = ceili((APPROACH - maxf(a.z, maxf(b.z, c.z))) / every)
		var final: int = floori((APPROACH - minf(a.z, minf(b.z, c.z))) / every)
		for k: int in range(maxi(0, first), mini(hits.size() - 1, final) + 1):
			var z: float = APPROACH - k * every
			var u: float = ((c.x - b.x) * (z - c.z) - (b.z - c.z) * c.x) / area
			var v: float = ((a.x - c.x) * (z - c.z) - (c.z - a.z) * c.x) / area
			if u >= 0.0 and v >= 0.0 and u + v <= 1.0:
				hits[k].append(u * a.y + v * b.y + (1.0 - u - v) * c.y)


# Lines along the treads, in the editor only.
func _redraw() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _lines == null:
		_lines = MeshInstance3D.new()
		_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ink: StandardMaterial3D = StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color(0.2, 1.0, 0.7)
		ink.no_depth_test = true
		_lines.material_override = ink
		add_child(_lines, false, Node.INTERNAL_MODE_BACK)
	var drawing: ImmediateMesh = ImmediateMesh.new()
	drawing.surface_begin(Mesh.PRIMITIVE_LINES)
	var half: float = width * 0.5
	for index: int in steps + 1:
		var z: float = -index * step_depth
		var top: float = landing_height if index == steps else first_height + index * step_height
		var below: float = 0.0 if index == 0 else first_height + (index - 1) * step_height
		for side: float in [-half, half]:
			drawing.surface_add_vertex(Vector3(side, below, z))
			drawing.surface_add_vertex(Vector3(side, top, z))
			drawing.surface_add_vertex(Vector3(side, top, z))
			drawing.surface_add_vertex(Vector3(side, top, z - step_depth))
		drawing.surface_add_vertex(Vector3(-half, top, z))
		drawing.surface_add_vertex(Vector3(half, top, z))
	drawing.surface_end()
	_lines.mesh = drawing
