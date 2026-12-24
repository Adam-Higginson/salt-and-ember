extends Node3D
## Roots on their way up under the player (#902). The turf cracks and a ring closes, then up
## they come: anyone still on the spot is thrown off it. No pan turns them.

const ROOTS: PackedScene = preload("res://assets/placeholder/briar/roots.glb")
const CRACK: Shader = preload("res://scripts/combat/briar_crack.gdshader")
const Dust = preload("res://scripts/combat/briar_dust.gd")
const REACH: float = 1.05
const HALVES: int = 1
## The clip's own times, in seconds: up, and gone again.
const UP: float = 0.1
const GONE: float = 1.5

var warning: float = 0.8

var _age: float = 0.0
var _player: Player3D
var _fighter: Duellist
var _dust: Dust = Dust.new()
var _ground: ShaderMaterial = ShaderMaterial.new()
var _ring: MeshInstance3D = MeshInstance3D.new()
var _glow: OmniLight3D = OmniLight3D.new()
var _clip: AnimationPlayer
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _burst: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _done: bool = false
var _called_off: bool = false


## Nothing comes of them after all, unless they're already up.
func call_off() -> void:
	if _done or _called_off:
		return
	_called_off = true
	_voice.stop()
	var fade: Tween = create_tween()
	fade.tween_method(func(left: float) -> void:
		_ground.set_shader_parameter(&"fade", left)
		_glow.light_energy = 1.5 * left, 1.0, 0.0, 0.25)
	fade.tween_callback(queue_free)


## Send them up at [param spot] after [param seconds].
func start(spot: Vector3, seconds: float, player: Player3D, fighter: Duellist) -> void:
	top_level = true
	global_position = spot
	warning = seconds
	_player = player
	_fighter = fighter
	add_child(_dust)
	var disc: PlaneMesh = PlaneMesh.new()
	disc.size = Vector2.ONE * REACH * 2.3
	_ground.shader = CRACK
	_ring.mesh = disc
	_ring.material_override = _ground
	_ring.position.y = 0.17
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_glow.light_color = Color("7dffc8")
	_glow.omni_range = 2.6
	_glow.light_energy = 0.0
	_glow.position.y = 0.4
	add_child(_glow)
	var body: Node3D = ROOTS.instantiate() as Node3D
	body.rotation.y = spot.x * 5.0 + spot.z * 3.0
	for part: Node in body.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).material_override = _bark()
	add_child(body)
	_clip = body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_clip.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_clip.play(&"burst")
	_clip.advance(0.0)
	_dust.thump(spot, 0.1)
	if _voice.stream != null:
		_voice.play()


func _physics_process(delta: float) -> void:
	# The fight stands still while the player can't act, and so do these.
	if _called_off or not _player.controls_enabled:
		return
	_age += delta
	var near: float = clampf(_age / warning, 0.0, 1.0)
	_ground.set_shader_parameter(&"ready", near)
	_ring.position.y = 0.17 + 0.03 * sin(_age * 60.0) * near * (1.0 if _age < warning else 0.0)
	_glow.light_energy = 1.8 * near * near
	_glow.light_color = Color("7dffc8").lerp(Color("ffa030"), near)
	if _age < warning:
		return
	var out: float = _age - warning
	_clip.advance(delta)
	_ground.set_shader_parameter(&"fade", 1.0 - smoothstep(0.1, 0.7, out))
	_glow.light_energy = 3.0 * (1.0 - smoothstep(0.0, 0.4, out))
	if not _done:
		_done = true
		_dust.thump(global_position, 0.8)
		erupted()
		if LockOn.flat_distance(_player.global_position, global_position) < REACH \
				and absf(_player.global_position.y - global_position.y) < 1.25:
			_fighter.receive_hit(HALVES, global_position, true)
	if out > GONE + 0.6:
		queue_free()


# Their brown is painted into them, darker than the turf: lifted, with the glow still on it.
static func _bark() -> StandardMaterial3D:
	var bark: StandardMaterial3D = StandardMaterial3D.new()
	bark.vertex_color_use_as_albedo = true
	bark.albedo_color = Color(2.2, 2.0, 2.0)
	bark.roughness = 0.95
	bark.emission_enabled = true
	bark.emission = Color("ffa030")
	bark.emission_energy_multiplier = 0.05
	return bark


## What they sound like coming up, given by the rig that sends them.
func erupted() -> void:
	if _burst.stream != null:
		_burst.play()


## Gives them a voice, heard from where they are: on their way, and there.
func speak(coming: AudioStream, burst: AudioStream) -> void:
	for voice: AudioStreamPlayer3D in [_voice, _burst]:
		voice.volume_db = -1.0
		voice.unit_size = 9.0
		if AudioServer.get_bus_index(&"SFX") >= 0:
			voice.bus = &"SFX"
		add_child(voice)
	_voice.stream = coming
	_burst.stream = burst
