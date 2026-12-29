extends "res://scripts/first_voyage/bay_joinery.gd"
## Sighted at the western toe of Gull's Rest, clear of the landing steps.
const REST := Vector3(-56.4, 0.59, -44.5)
const DROP := Vector3(-62.4, 1.65, -45.2)
const STONE_MAT := preload("res://assets/placeholder/materials/path_stone.tres")
const ROCK_FILE := "res://assets/third_party/tripo/bay_shore_rock/model.glb"
const LAMP := "res://assets/third_party/meshy/lantern_hanging/model/model.glb"
const SPLASH := preload("res://assets/audio/reef/splash_2.wav")
const LENGTH := 9.0
var lantern := Node3D.new()
var cutter := FarShip.new()
var glass := Camera3D.new()
var elapsed: float = 0.0
var _impact: bool = false
var _horn := AudioStreamPlayer.new()


func build() -> void:
	for i: int in 8:
		var offset := Vector3(1.38 * i + 0.17, -1.01, -0.65 * i)
		var size := Vector3(2.85, 1.05 + 0.58 * sin(i * 1.7), 2.46)
		var stone: ThirdPartyModel = art(ROCK_FILE, REST + offset, size, i * 1.63, Color(1.68, 1.82, 2.0))
		if not stone.model:
			box(REST + offset + Vector3.UP * size.y * 0.5, size, STONE_MAT)
		solid(REST + offset + Vector3.UP * (size.y * 0.5 - 0.1), size * 0.91)
	add_child(lantern)
	var model: ThirdPartyModel = art(LAMP, Vector3.ZERO, Vector3(0.46, 0.75, 0.46), 0.3)
	model.reparent(lantern, false)
	for child: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		for surface: int in mesh.mesh.get_surface_count():
			var paint := mesh.get_active_material(surface) as BaseMaterial3D
			if paint != null and paint.albedo_texture:
				var cold := ShaderMaterial.new()
				cold.shader = preload("res://shaders/stranded_glass.gdshader")
				cold.set_shader_parameter("paint", paint.albedo_texture)
				mesh.set_surface_override_material(surface, cold)
	if not model.model:
		var cage: Node3D = preload("res://assets/placeholder/grave/dead_lantern_tall.glb").instantiate() as Node3D
		lantern.add_child(cage)
	lantern.hide()
	cutter.masts = 1
	cutter.hull_length = 10.0
	cutter.speed = 0
	cutter.heading_degrees = 266
	cutter.hide()
	add_child(cutter)
	add_child(glass)
	glass.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	glass.far = 680
	add_child(_horn)
	_horn.stream = _whistle()
	_horn.volume_db = -13


func horn() -> void:
	_horn.play()


## A distant steam whistle, two beating pipes with a soft breath at the tail.
func _whistle() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.mix_rate = 22050
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	samples.resize(2 * wave.mix_rate * 3)
	for i: int in wave.mix_rate * 3:
		var t: float = float(i) / wave.mix_rate
		var phase: float = TAU * (134.0 * t - 0.33 * t * t)
		var air: float = smoothstep(0, 0.17, t) * (1.0 - smoothstep(1.32, 2.96, t))
		var tone: float = sin(phase) + 0.5 * sin(phase * 1.013) + 0.23 * sin(phase * 2)
		samples.encode_s16(i * 2, int(air * tone * 15000))
	wave.data = samples
	return wave


func settle(seen: bool) -> void:
	lantern.visible = seen
	cutter.hide()
	lantern.position = REST + Vector3.UP * 0.155
	lantern.rotation.z = -1.50


func begin(eye: Vector3, seen: bool) -> void:
	elapsed = LENGTH if seen else 0.0
	_impact = seen
	glass.global_position = eye
	glass.make_current()
	lantern.show()
	cutter.visible = not seen
	advance(0)


func advance(delta: float) -> void:
	elapsed = minf(elapsed + delta, LENGTH + 3)
	if elapsed >= LENGTH:
		cutter.hide()
	var fall: float = clampf((elapsed - 2.2) / 0.68, 0, 1)
	var drift: float = smoothstep(2.88, 8.0, elapsed)
	var release := DROP + Vector3.RIGHT * maxf(2.2 - elapsed, 0.0) * 1.55
	cutter.position = DROP + Vector3((2.2 - elapsed) * 1.55, -1.5, -1.82)
	var swell: float = 0.11 * sin(6.2 * elapsed) + 0.11
	lantern.position = release.lerp(REST, drift)
	lantern.position.y = lerpf(1.65, swell, fall * fall)
	lantern.position.y = lerpf(lantern.position.y, REST.y + 0.155, smoothstep(0.74, 1.0, drift))
	lantern.rotation.z = -1.50 * fall + 0.27 * sin(elapsed * 5) * fall * (1.0 - drift)
	if not _impact and fall >= 1:
		_impact = true
		var wash := AudioStreamPlayer.new()
		add_child(wash)
		wash.stream = SPLASH
		wash.volume_db = -11
		wash.finished.connect(wash.queue_free)
		wash.play()
	glass.fov = lerpf(5.8, 1.02, smoothstep(1.32, LENGTH, elapsed))
	glass.look_at(lantern.position + Vector3(0.12, 0.08 + 1.6 * (1.0 - fall), 0))
