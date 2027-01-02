class_name GulletStage
extends Node3D
## What the cistern does around the Gullet (#1180): the water drawing away, loose stones sliding
## to the mouth, the great wave, its name, and the dark at the end with the lantern coming back.

const STONES: int = 16
const NAME_FONT: Font = preload("res://assets/fonts/title_font.tres")
const LINE_FONT: Font = preload("res://assets/fonts/IMFellEnglish-Regular.ttf")
## When the light goes, and when the lantern catches again, in seconds after it lets go.
const DARKENS: float = 1.6
const CATCHES: float = 5.2
## How strongly the last of the flame lights whoever has it, in the dark.
const EMBER: float = 1.8

var gullet: Gullet
var _stones: Array[MeshInstance3D] = []
var _speeds: Array[float] = []
var _streaks: GPUParticles3D
var _drawn: float = 0.0
var _lights: Dictionary[Light3D, float] = {}
var _ambient: float = -1.0
var _stone: Array[ShaderMaterial] = []
var _airs: Array[ShaderMaterial] = []
var _ember: OmniLight3D
var _flame: float = -1.0
var _dark: Tween
var _card: CanvasLayer


func _ready() -> void:
	gullet.cue.connect(_on_cue)
	gullet.tried_again.connect(_settle)
	_build_stones()
	_build_streaks()


func _exit_tree() -> void:
	_lift_dark()


func _on_cue(title: StringName, at: Vector3) -> void:
	match title:
		&"water_turns":
			_lean(true)
		&"first_roar":
			_lean(false)
			if gullet.is_first_look:
				_say_name()
		&"suction_warns", &"inhales":
			_lean(true)
		&"gasps", &"slackens", &"silence":
			_lean(false)
		&"heaves_up", &"comes_up", &"goes_down":
			_surge(at, 0.6)
		&"great_wave":
			_surge(at, 1.1)
		&"pillar_goes":
			_surge(at, 0.6)
			_churn(at)
		&"plate_tears", &"stone_cracks":
			_burst(at, 26 if title == &"plate_tears" else 8)
		&"torrent_hits":
			_crown(at)
			_burst(at, 14, Color(0.6, 0.76, 0.82, 0.5))
		&"last_call":
			_lean(false)
			_go_dark()


func _process(delta: float) -> void:
	# A gentle pull while it wakes, and everything it has while it drinks.
	var goal: float = gullet.draws() / Gullet.STRONG
	if gullet.step == Gullet.Step.WAKING and gullet.clock > 4.0 and gullet.clock < 15.0 and gullet.is_first_look:
		goal = 0.3
	_drawn = move_toward(_drawn, goal, delta * 1.2)
	_streaks.emitting = _drawn > 0.05
	_streaks.speed_scale = 0.35 + _drawn
	_slide(delta)


# The flame tips towards its mouth, as it does towards wherever he wants to go.
func _lean(on: bool) -> void:
	var at: Node3D = gullet.body
	if on and not at.is_in_group(LanternSpirit.LEADS_TO_GROUP):
		at.add_to_group(LanternSpirit.LEADS_TO_GROUP)
	elif not on and at.is_in_group(LanternSpirit.LEADS_TO_GROUP):
		at.remove_from_group(LanternSpirit.LEADS_TO_GROUP)


func _surge(at: Vector3, high: float) -> void:
	var here: Vector3 = gullet.arena.water.to_local(at)
	for section: int in 3:
		gullet.arena.water.strike_water(Vector2(here.x + (section - 1) * 5.0, here.z), section, high)


# The water boils white round the foot of a pillar for as long as it takes to go down.
func _churn(at: Vector3) -> void:
	var white: GPUParticles3D = GulletLook.spume(70, 1.1, Vector3(2.0, 0.1, 2.0), Vector2(3.0, 7.0), 9.0,
			Vector2(0.8, 2.4), Color(0.74, 0.88, 0.94, 0.75), 0.6)
	add_child(white)
	white.global_position = at
	var ends: Tween = white.create_tween()
	ends.tween_interval(2.2)
	ends.tween_callback(white.set_emitting.bind(false))
	ends.tween_interval(1.5)
	ends.tween_callback(white.queue_free)


func _burst(at: Vector3, count: int, tint: Color = Color(0.42, 0.47, 0.5, 0.6)) -> void:
	var dust: GPUParticles3D = GulletLook.spume(count, 1.0, Vector3.ONE * 0.5, Vector2(2.0, 6.0), 8.0,
			Vector2(0.5, 1.7), tint, 0.7)
	dust.one_shot = true
	dust.explosiveness = 0.95
	add_child(dust)
	dust.global_position = at
	dust.finished.connect(dust.queue_free)
	dust.emitting = true


