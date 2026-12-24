class_name DrinkGlow
extends Node
## What the warmth of a drink looks like (#950). Steam and lantern light come out
## of the open flask, each mouthful glows its way down, and as the hearts come back
## the warmth runs out from the chest through the whole body, with embers and curls
## of steam going up round it. It dies down a little after the drink is over.
##
## It only listens: the [Eater] says when it begins, heals and ends. Broken off
## before the hearts came back, or hit at any time, it's gone in a moment. Between
## drinks it's hidden and doesn't run, and nothing of it is left on the character.

const WARMTH: Shader = preload("res://shaders/drink_warmth.gdshader")
const CURL: Shader = preload("res://shaders/drink_curl.gdshader")
const HALO: Shader = preload("res://shaders/drink_halo.gdshader")
const EMBER: Shader = preload("res://shaders/drink_ember.gdshader")
## The top of the flask, from its foot, in its own metres.
const NECK: Vector3 = Vector3(0.0, 0.178, 0.0)
## Everything is drawn for this many frames, unseen, before the first drink: the
## first time anything is drawn the game can stop for a moment. It waits its turn
## behind [HitFeel], which does the same with the same slot on the body.
const REHEARSAL_WAIT: int = 12
const REHEARSAL_FRAMES: int = 3

@export_group("When, in seconds from the lift")
## A mouthful starts down at each of these, and is in the chest this much later.
@export var gulps_at: Array[float] = [0.62, 0.8]
@export var swallow_seconds: float = 0.2
@export var lips_at: float = 0.5

@export_group("After the hearts come back, in seconds")
## How long the warmth takes to run through the body, and the last of it to go.
@export var spread_seconds: float = 0.5
@export var after_seconds: float = 1.5
## How long the curls take to climb.
@export var curl_seconds: float = 1.15

@export_group("How")
@export var light_color: Color = Color(1.0, 0.68, 0.32)
@export_range(0.0, 16.0) var flask_light: float = 0.65
@export_range(0.0, 16.0) var warm_light: float = 3.6
## How quickly it's gone when it's broken off, in seconds.
@export var fade_seconds: float = 0.15

var _gone: float = 0.0
## Since the hearts came back, or -1 before they have.
var _warmed: float = -1.0
## Down to 0 as it's broken off.
var _left: float = 1.0
var _is_running: bool = false
var _is_fading: bool = false
var _pours: bool = false
var _corked: bool = false
var _rehearsal: int = 0
var _lit: Array[MeshInstance3D] = []
var _lit_flask: Array[MeshInstance3D] = []
var _chest_bone: int = -1
var _head_bone: int = -1
var _mouth: Vector3 = Vector3.ZERO
var _chest: Vector3 = Vector3.ZERO
var _neck: Vector3 = Vector3.ZERO

var _body: ShaderMaterial = _painted(WARMTH)
var _flask: ShaderMaterial = _painted(WARMTH)
var _steam: MeshInstance3D = null
var _curls: MeshInstance3D = null
var _neck_halo: MeshInstance3D = null
var _aura: MeshInstance3D = null
var _embers: GPUParticles3D = null
var _light: OmniLight3D = null

@onready var _player: Player3D = get_parent() as Player3D
@onready var _model: Node3D = $"../Model"
@onready var _character: CharacterModel = get_node_or_null(^"../Model/Character") as CharacterModel
@onready var _carried: CarriedStack3D = get_node_or_null(^"../CarriedStack") as CarriedStack3D
@onready var _eater: Eater = $"../Eater"
@onready var _duellist: Duellist = $"../Duellist"


func _ready() -> void:
	# Put where the body is drawn each frame, after the hands have been.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 50
	_build()
	_show(false)
	_eater.began.connect(_on_began)
	_eater.healed.connect(_on_healed)
	_eater.ended.connect(_on_ended)
	# Before HitFeel's own, so the body is free for its rim (it follows in the scene).
	_duellist.hurt.connect(_on_hurt)


func _exit_tree() -> void:
	_let_go()


