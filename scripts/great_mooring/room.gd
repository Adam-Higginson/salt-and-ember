extends "res://scripts/great_mooring/blockout.gd"
## Each space owns its puzzle. The expedition carries only completed milestones.
## Places are given in the space's own coordinates, wherever it stands.

signal recorded

var player: Player3D
var clem: Crewmate
var flags: Dictionary[String, bool] = {}
## Whether Clem keeps to the player here, when they are together.
var follow: bool = true
var prompt: String = ""
## Asks for the air to drop back for this many seconds, so that something is heard.
var holds_breath: float = 0.0
var _closest: float = INF
var _target: Vector3
var _choice: Vector3
var _pressed: bool


func advance(delta: float) -> void:
	# Use last frame's visible choice so overlapping handles never both activate.
	_pressed = not prompt.is_empty() and Input.is_action_just_pressed(&"interact")
	_choice = _target
	_closest = INF
	prompt = ""
	tick(delta)


## Each physics tick while the player is in this space.
func tick(_delta: float) -> void:
	pass


## The player has just come in, on foot or from a save.
func arrived() -> void:
	pass


func done(key: String) -> bool:
	return flags.get(key, false)


func mark(key: String) -> void:
	if not done(key):
		flags[key] = true
		recorded.emit()


func use(at: Vector3, label: String, reach: float = 2.1) -> bool:
	var distance: float = here().distance_to(at)
	if distance > reach or not player.controls_enabled:
		return false
	if distance < _closest:
		_closest = distance
		_target = at
		prompt = label
	if _pressed and at.distance_to(_choice) < 0.35:
		_pressed = false
		return true
	return false


func near(at: Vector3, reach: float = 2.1) -> bool:
	return here().distance_to(at) < reach


## Where the player is, in this space's coordinates.
func here() -> Vector3:
	return to_local(player.global_position)


func lamp(at: Vector3, color: Color = GLOW, reach: float = 8.0, energy: float = 2.0) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	# A soft sheen on a wet floor, never a white spot.
	light.light_specular = 0.2
	add_child(light)
	return light


func _roof_light(source: Vector3, target: Vector3, energy: float = 0.29) -> void:
	var beam_material: ShaderMaterial = ShaderMaterial.new()
	beam_material.shader = preload("res://shaders/great_mooring/sunbeam.gdshader")
	beam_material.set_shader_parameter(&"colour", Color("ffdfa3"))
	beam_material.set_shader_parameter(&"energy", energy)
	beam_material.set_shader_parameter(&"flash", 0.65)
	beam_material.set_shader_parameter(&"fade", 1.9)
	beam_material.set_shader_parameter(&"soft", 6.5)
	var beam: CylinderMesh = CylinderMesh.new()
	beam.material = beam_material
	beam.top_radius = 0.4
	beam.bottom_radius = 2.3
	beam.height = source.distance_to(target)
	beam.cap_top = false
	beam.cap_bottom = false
	var shaft: MeshInstance3D = MeshInstance3D.new()
	shaft.mesh = beam
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.position = source.lerp(target, 0.5)
	shaft.basis = Basis(Quaternion(Vector3.UP, (source - target).normalized()))
	add_child(shaft)
