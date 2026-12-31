class_name BoatDiscovery
extends Node3D
## On the repair node, in boat coordinates. The first scoop is remembered even
## after the water returns. Looking underneath skips both scoops.

const DIP: AudioStream = preload("res://assets/audio/water/pot_dip.wav")
const SPLASH: AudioStream = preload("res://assets/audio/reef/splash_2.wav")
const FULL: float = -0.015
const SEA_LEVEL: float = -0.3

var _scooped: bool = false
var _water: MeshInstance3D = MeshInstance3D.new()
var _spray: CPUParticles3D = CPUParticles3D.new()
var _fish: Node3D = Node3D.new()
var _refill: Tween
var _escape: Tween
var _seam: Vector3

@onready var _hull: VoyageHullRepair = get_parent() as VoyageHullRepair


func _ready() -> void:
	_make_pool()
	_make_spray()
	_fish.visible = false
	add_child(_fish)
	# Same herring as the ones leaping at sea. Its nose points along +Z.
	var model: Node3D = ItemModel.food(preload("res://data/items/herring.tres"), 0.34)
	model.rotation.y = PI
	model.position.y = -0.045
	_fish.add_child(model)


func _process(_delta: float) -> void:
	if _hull.is_repaired():
		_water.hide()
		set_process(false)


func prompt(underwater: bool) -> String:
	if _hull.is_discovered():
		return ""
	if underwater:
		return "Look under the boat"
	return "Bail again" if _scooped else "Bail out our boat"


## The caller commits the discovery and journal together on a true result.
func use(underwater: bool) -> bool:
	if _hull.is_discovered() or _escape != null:
		return false
	if not underwater:
		_bail()
		if not _scooped:
			_scooped = true
			return false
	_seam = to_local(_hull.leak_position())
	_escape = create_tween()
	_escape.tween_method(_dart, 0.0, 1.0, 0.95)
	_escape.tween_callback(_fish.hide)
	return true


func snapshot() -> Dictionary:
	return {"scooped": _scooped}


func restore(data: Dictionary) -> void:
	_scooped = data.get("scooped", false) == true
	if _refill != null:
		_refill.kill()
	if _escape != null:
		_escape.kill()
		_escape = null
	_spray.emitting = false
	_fish.hide()
	_water.position.y = FULL
	_water.visible = not _hull.is_repaired()
	set_process(_water.visible)


func _bail() -> void:
	_sound(DIP, Vector3.ZERO, 1.15)
	_spray.position = Vector3(-0.22, 0.08, 0.42)
	_spray.direction = Vector3(-0.64, 0.76, 0.1)
	_spray.restart()
	if _refill != null:
		_refill.kill()
	_refill = create_tween()
	_refill.tween_property(_water, "position:y", -0.16, 0.27)
	_refill.tween_interval(0.18)
	_refill.tween_property(_water, "position:y", FULL, 1.45).set_trans(Tween.TRANS_SINE)


func _dart(t: float) -> void:
	_fish.visible = true
	var at: Vector3 = _seam + Vector3(2.1 * t - 0.34, 0.0, -0.7 * t * t)
	# Cross the open seam, leap outwards, then dive below the waves.
	var flight: float = maxf(0.0, (t - 0.16) / 0.84)
	at.y += 1.35 * flight - 2.44 * flight * flight
	var crossing: bool = _fish.position.y > SEA_LEVEL and at.y <= SEA_LEVEL
	_fish.position = at
	_fish.basis = Basis.looking_at(Vector3(2.1, (1.35 - 4.88 * flight) / 0.84, -1.4 * t))
	if crossing:
		_spray.position = at
		_spray.direction = Vector3.UP
		_spray.restart()
		_sound(SPLASH, at, 1.4)


func _sound(clip: AudioStream, at: Vector3, pitch: float) -> void:
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	sound.stream = clip
	sound.position = at
	sound.unit_size = 5.0
	sound.volume_db = -7.0
	sound.pitch_scale = pitch
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()


func _make_pool() -> void:
	# The inside narrows more sharply at the bow than at the stern.
	var pool: CylinderMesh = CylinderMesh.new()
	pool.height = 0.006
	pool.cap_bottom = false
	var ripples: ShaderMaterial = ShaderMaterial.new()
	ripples.shader = ItemModel.LIQUID_SHADER
	ripples.set_shader_parameter("colour", Color(0.28, 0.82, 0.88, 0.93))
	pool.material = ripples
	_water.mesh = pool
	_water.scale = Vector3(1.1, 1.0, 2.4)
	_water.position = Vector3(0.0, FULL, 0.2)
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)


func _make_spray() -> void:
	# Take the foam and its colours from the existing leak.
	var leak: CPUParticles3D = _hull.get_node(^"Split/Leak/Water") as CPUParticles3D
	_spray.mesh = leak.mesh
	_spray.emitting = false
	_spray.one_shot = true
	_spray.amount = 38
	_spray.lifetime = 0.68
	_spray.explosiveness = 0.8
	_spray.spread = 13.0
	_spray.initial_velocity_min = 2.6
	_spray.initial_velocity_max = 3.6
	_spray.gravity = Vector3.DOWN * 9.8
	_spray.particle_flag_align_y = true
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spray)
