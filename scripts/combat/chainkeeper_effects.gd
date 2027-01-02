extends Node3D
## Attach this child to the enemy. Ground marks and debris stay in world space.

const SMASH_GROUND: Shader = preload("res://shaders/chainkeeper/keeper_smash.gdshader")
const SPRAY: Shader = preload("res://shaders/chainkeeper/spray_drop.gdshader")
const SOUNDS: Dictionary = {
	&"stomp": ["res://assets/third_party/elevenlabs/chainkeeper/stomp.ogg",
			"res://assets/audio/ship/door_knock_2.ogg"],
	&"grind": ["res://assets/third_party/elevenlabs/chainkeeper/grind.ogg",
			"res://assets/placeholder/chainkeeper/links.wav"],
	&"pant": ["res://assets/third_party/elevenlabs/chainkeeper/pant.ogg",
			"res://assets/audio/briar/fight/rumble_1.ogg"],
	&"fury": ["res://assets/third_party/elevenlabs/chainkeeper/fury.ogg",
			"res://assets/audio/grave/deep_dread.ogg"],
	&"stone_plate": ["res://assets/third_party/elevenlabs/mooring/stone_plate.ogg",
			"res://assets/audio/ship/door_knock_2.ogg"],
	&"jaws_slam": ["res://assets/third_party/elevenlabs/mooring/jaws_slam.ogg",
			"res://assets/audio/combat/impactMetal_heavy_001.ogg"],
	&"sweep": ["res://assets/third_party/elevenlabs/chainkeeper/sweep.ogg",
			"res://assets/placeholder/chainkeeper/whip.wav"],
	&"fist": ["res://assets/third_party/elevenlabs/chainkeeper/fist.ogg",
			"res://assets/placeholder/chainkeeper/whip.wav"],
	&"bark": ["res://assets/third_party/elevenlabs/chainkeeper/bark.ogg",
			"res://assets/audio/briar/fight/dazed_1.ogg"],
	&"bellow": ["res://assets/third_party/elevenlabs/chainkeeper/bellow.ogg",
			"res://assets/audio/briar/fight/rumble_1.ogg"],
	&"shatter": ["res://assets/third_party/elevenlabs/chainkeeper/shatter.ogg",
			"res://assets/audio/briar/fight/slam_1.ogg"],
	&"hook_crash": ["res://assets/third_party/elevenlabs/chainkeeper/crash.ogg",
			"res://assets/placeholder/chainkeeper/crash.wav"],
	&"swing_links": ["res://assets/third_party/elevenlabs/chainkeeper/haul.ogg",
			"res://assets/placeholder/chainkeeper/links.wav"],
	&"cast_whip": ["res://assets/third_party/elevenlabs/chainkeeper/launch.ogg",
			"res://assets/placeholder/chainkeeper/whip.wav"],
	&"taut": ["res://assets/third_party/elevenlabs/launcher/taut.ogg",
			"res://assets/audio/combat/impactMetal_heavy_001.ogg"],
}

var player: Player3D
var keeper: Chainkeeper
var _spin_mark: MeshInstance3D
var _spin_paint: ShaderMaterial
var _smash_mark: MeshInstance3D
var _smash_paint: ShaderMaterial


func _ready() -> void:
	keeper = get_parent() as Chainkeeper
	top_level = true
	global_transform = Transform3D.IDENTITY
	keeper.noise.connect(_clang)
	keeper.hook_landed.connect(_hook_impact)


func _physics_process(_delta: float) -> void:
	player = keeper._player
	_show_spin()
	_show_smash()


