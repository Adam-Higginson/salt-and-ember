extends Node3D
## Two schools of golden lights seen edge-on from the shore. They separate
## around the hull when the twins arrive and leave a pair of curling trails.

var _time: float = 0.0
var _apart: float = 0.0
var _found: bool = false
var _lights: Array[MeshInstance3D] = []


func _ready() -> void:
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ffdb69")
	glow.emission_enabled = true
	glow.emission = Color("ffab34")
	glow.emission_energy_multiplier = 3.0
	var shape: SphereMesh = SphereMesh.new()
	shape.radius = 0.12
	shape.height = 0.24
	shape.radial_segments = 8
	shape.rings = 4
	shape.material = glow
	for i: int in 64:
		var light: MeshInstance3D = MeshInstance3D.new()
		light.mesh = shape
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(light)
		_lights.append(light)


func answer() -> void:
	_found = true


func _process(delta: float) -> void:
	_time += delta
	_apart = move_toward(_apart, 1.0 if _found else 0.0, delta * 0.34)
	for i: int in _lights.size():
		var side: float = 1.0 if i < 32 else -1.0
		var phase: float = _time * 0.88 + TAU * float(i % 32) / 32.0
		var centre: float = side * lerpf(0.9, 4.5, smoothstep(0.0, 1.0, _apart))
		var radius: float = 2.65 + 0.42 * sin(phase * 2.0 + _time)
		var rise: float = sin(phase - _time * 0.33)
		_lights[i].position = Vector3(centre + side * radius * cos(phase),
				1.35 + (1.65 + _apart * 1.4) * rise, radius * sin(phase))
		_lights[i].scale = Vector3.ONE * (0.76 + 0.4 * sin(3.0 * phase + _time))
