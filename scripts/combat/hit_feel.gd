class_name HitFeel
extends Node
## Makes the player's blows, and the ones they take, land with weight. It
## only listens: the [Duellist] says what happened, and this answers with
## a freeze ([HitStop]), a camera shake, sparks off the pan, a warm rim
## around the player while they can't be hit again, and the sound muffling for a
## moment when they're hurt.
##
## The screen's flash, fog and colour drain are the HUD's [HurtOverlay];
## the sounds are [DuelSounds].

const ImpactBurst = preload("res://scripts/combat/impact_burst.gd")

## The name of the low-pass effect on the Master bus that muffles the sound.
const MUFFLE_EFFECT: StringName = &"Muffle"
## The muffle's cutoff at its deepest, in Hz: only the low end gets through.
const MUFFLED_HZ: float = 500.0
## The cutoff the muffle opens back up to, in Hz: everything gets through.
const CLEAR_HZ: float = 20000.0
## How many frames the first blow's effects are drawn for, unseen, before there
## is one (see [method _rehearse]).
const REHEARSAL_FRAMES: int = 3

## How far a strike that counts shakes the camera, in metres.
@export var strike_shake: float = 0.06
## How far the strike that kills a crab (or flips it) shakes the camera, in metres.
@export var kill_shake: float = 0.14
## How far a cut that is turned away shakes the camera, in metres.
@export var glance_shake: float = 0.02
## How far a parry shakes the camera, in metres.
@export var parry_shake: float = 0.08
## How far a blow landing on the player shakes the camera, in metres.
@export var hurt_shake: float = 0.22
## How long the sound stays muffled after a blow lands, in seconds.
@export var muffle_seconds: float = 0.8
## How big the knife's glints are as a charge starts, and when it's full,
## against their size in the scene.
@export var glint_scale_start: float = 0.4
@export var glint_scale_full: float = 1.6

## How muffled the sound is, from 0 (clear) to 1 (deepest).
var muffle: float:
	get:
		return _muffle

var _muffle: float = 0.0
var _rim: ShaderMaterial = ShaderMaterial.new()
var _lit: Array[MeshInstance3D] = []
var _rim_time: float = 0.0
## The unseen burst, while the effects are rehearsed, and the frames left.
var _rehearsal: ImpactBurst = null
var _rehearsal_left: int = REHEARSAL_FRAMES
## The Master bus's muffle effect and its index there, or null and -1 if
## the bus layout doesn't have one.
var _muffle_effect: AudioEffectLowPassFilter = null
var _muffle_index: int = -1
## The glints along the knife while it charges, and their burst when it's
## full, or null if the knife hasn't got them.
var _glint: CPUParticles3D = null
var _glint_burst: CPUParticles3D = null

@onready var _duellist: Duellist = $"../Duellist"
@onready var _hit_stop: HitStop = $"../HitStop"
@onready var _camera_rig: CameraRig = $"../CameraRig"
@onready var _model: Node3D = $"../Model"
@onready var _sparks: CPUParticles3D = $"../Model/Sparks"


func _ready() -> void:
	_duellist.strike_landed.connect(_on_strike_landed)
	_duellist.glanced.connect(_on_glanced)
	_duellist.parried.connect(_on_parried)
	_duellist.parried_perfectly.connect(_on_parried_perfectly)
	_duellist.slipped.connect(_on_slipped)
	_duellist.hurt.connect(_on_hurt)
	_duellist.combo.charge_filled.connect(_on_charge_filled)
	_glint = _duellist.knife.get_node_or_null("Glint") as CPUParticles3D
	_glint_burst = _duellist.knife.get_node_or_null("GlintBurst") as CPUParticles3D
	_rim.shader = preload("res://shaders/ember_rim.gdshader")
	_find_muffle()


func _process(delta: float) -> void:
	if _rehearsal_left > 0:
		_rehearse()
	elif not _lit.is_empty():
		if _duellist.is_invulnerable():
			_rim_time = 0.0 if GameSettings.steady_hud else _rim_time + delta
			_rim.set_shader_parameter(&"strength", 0.68 + 0.22 * cos(_rim_time * 14.0))
		else:
			_clear_rim()
	_shine()
	if _muffle > 0.0:
		_muffle = maxf(_muffle - delta / muffle_seconds, 0.0)
		_apply_muffle()


