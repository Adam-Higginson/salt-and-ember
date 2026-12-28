class_name WaterSplash
extends Node3D
## A splash in the water (#873): drops thrown up, and a ring of foam that
## spreads and fades. It clears itself away.

const RING: Shader = preload("res://shaders/splash_ring.gdshader")
const DROP: Color = Color(0.86, 0.94, 0.97, 0.9)
const SOUND: AudioStream = preload("res://assets/audio/grave/stroke.ogg")
const RING_SECONDS: float = 1.1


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


func _drops(size: float) -> void:
	var drops: CPUParticles3D = CPUParticles3D.new()
	drops.one_shot = true
	drops.explosiveness = 0.95
	drops.amount = int(14.0 + size * 22.0)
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
	ball.radius = 0.02 + 0.02 * size
	ball.height = 0.05 + 0.05 * size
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