# Water thrown up in a ring where the jet comes down, and the foam it leaves running outwards.
func _crown(at: Vector3) -> void:
	var foam: MeshInstance3D = GulletLook.foam(Vector2.ONE * Gullet.JET_RADIUS * 3.4, 0.1)
	add_child(foam)
	foam.global_position = at + Vector3.UP * 0.06
	var look: ShaderMaterial = foam.material_override as ShaderMaterial
	look.set_shader_parameter(&"much", 1.0)
	look.set_shader_parameter(&"bare", 1.0)
	var runs: Tween = foam.create_tween().set_parallel()
	runs.tween_property(foam, "scale", Vector3.ONE * 1.25, 0.9).from(Vector3.ONE * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	runs.tween_method(func(much: float) -> void: look.set_shader_parameter(&"much", much), 1.0, 0.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	runs.chain().tween_callback(foam.queue_free)
	var ring: GPUParticles3D = GulletLook.spume(26, 0.8, Vector3.ONE, Vector2(3.5, 6.0), 13.0, Vector2(0.5, 1.3), Color(0.6, 0.78, 0.85, 0.5), 0.3)
	var moves: ParticleProcessMaterial = ring.process_material as ParticleProcessMaterial
	moves.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	moves.emission_ring_axis = Vector3.UP
	moves.emission_ring_radius = Gullet.JET_RADIUS * 0.7
	moves.emission_ring_inner_radius = Gullet.JET_RADIUS * 0.5
	moves.emission_ring_height = 0.1
	moves.radial_velocity_min = 1.0
	moves.radial_velocity_max = 2.0
	moves.spread = 12.0
	ring.one_shot = true
	ring.explosiveness = 1.0
	add_child(ring)
	ring.global_position = at
	ring.finished.connect(ring.queue_free)
	ring.emitting = true


func _build_stones() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1180
	# Chips of the floor: dull, and dry on top.
	var gritty: StandardMaterial3D = StandardMaterial3D.new()
	gritty.albedo_color = Color(0.1, 0.125, 0.145)
	gritty.roughness = 0.85
	for i: int in STONES:
		var stone: MeshInstance3D = MeshInstance3D.new()
		var lump: SphereMesh = SphereMesh.new()
		lump.radial_segments = 5
		lump.rings = 2
		lump.radius = rng.randf_range(0.05, 0.13)
		lump.height = lump.radius * rng.randf_range(0.8, 1.2)
		stone.mesh = lump
		stone.rotation = Vector3(rng.randf() * 0.4, rng.randf() * TAU, rng.randf() * 0.4)
		stone.material_override = gritty
		add_child(stone)
		_stones.append(stone)
		_speeds.append(rng.randf_range(0.6, 1.3))
		_scatter(i)


func _scatter(i: int) -> void:
	# An even, fixed spread over the dry middle.
	var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * sqrt((i + 0.5) / STONES) * 5.2
	_stones[i].position = Vector3(out.x, 0.04, out.z)
	_stones[i].show()


# They go over the edge and are gone, until the next time it starts.
func _slide(delta: float) -> void:
	if _drawn <= 0.0:
		return
	for i: int in STONES:
		var stone: MeshInstance3D = _stones[i]
		if not stone.visible:
			continue
		var way: Vector3 = (gullet.body.position - stone.position).slide(Vector3.UP).normalized()
		var fast: float = _speeds[i] * _drawn * 4.5
		stone.position += way * fast * delta
		stone.rotate(way.cross(Vector3.UP).normalized(), -fast * delta * 6.0)
		if Vector2(stone.position.x, stone.position.z).length() > GulletArena.DRY + 0.4:
			stone.hide()


func _build_streaks() -> void:
	_streaks = GulletLook.spume(46, 1.5, Vector3(9, 2.2, 7), Vector2(0.0, 0.4), 0.0,
			Vector2(0.9, 2.4), Color(0.5, 0.66, 0.72, 0.12), 0.6)
	var moves: ParticleProcessMaterial = _streaks.process_material as ParticleProcessMaterial
	moves.gravity = Vector3(0, 0.3, -9.0)
	moves.spread = 180.0
	_streaks.position = Vector3(0, 1.8, 2)
	_streaks.visibility_aabb = AABB(Vector3(-16, -6, -24), Vector3(32, 16, 40))
	_streaks.emitting = false
	add_child(_streaks)


func _say_name() -> void:
	_card = CanvasLayer.new()
	_card.layer = 14
	add_child(_card)
	var sheet: VBoxContainer = VBoxContainer.new()
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.anchor_top = 0.72
	sheet.anchor_bottom = 0.92
	sheet.alignment = BoxContainer.ALIGNMENT_CENTER
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(sheet)
	sheet.add_child(_words(Gullet.NAME.to_upper(), NAME_FONT, 30, Color("e9dfc4")))
	sheet.add_child(_words(Gullet.TITLE, LINE_FONT, 17, Color("a9c4c8")))
	sheet.modulate.a = 0.0
	var shows: Tween = _card.create_tween()
	shows.tween_property(sheet, "modulate:a", 1.0, 0.5)
	shows.tween_interval(2.6)
	shows.tween_property(sheet, "modulate:a", 0.0, 0.9)
	shows.tween_callback(_card.queue_free)


func _words(text: String, font: Font, size: int, tint: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", tint)
	label.add_theme_color_override(&"font_outline_color", Color(0.01, 0.03, 0.04, 0.85))
	label.add_theme_constant_override(&"outline_size", 4)
	return label


# The cold light goes out with it. He gutters to an ember, and for a moment there is nothing at
# all. Then he catches, and the hall comes back quiet.
func _go_dark() -> void:
	var air: Environment = get_world_3d().environment
	var spirit: LanternSpirit = gullet.player.get_node(^"LanternSpirit") as LanternSpirit
	for node: Node in gullet.arena.find_children("*", "SpotLight3D", true, false):
		var light: Light3D = node as Light3D
		_lights[light] = light.light_energy
	for node: Node in gullet.arena.find_children("*", "GeometryInstance3D", true, false):
		var look: ShaderMaterial = (node as GeometryInstance3D).material_override as ShaderMaterial
		if look != null and GulletLook.is_stone(look) and look not in _stone:
			_stone.append(look)
	for node: Node in gullet.find_children("*", "GeometryInstance3D", true, false):
		var wet: ShaderMaterial = _water_on(node)
		if wet != null and wet not in _airs:
			_airs.append(wet)
	_light_ember(spirit)
	_ambient = air.ambient_light_energy if air != null else -1.0
	_flame = spirit.warmth
	spirit.is_snuffed = true
	_dark = create_tween()
	_dark.tween_interval(DARKENS)
	_dark.tween_method(_dim, 1.0, 0.0, 0.9)
	_dark.parallel().tween_callback(spirit.give_flame.bind(1.0)).set_delay(0.5)
	_dark.tween_interval(CATCHES - DARKENS - 0.9)
	_dark.tween_callback(func() -> void:
		spirit.rekindle(maxf(_flame, 0.6) - spirit.warmth, 1.4)
		_flame = -1.0)
	_dark.tween_method(_dim, 0.0, 1.0, 3.0).set_delay(0.8)
	_dark.tween_callback(_lift_dark)


# The spray, surf, foam or falling water [param node] is, which has a little light of its own.
func _water_on(node: Node) -> ShaderMaterial:
	var look: ShaderMaterial = (node as GeometryInstance3D).material_override as ShaderMaterial
	if node is GPUParticles3D and (node as GPUParticles3D).draw_pass_1 != null:
		look = (node as GPUParticles3D).draw_pass_1.surface_get_material(0) as ShaderMaterial
	if look != null and look.shader in [GulletLook.SPUME, GulletLook.SURF, GulletLook.FOAM, GulletLook.FALLS]:
		return look
	return null


# What is left of his flame: enough to see who is holding on to it.
func _light_ember(spirit: LanternSpirit) -> void:
	_ember = OmniLight3D.new()
	_ember.light_color = Color("ff9a4a")
	_ember.omni_range = 7.5
	_ember.light_energy = 0.0
	_ember.light_specular = 0.3
	spirit.add_child(_ember)


func _dim(share: float) -> void:
	for look: ShaderMaterial in _airs:
		look.set_shader_parameter(&"lights", share)
	if is_instance_valid(_ember):
		_ember.light_energy = EMBER * (1.0 - share)
	for light: Light3D in _lights:
		if is_instance_valid(light):
			light.light_energy = _lights[light] * share
	for look: ShaderMaterial in _stone:
		look.set_shader_parameter(&"lights", share)
	if _ambient >= 0.0:
		get_world_3d().environment.ambient_light_energy = _ambient * lerpf(0.06, 1.0, share)


# The air and his flame belong to the whole place, so they are always given back.
func _lift_dark() -> void:
	if _dark != null:
		_dark.kill()
		_dark = null
	if is_instance_valid(gullet.player):
		(gullet.player.get_node(^"LanternSpirit") as LanternSpirit).is_snuffed = false
	if _lights.is_empty():
		return
	_dim(1.0)
	_airs.clear()
	if is_instance_valid(_ember):
		_ember.queue_free()
	_lights.clear()
	_ambient = -1.0
	if _flame >= 0.0 and is_instance_valid(gullet.player):
		(gullet.player.get_node(^"LanternSpirit") as LanternSpirit).warmth = _flame
		_flame = -1.0


func _settle() -> void:
	_lean(false)
	_lift_dark()
	for i: int in STONES:
		_scatter(i)
