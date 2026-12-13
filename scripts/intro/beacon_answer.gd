class_name BeaconAnswer
extends Node3D
## The beacon test is complete before the first impossible reply.
## Hold this camera through the fade out so there is no cut back to the boat.

enum Beat { CALL, WHITE, ECHOES, FLARE, SILENCE, DONE }

const SEND_AT: float = 0.6
const WHITE_AT: float = 3.7
const ECHO_AT: float = 6.1
const FLARE_AT: float = 11.2
const SILENT_AT: float = 13.4
const END_AT: float = 15.6
const LIGHT_COUNT: int = 27
const TRAIL_COUNT: int = 12

var beat: Beat = Beat.CALL
var elapsed: float = 0.0

var _lamp: BuoyLamp
var _hand: ChainHand
var _ship: Node3D
var _bed: SoundBed
var _flare_origin: Vector3
var _escaping: Array[FarShip] = []
var _view: Camera3D
var _song: AudioStreamPlayer
var _outgoing: MeshInstance3D
var _white: MeshInstance3D
var _answers: Array[MeshInstance3D] = []
var _trail: Array[MeshInstance3D] = []


## Set up a sightline past the lamp to the officer's actual mast.
func begin(lamp: BuoyLamp, hand: ChainHand, ship: Node3D, bed: SoundBed) -> void:
	_lamp = lamp
	_hand = hand
	_ship = ship
	_bed = bed
	_view = Camera3D.new()
	_view.fov = 44.0
	add_child(_view)
	var forward: Vector3 = _mast() - lamp.global_position
	forward.y = 0.0
	forward = forward.normalized()
	var right: Vector3 = forward.cross(Vector3.UP)
	_view.global_position = lamp.global_position - forward * 6.0 + right * 2.5 + Vector3.UP
	_view.look_at(_view.global_position + forward + Vector3.UP * 0.035)
	_view.make_current()
	_song = AudioStreamPlayer.new()
	_song.stream = Hum.recording()
	_song.volume_db = -10.0
	add_child(_song)
	Audio.stop_music(1.4)
	var texture: GradientTexture2D = _halo()
	_outgoing = _light(texture, Color(1.0, 0.63, 0.2))
	_white = _light(texture, Color.WHITE)
	for i: int in LIGHT_COUNT:
		var answer: MeshInstance3D = _light(texture, Color(0.56, 0.87, 1.0))
		# Start beyond Vale, then spread in both directions across the horizon.
		var side: float = -1.0 if i % 2 else 1.0
		var angle: float = side * (0.055 + 0.019 * i)
		var ray: Vector3 = forward.rotated(Vector3.UP, angle)
		var p: Vector3 = _view.global_position + ray * (410.0 + 53.0 * (i % 5))
		p.y = 5.0 + 1.8 * (i % 4)
		answer.global_position = p
		_answers.append(answer)
	for i: int in TRAIL_COUNT:
		_trail.append(_light(texture, Color(1.0, 0.16, 0.035)))


## Advance on the same physics clock as the tending. Return true after the quiet.
func advance(delta: float) -> bool:
	if beat == Beat.DONE:
		return true
	var previous: float = elapsed
	elapsed += delta
	if previous < SEND_AT and elapsed >= SEND_AT:
		_song.play()
	if previous < WHITE_AT and elapsed >= WHITE_AT:
		beat = Beat.WHITE
	if previous < ECHO_AT and elapsed >= ECHO_AT:
		beat = Beat.ECHOES
		_song.pitch_scale = 0.5
		_song.volume_db = -14.0
		_song.play()
	if previous < FLARE_AT and elapsed >= FLARE_AT:
		beat = Beat.FLARE
		_flare_origin = _mast()
		if _ship != null:
			for sibling: Node in _ship.get_parent().get_children():
				if sibling is FarShip:
					_escaping.append(sibling as FarShip)
	if elapsed > FLARE_AT:
		_scatter(elapsed - maxf(previous, FLARE_AT))
	if previous < SILENT_AT and elapsed >= SILENT_AT:
		beat = Beat.SILENCE
		_hand.stop_hum()
		_song.stop()
		if _bed != null:
			_bed.process_mode = Node.PROCESS_MODE_DISABLED
	if elapsed >= END_AT:
		beat = Beat.DONE
	_draw_signal()
	return beat == Beat.DONE