func _process(delta: float) -> void:
	if not _is_running:
		_rehearse()
		return
	_gone += delta
	if _eater.is_eating():
		var told: float = _eater.progress() * _eater.seconds
		# It counts in ticks: stay smooth between them.
		if absf(told - _gone) > 0.04:
			_gone = told
	if _warmed >= 0.0:
		_warmed += delta
	if _is_fading:
		_left = maxf(_left - delta / fade_seconds, 0.0)
	if _left <= 0.0 or _warmed > maxf(after_seconds, curl_seconds):
		_stop()
		return
	_follow()
	_paint()


## Whether any of it is showing.
func is_glowing() -> bool:
	return _is_running


## Whether it's on its way out early.
func is_fading() -> bool:
	return _is_running and _is_fading


func _on_began(food: ItemInstance) -> void:
	_stop()
	_rehearsal = REHEARSAL_WAIT + REHEARSAL_FRAMES
	_pours = food.item.liquid
	_corked = _player.toolbar.top().item.vessel_shape == Item.VesselShape.FLASK
	_gone = 0.0
	_warmed = -1.0
	_left = 1.0
	_is_fading = false
	_is_running = true
	set_process(true)
	_find_bones()
	_follow()
	_paint()
	_show(true)


func _on_healed(_halves: int) -> void:
	if not _is_running:
		return
	_warmed = 0.0
	_embers.emitting = true
	_embers.restart()


func _on_ended(_finished: bool) -> void:
	# Rolling away with the hearts already back keeps the glow: you got them.
	if _is_running and _warmed < 0.0:
		_is_fading = true


# The blow has a rim of its own to put on the body, so the warmth leaves that at once.
func _on_hurt(_halves: int) -> void:
	_let_go()
	if _is_running:
		_is_fading = true


func _stop() -> void:
	_is_running = false
	_is_fading = false
	_let_go()
	_embers.emitting = false
	_show(false)
	set_process(_rehearsal < REHEARSAL_WAIT + REHEARSAL_FRAMES)


# Where the mouth, the chest and the flask's neck are, as they're drawn.
func _follow() -> void:
	var stands: Transform3D = _model.get_global_transform_interpolated()
	_mouth = stands * Vector3(0.0, 1.05, -0.12)
	_chest = stands * Vector3(0.0, 0.74, 0.0)
	if _character != null and is_instance_valid(_character.skeleton) and _chest_bone >= 0:
		var rig: Skeleton3D = _character.skeleton
		var drawn: Transform3D = rig.get_global_transform_interpolated()
		_chest = drawn * rig.get_bone_global_pose(_chest_bone).origin
		if _head_bone >= 0:
			_mouth = drawn * rig.get_bone_global_pose(_head_bone).origin - stands.basis.z * 0.07
	_neck = _mouth
	if _carried != null and _carried.visible and _carried.is_flask():
		_neck = _carried.global_transform * NECK
	_steam.global_position = _neck
	_neck_halo.global_position = _neck
	_curls.global_transform = Transform3D(stands.basis.orthonormalized(), stands.origin)
	_aura.global_position = _chest
	_embers.global_position = stands.origin
	_paint_at(_body, &"heart", _chest)
	_paint_at(_flask, &"heart", _neck)
	_put(_aura, &"floor_height", stands.origin.y)
	# Low in front, on the side away from the flask, so the ground takes most of it.
	var ahead: Vector3 = stands.origin + stands.basis * Vector3(0.1, 0.62, -0.5)
	_light.global_position = (_neck + Vector3.UP * 0.06 - stands.basis.z * 0.05).lerp(
			ahead, smoothstep(-0.05, 0.1, _warmed))


