@tool
class_name ShipState
extends Node3D
## The Salt and Ember herself, on the root of her model: ghost, or the ship she
## was. Tick [member well_kept] to see her put right. While the great lantern's
## light runs down her, GreatLanternRelit says how far it has got.
## Colours are in res://assets/placeholder/ship/paints/, one file a paint, with
## a ghost set and a kept set in each.

const _CUT: Shader = preload("res://shaders/ship/ship_paint_cut.gdshader")
const _CLOTH: Shader = preload("res://shaders/ship/ship_paint_cloth.gdshader")
const _CLOTH_CUT: Shader = preload("res://shaders/ship/ship_paint_cloth_cut.gdshader")
const _GLASS: Shader = preload("res://shaders/ship/ship_paint_glass.gdshader")
## The shader takes this, or more, as the light having reached everywhere.
const _WHOLE: float = 1000.0
const _GHOST: float = 1.0
const _KEPT: float = 2.0
## The middle of the wheel, where the builder puts it.
const _HUB: Vector3 = Vector3(0.0, 10.35, 8.7)

@export_group("Under way")
## How far what hangs aboard swings to each side as she rolls, in degrees, and how
## long one roll takes. The lanterns, garlic and herbs are [Swinging] nodes with
## the same period, so everything goes together.
@export_range(0.0, 12.0) var roll_degrees: float = 5.5
@export var roll_period: float = 6.5
@export_group("")
@export var well_kept: bool = false:
	set(value):
		well_kept = value
		if is_node_ready():
			light_from(Vector3.ZERO, 1.0 if value else 0.0, value)

## How hard the wind blows on her sails, 0 to 1.
var wind: float = 0.0
## Turns she has rolled through since the start.
var turns: float = 0.0

var _wheel: MeshInstance3D = null
var _parts: Array[MeshInstance3D] = []
## Whose each part is: 0 both ships', or [constant _GHOST] or [constant _KEPT].
var _whose: Array[float] = []
## The paint each of the ghost's and the kept ship's own pieces wears while the
## light spreads: its own, cut off at the light's edge.
var _cut_paint: Dictionary[Material, ShaderMaterial] = {}
## Pieces somebody has taken from where they were: not drawn, whatever the light does.
var _taken: Array[MeshInstance3D] = []
var _cutting: bool = false
## Frames left of drawing the cut paint unseen, so it's ready when it's needed.
var _warming: int = 0
var _source: Vector3 = Vector3.ZERO
var _reach: float = 0.0
var _all: bool = false


func _ready() -> void:
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		_parts.append(part)
		_whose.append(_only(part))
		if part.name == &"Wheel":
			_wheel = part
		part.set_instance_shader_parameter(&"only", _only(part))
		if _only(part) == 0.0:
			continue
		for i: int in part.mesh.get_surface_count():
			var own: ShaderMaterial = part.mesh.surface_get_material(i) as ShaderMaterial
			# Glass fades rather than being cut.
			if own != null and own.shader != _GLASS and not _cut_paint.has(own):
				var worn: ShaderMaterial = own.duplicate() as ShaderMaterial
				worn.shader = _CLOTH_CUT if own.shader == _CLOTH else _CUT
				_cut_paint[own] = worn
	if not Engine.is_editor_hint():
		_warming = 3
		_seen_anyway(300.0)
	light_from(Vector3.ZERO, 1.0 if well_kept else 0.0, well_kept)


func _process(delta: float) -> void:
	if not Engine.is_editor_hint():
		_roll(delta)
	if _warming > 0:
		_warming -= 1
		if _warming == 0:
			_seen_anyway(1.0)  # room for what sways
			light_from(_source, _reach, _all)


## How far she leans now, -1 to 1: what candle flames lean by.
func lean() -> float:
	return sin(TAU * turns)


# She never moves herself, so all that does aboard is what the sea would swing.
func _roll(delta: float) -> void:
	turns += delta / maxf(roll_period, 0.1)
	var swing: Vector4 = Vector4(turns, deg_to_rad(roll_degrees), wind, 0.0)
	for part: MeshInstance3D in _parts:
		if is_instance_valid(part):
			part.set_instance_shader_parameter(&"swing", swing)
	var t: float = TAU * turns
	if _wheel != null:  # nobody at the helm: it hunts to and fro
		_turn_about(_wheel, _HUB, Vector3(0.0, 0.0, 0.42 * sin(t * 0.37) + 0.13 * sin(t * 1.1 + 1.0)), 0.0)


func _turn_about(part: MeshInstance3D, middle: Vector3, by: Vector3, lift: float) -> void:
	var turned: Basis = Basis.from_euler(by)
	part.transform = Transform3D(turned, middle - turned * middle + Vector3(0.0, lift, 0.0))


## Takes [param part] of her away for good, or puts it back if not [param gone].
func take(part: MeshInstance3D, gone: bool = true) -> void:
	_taken.erase(part)
	if gone:
		_taken.append(part)
	light_from(_source, _reach, _all)


## Shows her with the light having run [param reach] metres from [param source],
## or having reached all of her if [param whole].
func light_from(source: Vector3, reach: float, whole: bool) -> void:
	_source = source
	_reach = reach
	_all = whole
	if _warming > 0 and not whole and reach <= 0.0:
		reach = 0.001  # dark still, but in the cut paint
		source = Vector3(0.0, -1000.0, 0.0)
	var spreading: bool = reach > 0.0 and not whole
	for i: int in _parts.size():
		var part: MeshInstance3D = _parts[i]
		if not is_instance_valid(part):
			continue  # a prop dressed again in the editor
		var only: float = _whose[i]
		part.visible = part not in _taken \
				and (only == 0.0 or spreading or (only == _KEPT) == whole)
		part.set_instance_shader_parameter(&"source", source)
		part.set_instance_shader_parameter(&"reach", _WHOLE if whole else reach)
		if only != 0.0 and spreading != _cutting:
			_cut(part, spreading)
	_cutting = spreading


## Draws even the parts the camera can't see, so their paint is ready too.
func _seen_anyway(margin: float) -> void:
	for part: MeshInstance3D in _parts:
		if is_instance_valid(part):
			part.extra_cull_margin = margin


func _only(part: MeshInstance3D) -> float:
	var named: String = part.name
	return _GHOST if named.ends_with("Ghost") else _KEPT if named.ends_with("Kept") else 0.0


## Cutting costs more to draw, so that paint is only worn while the light spreads.
func _cut(part: MeshInstance3D, wanted: bool) -> void:
	for i: int in part.mesh.get_surface_count():
		var worn: ShaderMaterial = _cut_paint.get(part.mesh.surface_get_material(i))
		part.set_surface_override_material(i, worn if wanted else null)