func say(title: StringName, at: Vector3, volume: float = 0.0, pitch: float = 1.0) -> void:
	for path: String in SOUNDS[title]:
		if not ResourceLoader.exists(path):
			continue
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		voice.stream = load(path) as AudioStream
		voice.volume_db = volume
		voice.pitch_scale = pitch * randf_range(0.96, 1.04)
		# In a cave he sounds like the cave. On the beach there is no such bus.
		if AudioServer.get_bus_index(&"MooringCavern") >= 0:
			voice.bus = &"MooringCavern"
		voice.unit_size = 12.0
		voice.max_db = minf(volume, 6.0)
		voice.position = at
		add_child(voice)
		voice.finished.connect(voice.queue_free)
		# The roar begins after a breath that would leave it behind his mouth.
		voice.play(0.42 if title == &"fury" else 0.0)
		return


func _show_spin() -> void:
	var charge: float = keeper.spin_warning()
	if charge <= 0.0:
		if _spin_mark != null:
			_spin_mark.hide()
		return
	if _spin_mark == null:
		_spin_mark = MeshInstance3D.new()
		var ground: PlaneMesh = PlaneMesh.new()
		ground.size = Vector2.ONE * (2.0 * Chainkeeper.SPIN_RADIUS + 0.16)
		_spin_paint = ShaderMaterial.new()
		_spin_paint.shader = SMASH_GROUND
		_spin_paint.set_shader_parameter(&"spin", true)
		_spin_paint.set_shader_parameter(&"reach", Chainkeeper.SPIN_RADIUS)
		ground.material = _spin_paint
		_spin_mark.mesh = ground
		_spin_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_spin_mark)
	_spin_paint.set_shader_parameter(&"reach", keeper.warning_radius())
	_spin_mark.global_transform = Transform3D(Basis.IDENTITY, keeper.global_position + Vector3.UP * 0.022)
	var iron: Vector3 = keeper.rig.hook.global_position - keeper.global_position
	_spin_paint.set_shader_parameter(&"tip", Vector2(iron.x, iron.z).normalized())
	_spin_paint.set_shader_parameter(&"charge", charge)
	_spin_mark.show()


# One reusable ground mark. Follow the same planted body and lunge as
# the hit check, then leave the cracks in place when he lifts the iron.
func _show_smash() -> void:
	var charge: float = keeper.smash_warning()
	if charge <= 0.0:
		if _smash_mark != null and (not keeper.active or keeper.phase != &"smash"):
			_smash_mark.hide()
		return
	if _smash_mark == null:
		_smash_mark = MeshInstance3D.new()
		var ground: PlaneMesh = PlaneMesh.new()
		ground.size = Vector2.ONE * 5.8
		_smash_paint = ShaderMaterial.new()
		_smash_paint.shader = SMASH_GROUND
		_smash_paint.set_shader_parameter(&"reach", Chainkeeper.SMASH_RADIUS)
		_smash_paint.set_shader_parameter(&"half_angle", deg_to_rad(Chainkeeper.SMASH_ARC * 0.5))
		_smash_paint.set_shader_parameter(&"strike_offset", Chainkeeper.SMASH_OFFSET)
		ground.material = _smash_paint
		_smash_mark.mesh = ground
		_smash_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_smash_mark)
	var at: Vector3 = keeper.smash_landing()
	at.y = keeper.anchor.y + 0.022
	_smash_mark.global_transform = Transform3D(keeper.global_basis, at)
	_smash_paint.set_shader_parameter(&"charge", charge)
	_smash_paint.set_shader_parameter(&"age", -1.0)
	_smash_mark.show()


func _smash_burst(at: Vector3) -> void:
	if _smash_mark == null:
		return
	_smash_mark.global_position = Vector3(at.x, keeper.anchor.y + 0.022, at.z)
	_smash_paint.set_shader_parameter(&"age", 0.0)
	var fade: Tween = _smash_mark.create_tween()
	fade.tween_property(_smash_paint, ^"shader_parameter/age", 1.2, 1.2)
	fade.tween_callback(_smash_mark.hide)


