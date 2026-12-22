extends Node3D
## One of the Returners' ships in the storm (#834): the hull, rig and bow
## lantern you see through the summit's spyglass (scripts/sea/spyglass_vessel.gd),
## painted for the night. It stands in for the plain far ship it rides on, which
## still does the rolling, and gives it back when it goes.

const FLAGSHIP: PackedScene = preload("res://assets/placeholder/fleet/flagship.glb")
const BRIG: PackedScene = preload("res://assets/placeholder/fleet/escort.glb")
const CUTTER: PackedScene = preload("res://assets/placeholder/fleet/cutter.glb")
const PAINT: Shader = preload("res://shaders/night_ship.gdshader")
## Where the flame hangs in the lantern.
const FLAME: Vector3 = Vector3(0.0, -0.126, 0.0)

## How bright the flares and the lightning are on her, 0 to 1.
var flare: float = 0.0
var flash: float = 0.0
## How much of her the fog has taken, 0 to 1.
var taken: float = 0.0

var _body: Node3D
var _was_visible: bool = true
var _model: Node3D
var _lantern: Node3D
var _coats: Array[ShaderMaterial] = []
var _time: float = 0.0


func board(ship: FarShip, phase: float) -> void:
	_time = phase
	_body = ship.get_node(^"Body") as Node3D
	_was_visible = _body.visible
	_body.hide()
	ship.add_child(self)
	_model = FLAGSHIP.instantiate() as Node3D
	add_child(_model)
	if ship.masts < 3:
		_fit_rig(BRIG if ship.masts == 2 else CUTTER)
	for node: Node in _model.get_children():
		var part: MeshInstance3D = node as MeshInstance3D
		if part != null:
			_paint(part, phase)
	_lantern = _model.get_node(^"Lantern") as Node3D
	_process(0.0)


## Where her bow lantern's flame is, in the world.
func flame() -> Vector3:
	return _lantern.to_global(FLAME)


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(_body):
		_model.transform = _body.transform
	# It hangs, so it swings against her roll.
	_lantern.rotation.z = 0.16 * sin(_time * 1.6) - _model.rotation.z
	_lantern.rotation.x = 0.1 * sin(_time * 1.25)
	for coat: ShaderMaterial in _coats:
		coat.set_shader_parameter(&"flare", flare)
		coat.set_shader_parameter(&"flash", flash)
		coat.set_shader_parameter(&"taken", taken)


func _exit_tree() -> void:
	if is_instance_valid(_body):
		_body.visible = _was_visible


# The escorts are the same hull and lantern under a different rig.
func _fit_rig(rig: PackedScene) -> void:
	for part: String in ["Linen", "Spars", "Standard"]:
		_model.get_node(part).free()
	var masts: Node = rig.instantiate()
	for part: Node in masts.get_children():
		part.owner = null
		part.reparent(_model, false)
	masts.free()
	(_model.get_node(^"Standard") as Node3D).scale = Vector3.ONE * 0.7


func _paint(part: MeshInstance3D, phase: float) -> void:
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i: int in part.mesh.get_surface_count():
		var was: StandardMaterial3D = part.mesh.surface_get_material(i) as StandardMaterial3D
		var coat: ShaderMaterial = ShaderMaterial.new()
		coat.shader = PAINT
		coat.set_shader_parameter(&"pigment", was.albedo_color)
		coat.set_shader_parameter(&"lamp", was.resource_name == "Fire")
		coat.set_shader_parameter(&"linen", was.resource_name == "Canvas")
		coat.set_shader_parameter(&"pennant", was.resource_name == "Flag")
		coat.set_shader_parameter(&"wind_offset", phase)
		part.set_surface_override_material(i, coat)
		_coats.append(coat)
