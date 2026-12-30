extends "res://scripts/first_voyage/bay_joinery.gd"
## Sighted at the driftwood beach on Gull's Rest, clear of the twins' landing.
const REST := Vector3(-44.45, 0.59, -40.7)
# The water inside the chalk arms after the breaker has passed.
const COVE := Vector4(-50.7, -43.45, 4.35, 7.6)
const FloatLamp = preload("res://scripts/first_voyage/lantern_float.gd")
const STONE_MAT := preload("res://assets/placeholder/materials/path_stone.tres")
const ROCK_FILE := "res://assets/third_party/tripo/bay_shore_rock/model.glb"
const SHELL := preload("res://assets/placeholder/guardian.glb")
const TAP := preload("res://assets/audio/water/brass_tap.ogg")
const SPLASH := preload("res://assets/audio/reef/splash_2.wav")
const LENGTH := 9.0
var lantern := FloatLamp.new()
var _bail: Node3D
var _rock_missing: bool = false
var _aim := Vector3.ZERO
var _spindrift: bool = false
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
	var ledge := REST + Vector3(0.17, -1.01, 0)
	var size := Vector3(2.85, 1.05, 2.46)
	var stone := art(ROCK_FILE, ledge, size, 0, Color(2.15, 1.87, 1.42))
	_ledge(stone, ledge, size)
	if not stone.model:
		box(ledge + Vector3.UP * size.y * 0.5, size, STONE_MAT)
	solid(ledge + Vector3.UP * (size.y * 0.5 - 0.1), size * 0.91)
	var wash := PlaneMesh.new()
	wash.size = Vector2(5.6, 3.6)
	wash.subdivide_width = 52
	wash.subdivide_depth = 32
	_wash.shader = preload("res://shaders/ledge_wash.gdshader")
	var water := piece(Vector3(REST.x - 0.55, 0.08, REST.z), wash, _wash)
	# Draw the crest over the transparent sea and include the displaced lip
	# in the bounds even at the telescope's tightest field of view.
	_wash.render_priority = 6
	water.extra_cull_margin = 1.5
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
	lantern.sea = _sea
	lantern.shelf = REST
	add_child(lantern)
	# Only the companion's metalwork and panes. No face, flame, or spirit controller.
	var shell := SHELL.instantiate() as Node3D
	lantern.add_child(shell)
	shell.scale = Vector3.ONE * 1.85
	# Bail is the companion mesh’s existing pivot at the two brass pins.
	_bail = shell.find_child("Bail", true, false) as Node3D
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
	cutter.hull_length = 5.3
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


# Use the imported rock triangles for the lamp. Leave swimming and walking
# on their existing collisions. The art-free build has a box of the same size.
func _ledge(stone: ThirdPartyModel, at: Vector3, size: Vector3) -> void:
	var ledge := StaticBody3D.new()
	ledge.collision_layer = FloatLamp.LEDGE
	ledge.collision_mask = 0
	add_child(ledge)
	var chalk := ShaderMaterial.new()
	chalk.shader = preload("res://shaders/chalk.gdshader")
	var faces := PackedVector3Array()
	for child: Node in stone.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		part.material_override = chalk
		var local := ledge.global_transform.affine_inverse() * part.global_transform
		faces.append_array(local * part.mesh.get_faces())
	var collision := CollisionShape3D.new()
	if faces.is_empty():
		_rock_missing = true
		var block := BoxShape3D.new()
		block.size = size
		collision.shape = block
		collision.position = at + Vector3.UP * size.y * 0.5
	else:
		var surface := ConcavePolygonShape3D.new()
		surface.set_faces(faces)
		collision.shape = surface
	ledge.add_child(collision)


func _swing(angle: float) -> void:
	if _bail:
		_bail.rotation.x = angle


func settle(seen: bool) -> void:
	# Leave the full swell for the first sighting, including on a retry.
	var pool := _sea.calm.find(COVE)
	if seen and pool == -1:
		_sea.shelter(Vector3(COVE.x, 0, COVE.y), COVE.z, COVE.w)
	elif not seen and pool >= 0:
		_sea.calm.remove_at(pool)
	lantern.freeze = true
	lantern.visible = seen
	cutter.hide()
	_wash.set_shader_parameter("arrival", 0.0)
	if not seen:
		lantern.landed = false
	if not lantern.landed:
		_swing(0.0)
		# Restore the measured resting pose when loading without replaying the tide.
		var tilt := -1.451 if _rock_missing else -1.504
		var offset := Vector3(0.016, 0.243, 0) if _rock_missing else Vector3(0.043, 0.147, 0)
		lantern.global_transform = Transform3D(Basis(Vector3.BACK, tilt), REST + offset)
		lantern.reset_physics_interpolation()
	_shadow(seen)


func _shadow(show_shadow: bool) -> void:
	_shade.visible = show_shadow
	_shade.position = lantern.position - Vector3.UP * 0.217


func begin(eye: Vector3, seen: bool) -> void:
	elapsed = LENGTH if seen else 0.0
	_impact = seen
	_spindrift = seen
	glass.global_position = eye
	# This lens only frames the distant wash. Leave the intervening canopy out.
	glass.near = maxf(0.05, eye.distance_to(REST) - 30.0)
	glass.make_current()
	if seen:
		settle(true)
	else:
		lantern.show()
		lantern.launch()
		cutter.show()
		_shadow(false)
	_aim = lantern.position
	advance(0)


func _sound(clip: AudioStream, level: float) -> void:
	var sound := AudioStreamPlayer.new()
	sound.stream = clip
	sound.volume_db = level
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()


func advance(delta: float) -> void:
	elapsed = minf(elapsed + delta, LENGTH + 3)
	if not lantern.freeze:
		_swing(lantern.swing)
		_wash.set_shader_parameter("arrival", lantern.surge)
		if not _spindrift and lantern.surge > 0.50:
			_spindrift = true
			_sound(SPLASH, -14)
		if lantern.touched and not _impact:
			_impact = true
			_sound(TAP, -9)
		if lantern.landed:
			_wash.set_shader_parameter("arrival", 0.0)
			lantern.freeze = true
			_shadow(true)
	# The cutter crosses well beyond the floating lamp. Never line the two up.
	cutter.position = REST + Vector3(-10.6 - elapsed * 0.86, -0.47, -27.0)
	var tighten := smoothstep(0.65, 7.84, elapsed)
	glass.fov = lerpf(5.4, 1.0, tighten)
	_aim = _aim.lerp(lantern.position, 1.0 - exp(-5.3 * delta))
	var target := _aim + Vector3(0.11 - 1.45 * (1.0 - tighten),
			0.04 + 2.36 * (1.0 - tighten), 0)
	glass.look_at(target)
	var focus := glass.attributes as CameraAttributesPractical
	focus.dof_blur_far_distance = glass.global_position.distance_to(target) + 1.4
