extends "res://scripts/first_voyage/bay_joinery.gd"
## Sighted at the western toe of Gull's Rest, clear of the landing steps.
const REST := Vector3(-56.4, 0.59, -44.5)
const DROP := Vector3(-62.4, 1.65, -45.2)
const STONE_MAT := preload("res://assets/placeholder/materials/path_stone.tres")
const ROCK_FILE := "res://assets/third_party/tripo/bay_shore_rock/model.glb"
const SHELL := preload("res://assets/placeholder/guardian.glb")
const DRIFT: Animation = preload("res://scenes/prototype/first_voyage/drift.tres")
const SPLASH := preload("res://assets/audio/reef/splash_2.wav")
const LENGTH := 9.0
var lantern := Node3D.new()
var cutter := FarShip.new()
var glass := Camera3D.new()
var elapsed: float = 0.0
var _shade := Decal.new()
var _sea: Sea
var _wash := ShaderMaterial.new()
var _impact: bool = false
var _horn := AudioStreamPlayer.new()


func build() -> void:
	_sea = get_parent().get_node(^"SeaSurface") as Sea
	for i: int in 8:
		var offset := Vector3(1.38 * i + 0.17, -1.01, -0.65 * i)
		var size := Vector3(2.85, 1.05 + 0.58 * sin(i * 1.7), 2.46)
		var stone: ThirdPartyModel = art(ROCK_FILE, REST + offset, size, i * 1.63, Color(1.68, 1.82, 2.0))
		if not stone.model:
			box(REST + offset + Vector3.UP * size.y * 0.5, size, STONE_MAT)
		solid(REST + offset + Vector3.UP * (size.y * 0.5 - 0.1), size * 0.91)
	var wash := PlaneMesh.new()
	wash.size = Vector2(5.6, 3.6)
	wash.subdivide_width = 52
	wash.subdivide_depth = 32
	_wash.shader = preload("res://shaders/ledge_wash.gdshader")
	var water := piece(Vector3(REST.x - 0.55, 0.08, REST.z), wash, _wash)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Soft contact beneath the two brass rims on the actual ledge.
	var shadow := GradientTexture2D.new()
	shadow.fill = GradientTexture2D.FILL_RADIAL
	shadow.fill_from = Vector2(0.5, 0.5)
	shadow.fill_to = Vector2(1.0, 0.5)
	shadow.gradient = Gradient.new()
	shadow.gradient.colors = PackedColorArray([Color(0.04, 0.025, 0.02, 0.88), Color(0, 0, 0, 0)])
	_shade.texture_albedo = shadow
	_shade.size = Vector3(0.84, 0.15, 0.43)
	_shade.position = REST - Vector3.UP * 0.055
	_shade.distance_fade_enabled = false
	_shade.hide()
	add_child(_shade)
	add_child(lantern)
	# Only the companion's metalwork and panes. No face, flame, or spirit controller.
	var shell := SHELL.instantiate() as Node3D
	lantern.add_child(shell)
	shell.scale = Vector3.ONE * 1.85
	var pane := ShaderMaterial.new()
	pane.shader = preload("res://shaders/stranded_glass.gdshader")
	for child: Node in shell.find_children("*Glass*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).material_override = pane
	var focus := CameraAttributesPractical.new()
	focus.dof_blur_far_enabled = true
	focus.dof_blur_far_transition = 7.0
	focus.dof_blur_amount = 0.12
	glass.attributes = focus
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
	_sample(LENGTH)


func _sample(seconds: float) -> void:
	_shade.visible = lantern.visible and seconds >= 7.22
	var offset: Vector3 = DRIFT.value_track_interpolate(0, seconds)
	lantern.position = Vector3(REST.x, 0, REST.z) + offset
	# Ride the real sea between impact and the last breaking wave.
	var afloat: float = smoothstep(2.83, 3.1, seconds) * (1.0 - smoothstep(6.24, 6.82, seconds))
	var surface: float = _sea.height_at(Vector2(lantern.position.x, lantern.position.z))
	# The baked height includes a swell. Keep a little of its heave without
	# adding a second full wave on top of the simulated surface.
	var riding: float = surface + 0.11 + (offset.y - 0.15) * 0.4
	lantern.position.y = lerpf(offset.y, riding, afloat)
	_wash.set_shader_parameter("arrival", 1.0 - smoothstep(0.15, 0.84, absf(seconds - 6.99)))
	lantern.rotation = DRIFT.value_track_interpolate(1, seconds)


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
	cutter.position = DROP + Vector3((2.2 - elapsed) * 1.55, -1.5, -1.82)
	_sample(minf(elapsed, LENGTH))
	if not _impact and fall >= 1:
		_impact = true
		var wash := AudioStreamPlayer.new()
		add_child(wash)
		wash.stream = SPLASH
		wash.volume_db = -11
		wash.finished.connect(wash.queue_free)
		wash.play()
	var tighten: float = smoothstep(1.32, LENGTH, elapsed)
	glass.fov = lerpf(5.8, 1.0, tighten)
	var target := lantern.position + Vector3(0.18 * tighten, 0.06 + 1.6 * (1.0 - fall), 0)
	glass.look_at(target)
	var focus := glass.attributes as CameraAttributesPractical
	focus.dof_blur_far_distance = glass.global_position.distance_to(target) + 1.4
