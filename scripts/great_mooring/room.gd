extends "res://scripts/great_mooring/blockout.gd"
## Each room owns its puzzle. The expedition carries only completed milestones.

signal travelled(destination: int)
signal recorded
signal message_sent(message: String, seconds: float)

var player: Player3D
var clem: Crewmate
var previous: int
var room_id: int
var flags: Dictionary[String, bool] = {}
var linked_entrance: bool = false
var follow: bool = true
var spawn: Vector3 = Vector3(0, 0.05, 8)
var look: Vector3 = Vector3.ZERO
var prompt: String = ""
var _closest: float = INF
var _target: Vector3
var _choice: Vector3
var _pressed: bool


func _ready() -> void:
	super._ready()
	# The hall has its own skylight. The lake has its own distance fog. The
	# chain chamber's light is placed by hand in its scene.
	if room_id in [2, 11, 13]:
		return
	# A connected cave shares the hall sky and fog, but keeps its local lights.
	var deep: bool = room_id >= 6
	if not linked_entrance:
		_add_environment(deep)
	var key: SpotLight3D = SpotLight3D.new()
	add_child(key)
	key.position = Vector3(3.5, 6.8, -1)
	key.look_at(to_global(Vector3(-0.4, 0, 5)))
	key.light_color = Color("ffdbab") if room_id < 6 or room_id == 8 else Color("9bd9ff")
	key.light_energy = 4.0 if deep else 6.4
	key.shadow_enabled = true
	key.shadow_blur = 1.8
	key.spot_angle = 40
	key.spot_range = 23
	if room_id == 1:
		key.light_energy = 8.0
		lamp(Vector3(-3, 2.4, 1), Color("3affda"), 12, 1.5)
	elif room_id in [3, 4, 8]:
		for side: float in [-1, 1]:
			lamp(Vector3(side * 4, 4.4, -0.5), Color("ffb96c"), 10, 1.4)
		if room_id == 8:
			_roof_light(Vector3(4, 7.7, 2), Vector3(-1, 0, 5))
			lamp(Vector3(4.6, 3.2, 7.5), Color("ffb25e"), 6, 2.3)
			lamp(Vector3(-2, 3, -9), Color("ffce6a"), 6, 4)
	elif room_id == 9:
		key.position = Vector3(-8, 9, 5)
		key.look_at(Vector3(-16, 0, 10))
		lamp(Vector3(-4, 6, 6), Color("ffcd93"), 21, 6.0)
	elif room_id == 10:
		lamp(Vector3(1, 3, -8), Color("ffc583"), 8, 2)
	elif room_id >= 12:
		key.light_energy = 1.8
		key.light_color = Color("f6b97a")
		lamp(Vector3(0, 4.6, -4), Color("ffb763"), 14, 3.2)


func _add_environment(deep: bool) -> void:
	var world: WorldEnvironment = WorldEnvironment.new()
	var air: Environment = Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("07131d")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("82accf") if deep else Color("9ab6df")
	air.ambient_light_energy = 0.31 if deep else 0.33
	if room_id >= 12:
		air.ambient_light_energy = 0.23
	air.tonemap_mode = Environment.TONE_MAPPER_ACES
	air.ssao_enabled = true
	air.ssao_radius = 1.35
	air.ssao_intensity = 2.8
	air.ssao_light_affect = 0.6
	air.glow_enabled = true
	air.glow_bloom = 0.05
	air.glow_intensity = 0.38
	air.fog_enabled = true
	air.fog_light_color = Color("275169")
	air.fog_light_energy = 0.7
	air.fog_density = 0.011 if deep else 0.006
	world.environment = air
	add_child(world)


func advance(delta: float) -> void:
	# Use last frame's visible choice so overlapping handles never both activate.
	_pressed = not prompt.is_empty() and Input.is_action_just_pressed(&"interact")
	_choice = _target
	_closest = INF
	prompt = ""
	tick(delta)


func tick(_delta: float) -> void:
	pass


func arrived() -> void:
	pass


func done(key: String) -> bool:
	return flags.get(key, false)


func mark(key: String) -> void:
	if not done(key):
		flags[key] = true
		recorded.emit()


func go(destination: int) -> void:
	travelled.emit(destination)


func say(message: String, seconds: float = 3.5) -> void:
	message_sent.emit(message, seconds)


func use(at: Vector3, label: String, reach: float = 2.1) -> bool:
	var distance: float = player.global_position.distance_to(at)
	if distance > reach:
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
	return player.global_position.distance_to(at) < reach


func lamp(at: Vector3, color: Color = GLOW, reach: float = 8.0, energy: float = 2.0) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	add_child(light)


func _roof_light(source: Vector3, target: Vector3, energy: float = 0.29) -> void:
	var beam_material: ShaderMaterial = ShaderMaterial.new()
	beam_material.shader = preload("res://shaders/great_mooring/sunbeam.gdshader")
	beam_material.set_shader_parameter(&"colour", Color("ffdfa3"))
	beam_material.set_shader_parameter(&"energy", energy)
	beam_material.set_shader_parameter(&"flash", 0.65)
	beam_material.set_shader_parameter(&"fade", 1.6)
	var beam: CylinderMesh = CylinderMesh.new()
	beam.material = beam_material
	beam.top_radius = 0.49
	beam.bottom_radius = 1.68
	beam.height = source.distance_to(target)
	beam.cap_top = false
	beam.cap_bottom = false
	var shaft: MeshInstance3D = MeshInstance3D.new()
	shaft.mesh = beam
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.position = source.lerp(target, 0.5)
	shaft.basis = Basis(Quaternion(Vector3.UP, (source - target).normalized()))
	add_child(shaft)
