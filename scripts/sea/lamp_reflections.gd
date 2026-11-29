class_name LampReflections
extends Node
## Warm light on the water (#274): every lit lamp and window lays a long,
## wobbly streak of golden light on the dusk sea. This node keeps the list of
## lights and hands the water shader where each one is, how bright and what
## colour, every frame; the shader (lamp_light() in
## shaders/water.gdshaderinc, the see-through dusk water only) draws the
## streaks on the waves.
##
## It finds the lights itself, under [member search]: each [Lantern]'s
## light, each [BuoyLamp]'s, and every OmniLight3D called WindowLight (the
## cottages' windows). A light that's off (hidden, as a [Lantern] that's
## put out hides its light) or has no energy has no streak, so streaks
## follow the lamps going out and coming on, and move as a lantern swings.

## As many lights as the shader takes (LAMP_LIMIT in water.gdshaderinc).
const LIMIT: int = 16
## What a cottage's window light is called.
const WINDOW_LIGHT: StringName = &"WindowLight"

## Whether the streaks are drawn at all.
@export var enabled: bool = true:
	set(value):
		enabled = value
		if is_node_ready() and not enabled:
			_clear()
## The sea that shows them (its material must be the see-through water,
## shaders/water_clear.gdshader). Left empty, the first in the "sea" group.
@export var sea: GeometryInstance3D
## Where to look for lights. Left empty, this node's parent.
@export var search: Node
## Multiplies each light's own colour for its streak. Below 1 in green and
## blue makes the lamps' light on the water warmer than the sun's.
@export var tint: Color = Color(1.0, 0.8, 0.5)
## A light higher than [member fade_from] metres above the water starts
## losing its streak, and has none by [member fade_to]: a window up the
## hill is mostly hidden from the water by the land, and its streak would
## fall in the wrong place.
@export var fade_from: float = 6.0
@export var fade_to: float = 11.0

## The lights that can make a streak, found under [member search].
var lights: Array[OmniLight3D] = []

var _shining: Array[OmniLight3D] = []
var _material: ShaderMaterial = null


func _ready() -> void:
	if search == null:
		search = get_parent()
	if sea == null:
		sea = get_tree().get_first_node_in_group(&"sea") as GeometryInstance3D
	if sea != null:
		_material = sea.material_override as ShaderMaterial
	find_lights()
	get_tree().node_added.connect(_on_node_added)


func _process(_delta: float) -> void:
	if enabled:
		refresh()


func _exit_tree() -> void:
	# The water's material is shared and outlives the scene: leave it dark.
	_clear()


## Looks for every light under [member search] again.
func find_lights() -> void:
	lights.clear()
	if search != null:
		_gather(search)


## The lights shining on the water now, in the order the shader has them.
func shining() -> Array[OmniLight3D]:
	return _shining


## How strongly [param light] reflects on the water now: its energy, faded
## the higher it is, or 0 if it's off.
func strength_of(light: OmniLight3D) -> float:
	if not is_instance_valid(light) or not light.is_visible_in_tree():
		return 0.0
	var water: float = sea.global_position.y if sea != null else 0.0
	var high: float = light.global_position.y - water
	if high <= 0.0:
		return 0.0
	var fade: float = 1.0 - smoothstep(fade_from, fade_to, high)
	return maxf(light.light_energy, 0.0) * fade


## Hands the water the lights shining now: where each is, how bright, and
## its colour.
func refresh() -> void:
	_shining.clear()
	# Forget any light that has gone (a scene part freed).
	for index: int in range(lights.size() - 1, -1, -1):
		if not is_instance_valid(lights[index]):
			lights.remove_at(index)
	var spots: PackedVector4Array = PackedVector4Array()
	var colours: PackedVector4Array = PackedVector4Array()
	for light: OmniLight3D in lights:
		if _shining.size() >= LIMIT:
			break
		var strength: float = strength_of(light)
		if strength <= 0.0:
			continue
		_shining.append(light)
		var at: Vector3 = light.global_position
		spots.append(Vector4(at.x, at.y, at.z, strength))
		var colour: Color = (light.light_color * tint).srgb_to_linear()
		colours.append(Vector4(colour.r, colour.g, colour.b, 1.0))
	while spots.size() < LIMIT:
		spots.append(Vector4.ZERO)
		colours.append(Vector4.ZERO)
	if _material == null:
		return
	_material.set_shader_parameter(&"lamp_count", _shining.size())
	_material.set_shader_parameter(&"lamp_spot", spots)
	_material.set_shader_parameter(&"lamp_color", colours)


func _clear() -> void:
	_shining.clear()
	if _material != null:
		_material.set_shader_parameter(&"lamp_count", 0)


func _gather(node: Node) -> void:
	var light: OmniLight3D = _light_of(node)
	if light != null and not lights.has(light):
		lights.append(light)
	for child: Node in node.get_children():
		_gather(child)


# The light [param node] gives the water, if it's one that does.
func _light_of(node: Node) -> OmniLight3D:
	if node is Lantern:
		return node.get_node_or_null(^"Light") as OmniLight3D
	if node is BuoyLamp:
		return (node as BuoyLamp).light
	if node is OmniLight3D and node.name == WINDOW_LIGHT:
		return node as OmniLight3D
	return null


func _on_node_added(node: Node) -> void:
	# A lamp hung up after the scene started: take it in once it's ready.
	if search == null or not search.is_ancestor_of(node):
		return
	if node is Lantern or node is BuoyLamp or (node is OmniLight3D and node.name == WINDOW_LIGHT):
		_take_in.call_deferred(node)


func _take_in(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var light: OmniLight3D = _light_of(node)
	if light != null and not lights.has(light):
		lights.append(light)