# The launches turn outwards, away from the blue lights, while their
# warning keeps climbing above the spot where Vale fired it.
func _scatter(delta: float) -> void:
	for vessel: FarShip in _escaping:
		var target: float = 95.0 if vessel.global_position.x > 0.0 else 265.0
		var bearing: float = rotate_toward(deg_to_rad(vessel.heading_degrees),
				deg_to_rad(target), deg_to_rad(25.0) * delta)
		vessel.heading_degrees = wrapf(rad_to_deg(bearing), 0.0, 360.0)
		vessel.speed = move_toward(vessel.speed, 6.5, 2.0 * delta)


func _mast() -> Vector3:
	if _ship == null:
		return ReturningFleet.ANCHORAGES[&"ShipRight"] + Vector3.UP * 24.0
	return _ship.global_position + Vector3.UP * 24.0


func _draw_signal() -> void:
	var send: float = _pulse(elapsed - SEND_AT)
	_outgoing.global_position = _lamp.global_position + _view.global_basis.z * 0.65
	_size(_outgoing, 3.8 * send)
	if _lamp.light != null:
		_lamp.light.light_energy = _lamp.light_energy * (_lamp.glow + send * 4.0)
	_white.global_position = _mast()
	var reply: float = smoothstep(WHITE_AT, WHITE_AT + 0.3, elapsed)
	reply *= 1.0 - smoothstep(WHITE_AT + 1.2, WHITE_AT + 1.65, elapsed)
	_size(_white, 15.0 * reply)
	for i: int in _answers.size():
		var answer: MeshInstance3D = _answers[i]
		var age: float = elapsed - ECHO_AT - sqrt(float(i)) * 0.53
		var glow: float = 0.0
		if age >= 0.0 and beat < Beat.SILENCE:
			glow = 0.35 + 0.65 * _pulse(age)
		_size(answer, (18.0 + 4.0 * (i % 3)) * glow)
	for i: int in _trail.size():
		var t: float = elapsed - FLARE_AT - 0.035 * i
		var flare: MeshInstance3D = _trail[i]
		if t < 0.0 or beat >= Beat.SILENCE:
			flare.visible = false
			continue
		var rise: float = 30.0 * t - 6.0 * t * t
		flare.global_position = _flare_origin + Vector3.UP * rise + _view.global_basis.x * t * 5.0
		_size(flare, 13.0 if i == 0 else 4.0 * (1.0 - float(i) / TRAIL_COUNT))


# The outgoing flash and every distant cluster share the lantern's A, C, B timing.
func _pulse(t: float) -> float:
	if t < 0.0:
		return 0.0
	var note: Vector2 = Hum.note_at(t)
	if note.x < 0:
		return 0.0
	var duration: float = Hum.LENGTHS[int(note.x)]
	return sin(PI * note.y / duration)


func _size(light: MeshInstance3D, diameter: float) -> void:
	light.visible = diameter > 0.01
	if light.visible:
		light.scale = Vector3.ONE * diameter


func _light(texture: Texture2D, colour: Color) -> MeshInstance3D:
	var lamp: MeshInstance3D = MeshInstance3D.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.disable_fog = true
	material.albedo_texture = texture
	material.albedo_color = colour
	lamp.mesh = QuadMesh.new()
	lamp.material_override = material
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.visible = false
	add_child(lamp)
	return lamp


func _halo() -> GradientTexture2D:
	var texture: GradientTexture2D = GradientTexture2D.new()
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.13, 0.28, 0.56, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0.48),
			Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	return texture