func _exit_tree() -> void:
	_clear_rim()
	# Never leave the whole game muffled.
	if _muffle > 0.0:
		_muffle = 0.0
		_apply_muffle()


## The cutoff, in Hz, for the sound muffled by [param amount], from 0 (clear)
## to 1 (deepest). Ears hear pitch on a log scale, so it falls evenly through
## the octaves rather than in Hz.
static func muffle_hz(amount: float) -> float:
	return CLEAR_HZ * pow(MUFFLED_HZ / CLEAR_HZ, clampf(amount, 0.0, 1.0))


## How long [param cut] landing freezes the game, in physics ticks: its own
## [member KnifeCut.hitstop_ticks], longer for a critical, and longer still
## if it killed or flipped the crab.
static func strike_ticks(cut: KnifeCut, killed: bool, flipped: bool,
		critical: bool = false) -> int:
	if killed:
		return maxi(cut.hitstop_ticks, HitStop.KILL_TICKS)
	if flipped:
		return maxi(cut.hitstop_ticks, HitStop.FLIP_TICKS)
	return cut.hitstop_ticks + (HitStop.CRITICAL_EXTRA_TICKS if critical else 0)


# Every creature takes a cut the same way: the freeze, the painted stroke and
# the shake. Where the stroke lands, and how the body answers, is its own.
func _on_strike_landed(foe: Node3D, killed: bool, cut: KnifeCut) -> void:
	var crab: Crab = foe as Crab
	var critical: bool = crab != null and crab.last_hit_critical
	var flipped: bool = crab != null and crab.is_flipped() and cut.flips_lunging
	_hit_stop.freeze(strike_ticks(cut, killed, flipped, critical))
	var from: Vector3 = _model.global_position
	var major: bool = killed or flipped
	var size: float = 1.32 if major else (1.1 if critical or cut.hitstop_ticks >= 7 else 0.92)
	var at: Vector3 = _contact(foe, from)
	var travel: Vector3 = Duellist.flat_direction(from, at if foe is GulletTendril else foe.global_position)
	var burst: ImpactBurst = ImpactBurst.new()
	if crab != null:
		burst.pull = crab.stroke_pull
		burst.fleck = crab.stroke_fleck
		burst.tone = crab.stroke_tone
		size = minf(size, crab.stroke_limit)
	_burst(burst, at, travel, size, major)
	# The bigger the blow, the bigger the shake.
	var shake: float = strike_shake * float(cut.hitstop_ticks) / 4.0
	_camera_rig.shake(kill_shake if major else shake)


# Reached it, but it wasn't open: a few grey chips and a nudge, so with the
# sound off it doesn't look like a miss. No freeze: nothing gave way.
func _on_glanced(foe: Node3D) -> void:
	var burst: ImpactBurst = ImpactBurst.new()
	burst.dull = true
	var from: Vector3 = _model.global_position
	_burst(burst, _contact(foe, from), Duellist.flat_direction(from, foe.global_position),
			1.0, false)
	_camera_rig.shake(glance_shake)


# Where a cut from [param from] meets [param foe], whatever its kind.
func _contact(foe: Node3D, from: Vector3) -> Vector3:
	if foe is Crab:
		return (foe as Crab).strike_point(from)
	if foe is Stumpback:
		return (foe as Stumpback).strike_point(from)
	if foe is GulletTendril:
		return (foe as GulletTendril).nearest(from) + Vector3.UP * 0.45
	return foe.global_position


func _burst(burst: ImpactBurst, point: Vector3, travel: Vector3, size: float, major: bool,
		parry: bool = false) -> void:
	if get_viewport().get_camera_3d() == null:
		burst.free()
		return
	add_child(burst)
	burst.start(_hit_stop, point, travel, size, major, parry)


func _on_parried() -> void:
	_hit_stop.freeze(HitStop.PARRY_TICKS)
	_camera_rig.shake(parry_shake)
	_sparks.restart()