# Only the hook hitting stone shakes the bank. Keep the flash of dust below
# the chain so the player sees the opening as soon as the hook sticks.
func _hook_impact(at: Vector3, slam: bool) -> void:
	if at.y <= keeper.water_level + 0.01:
		say(&"hook_crash", at, -6.0, 0.82)
		return
	var distance: float = player.global_position.distance_to(at)
	var force: float = 1.0 - smoothstep(1.5, 6.0, distance)
	var stop: HitStop = player.get_node(^"HitStop") as HitStop
	var smash: bool = slam and keeper.phase == &"smash"
	if smash:
		_smash_burst(at)
	if keeper.phase != &"collapse":
		stop.freeze(6 if smash else 4)
		player.camera_rig.shake((0.145 if smash else 0.093) * force, Vector3.DOWN)
		var recoil: Tween = create_tween()
		recoil.tween_interval(0.135)
		recoil.tween_callback(player.camera_rig.shake.bind((0.052 if smash else 0.036) * force, Vector3.UP))
	say(&"hook_crash", at, -4.0 if slam else 1.0)
	if slam:
		say(&"shatter", at, 1.0)
	if not smash:
		_scrape(at)
	var cloud: QuadMesh = QuadMesh.new()
	cloud.size = Vector2(0.66, 0.4)
	var dust: ShaderMaterial = ShaderMaterial.new()
	dust.shader = SPRAY
	dust.set_shader_parameter(&"colour", Color(0.70, 0.59, 0.48, 0.30))
	cloud.material = dust
	var chip: SphereMesh = SphereMesh.new()
	chip.radial_segments = 5
	chip.rings = 2
	chip.radius = 0.037
	chip.height = 0.095
	var stone: StandardMaterial3D = StandardMaterial3D.new()
	stone.albedo_color = Color("c0aa89")
	chip.material = stone
	for debris: Mesh in [cloud, chip]:
		var grit: bool = debris == chip
		var burst: CPUParticles3D = CPUParticles3D.new()
		burst.mesh = debris
		burst.amount = 19 if grit else 34
		burst.lifetime = 0.54 if grit else 0.52
		burst.one_shot = true
		burst.explosiveness = 1.0
		burst.direction = Vector3.UP
		burst.spread = 65.0 if grit else 83.0
		burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
		burst.emission_sphere_radius = 0.075
		burst.gravity = Vector3.DOWN * (12.0 if grit else 1.9)
		burst.initial_velocity_max = 3.65 if grit else 3.25
		if smash:
			burst.amount = 38 if grit else 56
			burst.initial_velocity_max = 5.1 if grit else 4.6
			burst.emission_sphere_radius = 0.25
			burst.lifetime = 0.78 if grit else 0.58
		burst.initial_velocity_min = burst.initial_velocity_max * 0.6
		burst.scale_amount_min = 0.55
		burst.scale_amount_max = 1.35
		burst.particle_flag_align_y = grit
		var fade: Gradient = Gradient.new()
		fade.set_color(1, Color(1, 1, 1, 0))
		burst.color_ramp = fade
		burst.position = to_local(at - Vector3.UP * 0.06) if grit else to_local(at)
		add_child(burst)
		burst.finished.connect(burst.queue_free)
		burst.emitting = true


# Short broken grooves on the flat bank, tapering back towards the thrower.
func _scrape(at: Vector3) -> void:
	var mark: MeshInstance3D = MeshInstance3D.new()
	var cuts: SurfaceTool = SurfaceTool.new()
	cuts.begin(Mesh.PRIMITIVE_TRIANGLES)
	for groove: Vector3 in [Vector3(-0.13, 0.06, 0.54), Vector3(0.0, 0.12, 0.92),
			Vector3(0.10, 0.05, 0.40)]:
		cuts.add_vertex(Vector3(groove.x - groove.y, 0, 0.08))
		cuts.add_vertex(Vector3(groove.x + groove.y, 0, 0))
		cuts.add_vertex(Vector3(groove.x * 1.7, 0, -groove.z))
	mark.mesh = cuts.commit()
	var gouge: StandardMaterial3D = StandardMaterial3D.new()
	gouge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gouge.cull_mode = BaseMaterial3D.CULL_DISABLED
	gouge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gouge.albedo_color = Color(0.035, 0.027, 0.022, 0.82)
	mark.material_override = gouge
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)
	mark.global_position = Vector3(at.x, keeper.anchor.y + 0.012, at.z)
	if at.distance_to(keeper.global_position) > 0.2:
		mark.look_at(keeper.global_position + Vector3.UP * 0.012)
	var fade: Tween = mark.create_tween()
	fade.tween_interval(1.7)
	fade.tween_property(gouge, ^"albedo_color:a", 0.0, 1.2)
	fade.tween_callback(mark.queue_free)