# Every strength, for this moment.
func _paint() -> void:
	var calm: bool = GameSettings.steady_hud
	var opened: float = 0.0
	var gathered: float = 0.0
	var sip: float = 0.0
	if _corked and _pours:
		opened = smoothstep(_eater.cork_at, _eater.cork_at + 0.12, _gone)
		for at: float in gulps_at:
			var down: float = (_gone - at) / swallow_seconds
			gathered += clampf(down, 0.0, 1.0) / gulps_at.size()
			if down > 0.0 and down < 1.0 and not calm:
				sip = sin(down * PI)
				_paint_at(_body, &"mouthful", _mouth.lerp(_chest, down * down * (3.0 - 2.0 * down)))
	else:
		gathered = smoothstep(_eater.heal_at - 0.45, _eater.heal_at, _gone)
	var drunk: float = smoothstep(_eater.heal_at - 0.15, _eater.heal_at + 0.02, _gone)
	var at_lips: float = smoothstep(lips_at - 0.12, lips_at, _gone)
	var flask: float = opened * (1.0 - drunk) * _left
	var wave: float = 0.0
	var after: float = 0.0
	var burst: float = 0.0
	if _warmed >= 0.0:
		var spread: float = clampf(_warmed / spread_seconds, 0.0, 1.0)
		wave = (1.0 - smoothstep(0.45, 1.25, _warmed / spread_seconds)) * (0.45 if calm else 1.0)
		_put_body(&"reached", 0.06 + 1.05 * (1.0 - (1.0 - spread) * (1.0 - spread)))
		after = smoothstep(0.05, 0.4, _warmed) * (1.0 - smoothstep(0.45, after_seconds, _warmed))
		burst = smoothstep(0.0, 0.09, _warmed) * pow(1.0 - minf(_warmed / after_seconds, 1.0), 2.0)
		gathered *= 1.0 - smoothstep(0.05, 0.4, _warmed)
	if gathered > 0.0 and _left >= 1.0:
		_light_up()
	_put_body(&"wave", wave * _left)
	_put_body(&"after", after * _left)
	_put_body(&"gathered", gathered * 0.8 * _left)
	_put_body(&"mouthful_glow", sip * 1.25 * _left)
	_flask.set_shader_parameter(&"gathered", flask * (0.75 + 0.35 * sip))
	if flask > 0.0:
		_light_flask()
	_put(_steam, &"strength", opened * (1.0 - at_lips) * (1.0 - drunk) * _left)
	_put(_steam, &"head", smoothstep(_eater.cork_at, _eater.cork_at + 0.3, _gone) * 1.15)
	_put(_neck_halo, &"strength", flask * (0.65 + 0.35 * sip))
	_put(_aura, &"strength", burst * (0.5 if calm else 1.0) * _left)
	_aura.scale = Vector3(1.9, 2.2, 1.0) * (1.0 if calm else lerpf(0.75, 1.1, ease(minf(maxf(_warmed, 0.0) / 0.5, 1.0), 0.3)))
	_put(_curls, &"strength", 0.0 if _warmed < 0.0 else _left)
	_put(_curls, &"head", maxf(_warmed, 0.0) / curl_seconds * 1.75)
	(_embers.material_override as ShaderMaterial).set_shader_parameter(&"strength", _left)
	_light.light_energy = (flask * flask_light * (0.7 + 0.5 * gathered) \
			+ burst * warm_light * (0.5 if calm else 1.0)) * _left


# Over every part of the body, the shut eyes among them, or a blink would put it out.
func _light_up() -> void:
	if not _lit.is_empty():
		return
	var wearer: Node = _model
	if _character != null and is_instance_valid(_character.skeleton):
		wearer = _character
	for node: Node in wearer.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if part.material_overlay == null:
			part.material_overlay = _body
			_lit.append(part)


func _light_flask() -> void:
	if not _lit_flask.is_empty() or _carried == null or _carried.shown() == null:
		return
	for node: Node in _carried.shown().find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if part.material_overlay == null:
			part.material_overlay = _flask
			_lit_flask.append(part)


func _let_go() -> void:
	_clear(_lit, _body)
	_clear(_lit_flask, _flask)


