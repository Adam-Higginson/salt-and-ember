class_name WaterSplash
extends Node3D
## A splash in the water (#873): drops thrown up, and a ring of foam that
## spreads and fades. It clears itself away.

const RING: Shader = preload("res://shaders/splash_ring.gdshader")
const DROP: Color = Color(0.86, 0.94, 0.97, 0.9)
const SOUND: AudioStream = preload("res://assets/audio/grave/stroke.ogg")
const RING_SECONDS: float = 1.1
## Something going in fast throws up white water: a low ragged crown, and a narrower plume through
## the middle of it. Each row: how wide and how high for a splash a metre across, how worn away it
## is to begin with, and how many seconds it lasts. Water falls no faster for there being more of
## it, so a bigger one hangs in the air for longer.
const WHITE: Array[Vector4] = [Vector4(1.0, 0.55, 0.24, 0.7), Vector4(0.45, 1.4, 0.16, 0.95)]
## How far the white water is from the sea's own colour to white.
const WHITENS: float = 0.8
## How big its drops are beside an ordinary splash's: spray.
const SPRAY: float = 0.4


## One at [param at], about [param size] metres across. [param loud] false for a ripple.
## [param heard] false when whoever fell in brings a sound of their own.
static func make(parent: Node, at: Vector3, size: float, loud: bool = true,
		heard: bool = true) -> void:
	var splash: WaterSplash = WaterSplash.new()
	parent.add_child(splash)
	splash.global_position = at
	splash._ring(size)
	if loud:
		splash._drops(size)
		if heard:
			splash._speak(size)
	splash.get_tree().create_timer(2.0, false).timeout.connect(splash.queue_free)


## White water thrown up at [param at] by something diving in, in the look of [param sea].
static func plunge(parent: Node, at: Vector3, size: float, sea: SeaSplashes) -> void:
	var splash: WaterSplash = WaterSplash.new()
	parent.add_child(splash)
	splash.global_position = at
	splash._ring(size)
	splash._drops(size, SPRAY)
	splash.get_tree().create_timer(2.0, false).timeout.connect(splash.queue_free)
	var look: ShaderMaterial = sea.piece_material as ShaderMaterial if sea != null else null
	if look == null:
		return
	look = look.duplicate() as ShaderMaterial
	for part: StringName in [&"lit_color", &"shade_color", &"warm_color"]:
		if look.get_shader_parameter(part) != null:
			var own: Color = look.get_shader_parameter(part)
			look.set_shader_parameter(part, own.lerp(Color.WHITE, WHITENS))
	var water: MultiMesh = MultiMesh.new()
	water.transform_format = MultiMesh.TRANSFORM_3D
	water.use_custom_data = true
	water.mesh = SplashMeshes.crown()
	water.instance_count = WHITE.size()
	var drawn: MultiMeshInstance3D = MultiMeshInstance3D.new()
	drawn.multimesh = water
	drawn.material_override = look
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.extra_cull_margin = 2.0
	splash.add_child(drawn)
	drawn.rotation.y = randf() * TAU
	var seeds: Vector2 = Vector2(randf(), randf())
	var slow: float = sqrt(maxf(size, 1.0))
	var throw_up: Callable = func(seconds: float) -> void:
		_throw_up(water, size, seeds, seconds / slow)
	throw_up.call(0.0)
	var tween: Tween = drawn.create_tween()
	tween.tween_method(throw_up, 0.0, slow, slow)
	tween.tween_callback(drawn.queue_free)


static func _throw_up(water: MultiMesh, size: float, seeds: Vector2, seconds: float) -> void:
	for i: int in WHITE.size():
		var part: Vector4 = WHITE[i]
		var along: float = minf(seconds / part.w, 1.0)
		# Up fast, and sinking back as it breaks up.
		var rise: float = (1.0 - pow(1.0 - minf(along * 2.5, 1.0), 3.0)) * (1.0 - 0.35 * along * along)
		var wide: float = size * part.x * (0.6 + 0.6 * along)
		var high: float = maxf(size * part.y * rise, 0.01)
		water.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(wide, high, wide))))
		water.set_instance_custom_data(i, Color(
				# Solid at its height, and in rags only as it falls.
				lerpf(part.z, 1.0, along * along), seeds[i], 0.0, 0.0))


func _ring(size: float) -> void:
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var flat: PlaneMesh = PlaneMesh.new()
	flat.size = Vector2.ONE * size * 2.2
	sheet.mesh = flat
	sheet.position.y = 0.02
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = RING
	look.render_priority = 2
	sheet.material_override = look
	add_child(sheet)
	create_tween().tween_method(func(spread: float) -> void:
		look.set_shader_parameter(&"spread", spread), 0.02, 1.0, RING_SECONDS)


func _drops(size: float, big: float = 1.0) -> void:
	var drops: CPUParticles3D = CPUParticles3D.new()
	drops.one_shot = true
	drops.explosiveness = 0.95
	drops.amount = int((14.0 + size * 22.0) / sqrt(big))
	drops.lifetime = 0.8
	drops.direction = Vector3.UP
	drops.spread = 38.0
	drops.initial_velocity_min = 1.2 + size
	drops.initial_velocity_max = 2.6 + size * 2.4
	drops.gravity = Vector3(0, -9.8, 0)
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	drops.emission_sphere_radius = size * 0.25
	drops.scale_amount_min = 0.5
	drops.scale_amount_max = 1.3
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = (0.02 + 0.02 * size) * big
	ball.height = (0.05 + 0.05 * size) * big
	ball.radial_segments = 6
	ball.rings = 3
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.albedo_color = DROP
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.roughness = 0.2
	ball.material = look
	drops.mesh = ball
	add_child(drops)
	drops.emitting = true


func _speak(size: float) -> void:
	var speaker: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	speaker.stream = SOUND
	speaker.pitch_scale = clampf(1.7 - size * 0.6, 0.8, 1.7)
	speaker.volume_db = lerpf(-16.0, 0.0, clampf(size, 0.0, 1.0))
	speaker.unit_size = 6.0
	add_child(speaker)
	speaker.play()