func _scuff(at: Vector3, sparks: bool) -> void:
	var spray: CPUParticles3D = CPUParticles3D.new()
	var fleck: QuadMesh = QuadMesh.new()
	fleck.size = Vector2(0.018, 0.13) if sparks else Vector2(0.26, 0.17)
	if sparks:
		var ember: StandardMaterial3D = StandardMaterial3D.new()
		ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ember.albedo_color = Color(3.1, 1.12, 0.23)
		ember.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		fleck.material = ember
	else:
		var dust: ShaderMaterial = ShaderMaterial.new()
		dust.shader = SPRAY
		dust.set_shader_parameter(&"colour", Color(0.75, 0.61, 0.49, 0.25))
		fleck.material = dust
	spray.mesh = fleck
	spray.amount = 5 if sparks else 12
	spray.lifetime = 0.24 if sparks else 0.38
	spray.explosiveness = 1.0
	spray.one_shot = true
	spray.direction = Vector3.UP
	spray.spread = 66
	spray.initial_velocity_max = 3.2 if sparks else 1.6
	spray.initial_velocity_min = spray.initial_velocity_max * 0.5
	spray.gravity = Vector3.DOWN * (13.0 if sparks else 2.0)
	var fade: Gradient = Gradient.new()
	fade.set_color(1, Color(1, 1, 1, 0))
	spray.color_ramp = fade
	spray.position = to_local(at)
	add_child(spray)
	spray.finished.connect(spray.queue_free)
	spray.emitting = true


func _release_light(at: Vector3) -> void:
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color("ffb345")
	glow.omni_range = 5.0
	glow.light_energy = 0.0
	add_child(glow)
	glow.global_position = at + Vector3.UP * 1.35
	var pulse: Tween = glow.create_tween()
	pulse.tween_property(glow, ^"light_energy", 4.0, 0.62)
	pulse.tween_property(glow, ^"light_energy", 0.0, 1.12)
	pulse.tween_callback(glow.hide)
	pulse.tween_interval(0.10)
	pulse.tween_callback(glow.queue_free)
	for ember: bool in [false, true]:
		var fleck: QuadMesh = QuadMesh.new()
		fleck.size = Vector2(0.055, 0.16) if ember else Vector2(1.35, 1.65)
		var paint: ShaderMaterial = ShaderMaterial.new()
		paint.shader = SPRAY
		paint.set_shader_parameter(&"colour", Color(2.2, 1.1, 0.34, 1.0) if ember else Color(0.06, 0.045, 0.09, 0.53))
		fleck.material = paint
		var plume: CPUParticles3D = CPUParticles3D.new()
		plume.mesh = fleck
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.one_shot = true
		plume.amount = 155 if ember else 52
		plume.lifetime = 1.55
		plume.explosiveness = 0.22
		plume.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		plume.emission_sphere_radius = 0.88
		plume.direction = Vector3.UP
		plume.spread = 67.0 if ember else 42.0
		plume.initial_velocity_min = 0.5
		plume.initial_velocity_max = 2.7 if ember else 1.25
		plume.gravity = Vector3.UP * 0.6
		plume.tangential_accel_min = 1.8
		plume.tangential_accel_max = 3.1
		plume.particle_flag_align_y = true
		plume.scale_amount_min = 0.35
		plume.scale_amount_max = 1.25
		plume.color_ramp = Gradient.new()
		plume.color_ramp.colors = PackedColorArray([Color.TRANSPARENT, Color.WHITE, Color.WHITE, Color.TRANSPARENT])
		plume.color_ramp.offsets = PackedFloat32Array([0.0, 0.14, 0.48, 1.0])
		plume.finished.connect(plume.queue_free)
		add_child(plume)
		plume.global_position = at + Vector3.UP * 1.1
		plume.restart()