# The flask's model is made again when it's emptied, so some may have gone.
func _clear(parts: Array[MeshInstance3D], paint: ShaderMaterial) -> void:
	for index: int in parts.size():
		if is_instance_valid(parts[index]) and parts[index].material_overlay == paint:
			parts[index].material_overlay = null
	parts.clear()


func _rehearse() -> void:
	if not _model.is_visible_in_tree():
		return
	_rehearsal += 1
	if _rehearsal == REHEARSAL_WAIT:
		_left = 0.0
		_gone = 0.0
		_warmed = -1.0
		_follow()
		_paint()
		_light_up()
		_embers.restart()
		_show(true)
	elif _rehearsal >= REHEARSAL_WAIT + REHEARSAL_FRAMES:
		_stop()


func _find_bones() -> void:
	_chest_bone = -1
	_head_bone = -1
	if _character == null or not is_instance_valid(_character.skeleton):
		return
	_chest_bone = _character.skeleton.find_bone(_character.bone_name("spine_03"))
	_head_bone = _character.skeleton.find_bone("Head")


func _show(on: bool) -> void:
	for piece: VisualInstance3D in [_steam, _curls, _neck_halo, _aura, _embers, _light]:
		piece.visible = on


func _put(piece: MeshInstance3D, setting: StringName, value: float) -> void:
	(piece.material_override as ShaderMaterial).set_shader_parameter(setting, value)


func _put_body(setting: StringName, value: float) -> void:
	_body.set_shader_parameter(setting, value)


func _paint_at(paint: ShaderMaterial, setting: StringName, at: Vector3) -> void:
	paint.set_shader_parameter(setting, at)


func _build() -> void:
	_flask.set_shader_parameter(&"gathered_size", 0.1)
	_steam = _piece("Steam", _ribbons(_steam_lines(), 0.03), _painted(CURL))
	_set_all(_steam, {&"cover": 0.62, &"light": 0.12, &"sway": 0.035, &"tail": 3.0,
			&"outer": Color(1.0, 0.76, 0.46)})
	_curls = _piece("Curls", _ribbons(_curl_lines(), 0.07), _painted(CURL))
	_set_all(_curls, {&"cover": 0.62, &"light": 0.35, &"sway": 0.055, &"tail": 0.9})
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	_neck_halo = _piece("NeckHalo", quad, _painted(HALO))
	_neck_halo.scale = Vector3(0.42, 0.42, 1.0)
	_set_all(_neck_halo, {&"cover": 0.32, &"light": 0.26, &"ragged": 0.3})
	_aura = _piece("Aura", quad, _painted(HALO))
	_set_all(_aura, {&"cover": 0.6, &"light": 0.3, &"ragged": 0.8, &"behind": 0.35})
	_embers = _make_embers()
	add_child(_embers)
	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.light_color = light_color
	_light.light_energy = 0.0
	_light.omni_range = 3.2
	_light.omni_attenuation = 1.2
	_light.light_specular = 0.0
	_light.shadow_enabled = false
	add_child(_light)


func _set_all(piece: MeshInstance3D, settings: Dictionary[StringName, Variant]) -> void:
	for setting: StringName in settings:
		(piece.material_override as ShaderMaterial).set_shader_parameter(setting, settings[setting])


func _piece(called: String, shape: Mesh, paint: ShaderMaterial) -> MeshInstance3D:
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.name = called
	piece.mesh = shape
	piece.material_override = paint
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece


func _make_embers() -> GPUParticles3D:
	var rise: ParticleProcessMaterial = ParticleProcessMaterial.new()
	rise.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	rise.emission_shape_offset = Vector3(0.0, 0.55, 0.0)
	rise.emission_ring_axis = Vector3.UP
	rise.emission_ring_radius = 0.36
	rise.emission_ring_inner_radius = 0.2
	rise.emission_ring_height = 0.9
	rise.direction = Vector3.UP
	rise.spread = 25.0
	rise.initial_velocity_min = 0.25
	rise.initial_velocity_max = 0.95
	rise.gravity = Vector3(0.0, 0.35, 0.0)
	rise.tangential_accel_min = 0.6
	rise.tangential_accel_max = 1.5
	rise.damping_min = 0.2
	rise.damping_max = 0.6
	rise.scale_min = 0.45
	rise.scale_max = 1.25
	var size: Curve = Curve.new()
	size.add_point(Vector2(0.0, 0.2))
	size.add_point(Vector2(0.12, 1.0))
	size.add_point(Vector2(1.0, 0.15))
	var sizes: CurveTexture = CurveTexture.new()
	sizes.curve = size
	rise.scale_curve = sizes
	var fade: Gradient = Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.08, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var fades: GradientTexture1D = GradientTexture1D.new()
	fades.gradient = fade
	rise.color_ramp = fades
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.095, 0.095)
	var embers: GPUParticles3D = GPUParticles3D.new()
	embers.name = "Embers"
	embers.amount = 40
	embers.lifetime = 1.4
	embers.one_shot = true
	embers.explosiveness = 0.72
	embers.randomness = 0.6
	embers.fixed_fps = 0
	embers.emitting = false
	embers.process_material = rise
	embers.draw_pass_1 = quad
	embers.material_override = _painted(EMBER)
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	embers.visibility_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3.0, 4.0, 3.0))
	return embers


# Drawn after the painted filter, like everything see-through.
static func _painted(look: Shader) -> ShaderMaterial:
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = look
	return paint


# Three thin wisps off the neck of the flask.
static func _steam_lines() -> Array[PackedVector3Array]:
	var lines: Array[PackedVector3Array] = []
	for strand: int in 3:
		var line: PackedVector3Array = PackedVector3Array()
		for step: int in 17:
			var up: float = step / 16.0
			var turn: float = strand * TAU / 3.0 + up * 3.6
			line.append(Vector3(cos(turn) * (0.008 + 0.035 * up), 0.3 * up * (1.0 - 0.18 * strand),
					sin(turn) * (0.008 + 0.035 * up)))
		lines.append(line)
	return lines


# Three curls climbing round the body, from the knees to over the head.
static func _curl_lines() -> Array[PackedVector3Array]:
	var lines: Array[PackedVector3Array] = []
	for strand: int in 3:
		var line: PackedVector3Array = PackedVector3Array()
		for step: int in 41:
			var up: float = step / 40.0
			var turn: float = strand * TAU / 3.0 + 0.5 + up * (4.6 + 0.5 * strand)
			var wide: float = 0.27 + 0.13 * sin(up * PI) - 0.13 * up * up
			line.append(Vector3(cos(turn) * wide, 0.18 + 0.12 * strand + 1.2 * up, sin(turn) * wide))
		lines.append(line)
	return lines


# One mesh of them all: see shaders/drink_curl.gdshader for what it holds.
static func _ribbons(lines: Array[PackedVector3Array], half_width: float) -> ArrayMesh:
	var points: PackedVector3Array = PackedVector3Array()
	var ways: PackedVector3Array = PackedVector3Array()
	var places: PackedVector2Array = PackedVector2Array()
	var owns: PackedVector2Array = PackedVector2Array()
	var corners: PackedInt32Array = PackedInt32Array()
	for strand: int in lines.size():
		var line: PackedVector3Array = lines[strand]
		var last: int = line.size() - 1
		for step: int in line.size():
			var way: Vector3 = line[mini(step + 1, last)] - line[maxi(step - 1, 0)]
			var first: int = points.size()
			for side: int in 2:
				points.append(line[step])
				ways.append(way.normalized())
				places.append(Vector2(step / float(last), side))
				owns.append(Vector2(strand, half_width))
			if step < last:
				corners.append_array([first, first + 1, first + 2, first + 2, first + 1, first + 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = ways
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_TEX_UV2] = owns
	arrays[Mesh.ARRAY_INDEX] = corners
	var ribbon: ArrayMesh = ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ribbon.custom_aabb = AABB(Vector3(-0.8, -0.3, -0.8), Vector3(1.6, 2.4, 1.6))
	return ribbon