func _on_parried_perfectly() -> void:
	_hit_stop.freeze(HitStop.FLIP_TICKS)
	_burst(ImpactBurst.new(), _sparks.global_position, -_model.global_basis.z, 1.15, true, true)
	_camera_rig.shake(kill_shake)


# The world holds its breath as the blow goes by.
func _on_slipped() -> void:
	_hit_stop.freeze(HitStop.SLIP_TICKS)


func _on_hurt(_halves: int) -> void:
	if _duellist.hurt_by_water:
		_camera_rig.shake(hurt_shake * 0.4, Vector3.ZERO)
		_muffle = 1.0
		_apply_muffle()
		return
	_hit_stop.freeze(HitStop.HURT_TICKS)
	var away: Vector3 = _duellist.hurt_direction
	_camera_rig.shake(hurt_shake, away)
	var contact: Vector3 = _model.global_position + Vector3.UP * 0.77 - away * 0.28
	if away == Vector3.UP:
		contact = _model.global_position + Vector3.UP * 0.08
	_burst(ImpactBurst.new(), contact, away, 0.56, false)
	if _duellist.is_invulnerable():
		_end_rehearsal()
		_light_rim()
	_muffle = 1.0
	_apply_muffle()


## Whether the knife is glinting (charging).
func is_glinting() -> bool:
	return _glint != null and _glint.emitting


# The knife glints while it charges, the glints growing as the charge fills.
func _shine() -> void:
	if _glint == null:
		return
	var charging: bool = _duellist.is_charging()
	if _glint.emitting != charging:
		_glint.emitting = charging
	if charging:
		var size: float = lerpf(glint_scale_start, glint_scale_full, _duellist.combo.charge())
		_glint.scale_amount_min = size * 0.5
		_glint.scale_amount_max = size


func _on_charge_filled() -> void:
	if _glint_burst != null:
		_glint_burst.restart()


# Draws the glow and a burst for a few frames as soon as the player can be seen,
# usually behind the loading cover. The first time they're drawn the game stops
# for a moment, which used to come with the first blow. Nothing shows: the glow
# has no strength and the burst no size.
func _rehearse() -> void:
	if _rehearsal == null:
		if not _model.is_visible_in_tree():
			return
		_light_rim()
		_rim.set_shader_parameter(&"strength", 0.0)
		_rehearsal = ImpactBurst.new()
		_rehearsal.rehearse()
		add_child(_rehearsal)
		_rehearsal_left = REHEARSAL_FRAMES
		return
	_rehearsal_left -= 1
	if _rehearsal_left == 0:
		_end_rehearsal()
		_clear_rim()


func _end_rehearsal() -> void:
	_rehearsal_left = 0
	if _rehearsal != null:
		_rehearsal.queue_free()
		_rehearsal = null


# Follow the currently equipped twin, including the stand-in when art is absent.
func _light_rim() -> void:
	_clear_rim()
	_rim_time = 0.0
	_rim.set_shader_parameter(&"strength", 0.9)
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if Soaking.laid_over(part) == null and part.is_visible_in_tree():
			Soaking.lay_over(part, _rim)
			_lit.append(part)


func _clear_rim() -> void:
	for part: MeshInstance3D in _lit:
		if is_instance_valid(part):
			Soaking.take_off(part, _rim)
	_lit.clear()


func _find_muffle() -> void:
	var master: int = AudioServer.get_bus_index(&"Master")
	for index: int in AudioServer.get_bus_effect_count(master):
		var effect: AudioEffectLowPassFilter = AudioServer.get_bus_effect(master, index) \
				as AudioEffectLowPassFilter
		if effect != null and effect.resource_name == MUFFLE_EFFECT:
			_muffle_effect = effect
			_muffle_index = index
			return


# Sets the muffle's cutoff, and switches the effect off altogether when the
# sound is clear, so it costs nothing and colours nothing.
func _apply_muffle() -> void:
	if _muffle_effect == null:
		return
	_muffle_effect.cutoff_hz = muffle_hz(_muffle)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"Master"), _muffle_index,
			_muffle > 0.0)