func _clang(cue: StringName, at: Vector3) -> void:
	match cue:
		&"challenge":
			say(&"bellow", at, 0.0, 0.88)
		&"ground_bark":
			say(&"bark", at, -2.0, 0.76)
			say(&"taut", at, -4.0, 0.8)
		&"felled":
			say(&"stone_plate", at, -8.0)
		&"last_roar":
			say(&"bellow", at, 0.0, 0.74)
		&"knees":
			say(&"stomp", at, 1.0, 0.68)
			_scuff(at, false)
		&"release":
			_release_light(at)
			say(&"shatter", at, -5.0, 0.62)
		&"links_down":
			say(&"taut", at, -3.0, 0.76)
			say(&"stone_plate", at, -6.0, 0.93)
		&"chain_hit":
			(player.get_node(^"HitStop") as HitStop).freeze(10)
			say(&"stone_plate", at, 0.0, 0.82)
			say(&"fist", at, -2.0, 0.73)
		&"knuckles", &"uppercut_hit":
			var heavy: bool = cue == &"uppercut_hit"
			var stop: HitStop = player.get_node(^"HitStop") as HitStop
			var punch: bool = keeper.phase in [&"punch", &"backhand"]
			stop.freeze(13 if heavy else (11 if punch else 10))
			var away: Vector3 = Duellist.flat_direction(keeper.global_position, player.global_position)
			var kick: Vector3 = away + Vector3.UP * 0.4
			if heavy:
				kick += Vector3.UP
			elif keeper.phase == &"backhand":
				kick += keeper.global_basis.x * 1.15
			player.camera_rig.shake(0.34 if heavy else 0.26, kick.normalized())
			say(&"fist", at, 1.0, 0.65 if heavy else (0.74 if punch else 0.84))
			say(&"stomp", at, -1.5 if punch else -3.0, 0.62 if punch else 0.69)
			_scuff(keeper.global_position + keeper.global_basis.z * 0.55, false)
			_scuff(player.global_position, false)
		&"shoulder":
			say(&"fist", at, 0.0, 0.78)
			say(&"stone_plate", at, -5.0, 0.83)
			player.camera_rig.shake(0.13, Vector3.DOWN)
			_scuff(at, false)
		&"body_land":
			say(&"stomp", at, -1.0, 0.72)
			player.camera_rig.shake(0.078, Vector3.DOWN)
			_scuff(at, false)
			_scuff(at + Vector3.RIGHT * 0.19, false)
		&"skid":
			_scuff(at, false)
		&"stomp":
			_scuff(at, false)
			say(cue, at, -4.0, 0.94 if keeper.furious else 0.86)
		&"sparks":
			_scuff(at, true)
		&"fury", &"bark", &"bellow", &"sweep", &"fist":
			say(cue, at, -2.0)
		&"rear_rattle":
			say(&"taut", at, 0.0, 1.23)
			say(&"swing_links", at, -3.0, 1.32)
		&"swing_links":
			say(cue, at, -3.0)
		&"cast_whip":
			say(cue, at, 1.0)
		&"stone_plate":
			say(cue, at, -2.0, 0.78)
			say(&"jaws_slam", at, -7.0, 0.81)
		_:
			say(cue, at, -6.0, 0.89)
