extends Node3D
## Nobody goes past Nell's on the storm night without going to Nell's (#876). Below the turn to
## her lane the fog is too thick to walk into, and wherever else you stray it closes the same way.
## Clem says so, and if you go on you come out of it where you went in.

## You have been put back, looking along [param way], which goes to Nell's.
signal turned_back(way: Vector3)

const Voice = preload("res://scripts/night/night_voice.gd")
const VEIL: Shader = preload("res://scripts/night/shrine_veil.gdshader")
## How far off the way home Clem says something, the fog starts to close, and how far it lets
## you get. It never takes you before there has been time to hear why.
const WARNS: float = 3.0
const CLOSES: float = 5.0
const SHUT: float = 10.0
const TIME_TO_HEAR: float = 1.9
## How much of your pace is left where it is thickest.
const WADING: float = 0.22
## Clem means the harbour stairs this near the bank, and anywhere else, just the wrong way.
const BY_THE_BANK: float = 13.0
## Below the way counts for this much more than beside it: the harbour stairs only go down.
const DOWNHILL: float = 2.5
## Where the fog lies thick, on the stairs down from the turn, and how big it is.
const BANK: Vector3 = Vector3(20.6, 9.6, 23.6)
const BANK_SIZE: Vector3 = Vector3(13.0, 11.0, 12.0)
const THICK: float = 2.6
const FOG: Color = Color("8a7fb8")

var _player: Player3D
var _voice: Voice
var _road: Curve3D
var _safe: Vector3
var _warned: bool = false
var _since: float = 0.0
var _been_told: bool = false
var _busy: bool = false
var _bank: FogVolume
var _veil: ColorRect = ColorRect.new()
var _pressure: float = 0.0


func setup(player: Player3D, voice: Voice) -> void:
	_player = player
	_voice = voice
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	layer.add_child(_veil)
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.color = Color(0.045, 0.062, 0.12, 0.0)
	var cover: ShaderMaterial = ShaderMaterial.new()
	cover.shader = VEIL
	cover.set_shader_parameter(&"glint", 0.02)
	_veil.material = cover
	_veil.hide()


## Keeps you to [param road] from now on.
func hold_to(road: Curve3D) -> void:
	if _road == road or road == null or road.point_count < 2:
		return
	_road = road
	_safe = _player.global_position
	if astray(road, _safe) > CLOSES:
		# Starting out in the wrong place is no place to be put back to.
		_safe = road.get_closest_point(_safe) + Vector3.UP * 0.3
	if _bank == null:
		_bank = FogVolume.new()
		_bank.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		_bank.size = BANK_SIZE
		var thick: FogMaterial = FogMaterial.new()
		thick.density = THICK
		thick.albedo = FOG
		thick.emission = FOG * 0.12
		thick.edge_fade = 0.2
		_bank.material = thick
		add_child(_bank)
		_bank.global_position = BANK


## You have been to Nell's: the way down is open.
func let_go() -> void:
	if _road == null:
		return
	_road = null
	_pressure = 0.0
	_player.wade_factor = 1.0
	_veil.hide()
	if _bank != null:
		var fade: Tween = create_tween()
		fade.tween_property(_bank.material, "density", 0.0, 3.0)
		fade.tween_callback(_bank.queue_free)
		_bank = null


## How far off [param road] somebody at [param spot] is, with below it counting for more.
static func astray(road: Curve3D, spot: Vector3) -> float:
	var nearest: Vector3 = road.get_closest_point(spot)
	return spot.distance_to(nearest) + maxf(0.0, nearest.y - spot.y - 0.5) * DOWNHILL


func _physics_process(delta: float) -> void:
	if _road == null or _busy or not _player.controls_enabled:
		return
	var off: float = astray(_road, _player.global_position)
	_pressure = move_toward(_pressure, smoothstep(CLOSES, SHUT, off), delta * 2.6)
	_veil.visible = _pressure > 0.0
	_veil.color.a = _pressure * 0.5
	_player.wade_factor = lerpf(1.0, WADING, _pressure)
	_since += delta
	if off < WARNS * 0.8 and _player.is_on_floor():
		_safe = _player.global_position
		_warned = false
	elif off > WARNS and not _warned:
		_warned = true
		_since = 0.0
		_say_why()
	if off >= SHUT and _since > TIME_TO_HEAR:
		_put_back()


func _say_why() -> void:
	if _player.global_position.distance_to(BANK) > BY_THE_BANK:
		_voice.cue(&"not_that_way", 3.0)
	elif _been_told:
		_voice.cue(&"too_thick_again", 2.6)
	else:
		_been_told = true
		_voice.cue(&"too_thick", 4.5)


func _put_back() -> void:
	_busy = true
	_player.wade_factor = 1.0
	_player.controls_enabled = false
	_player.reset_motion()
	var shut: Tween = create_tween()
	shut.tween_property(_veil, "color:a", 1.0, 0.45)
	await shut.finished
	_player.global_position = _safe
	_player.reset_motion()
	_player.reset_physics_interpolation()
	var on: float = minf(_road.get_closest_offset(_safe) + 3.0, _road.get_baked_length())
	var way: Vector3 = _road.sample_baked(on) - _safe
	way.y = 0.0
	if way.length() < 0.1:
		way = Vector3.LEFT
	_player.face_towards(_safe + way)
	_player.camera_rig.look_along(way)
	turned_back.emit(way.normalized())
	_pressure = 0.0
	await get_tree().create_timer(0.25, false).timeout
	var open: Tween = create_tween()
	open.tween_property(_veil, "color:a", 0.0, 0.7)
	await open.finished
	_veil.hide()
	_player.controls_enabled = true
	_busy = false
