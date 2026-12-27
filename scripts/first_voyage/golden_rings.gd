extends Node3D
## Two schools of golden lights seen edge-on from the shore. They separate
## around the hull when the twins arrive and leave a pair of curling trails.

var _time: float = 0.0
var _apart: float = 0.0
var _boat: Rowboat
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


func answer(boat: Rowboat) -> void:
	_boat = boat
	_apart = 0.0


func _process(delta: float) -> void:
	_time += delta
	_apart = minf(_apart + delta * 0.8, 1.0) if _boat != null else 0.0
	for i: int in _lights.size():
		var side: float = 1.0 if i < 32 else -1.0
		var phase: float = _time * 0.88 + TAU * float(i % 32) / 32.0
		var centre: float = side * 0.9
		var radius: float = 2.65 + 0.42 * sin(phase * 2.0 + _time)
		var rise: float = sin(phase - _time * 0.33)
		_lights[i].position = Vector3(centre + side * radius * cos(phase),
				1.35 + 1.65 * rise, radius * sin(phase))
		if _boat != null:
			# Two curling streams crest beside the bow and scatter when the oars turn.
			var along: float = fmod(float(i % 32) / 32.0 + _time * 0.42, 1.0)
			var sweep: float = along * TAU - _time * 2.4 + side * 0.4
			var span: float = 2.3 + 0.8 * sin(sweep) + absf(_boat.turning()) * 1.2
			var offset: Vector3 = Vector3(side * span, 0.26 + 0.82 * sin(sweep * 2.0),
					lerpf(-4.8, 2.3, along))
			var target: Vector3 = _boat.global_position + offset.rotated(Vector3.UP, _boat.heading)
			_lights[i].position = _lights[i].position.lerp(to_local(target),
					smoothstep(0.0, 1.0, _apart))
		_lights[i].scale = Vector3.ONE * (0.76 + 0.4 * sin(3.0 * phase + _time))
