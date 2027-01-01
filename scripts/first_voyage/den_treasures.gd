extends "res://scripts/first_voyage/bay_joinery.gd"
## Decorations derive entirely from saved finds and completed outings.
const Joinery = preload("res://scripts/first_voyage/bay_joinery.gd")
const Art = preload("res://scripts/first_voyage/bay_carving.gd")
const Shadows = preload("res://scripts/first_voyage/home_shelf/shadow_art.gd")
const Nest = preload("res://scripts/first_voyage/crows_nest.gd")
const Pier = preload("res://scripts/first_voyage/sun_deck.gd")
const PORT := Vector3(-1.34, 1.38, -1.38)
# One half stays at the window. The other catches the wind outside.
const HALF := Vector3(-0.71, 1.38, -1.29)
const CHIME := Vector3(3.59, 2.13, 1.55)
const LAMP := Vector3(1.76, 1.4, -1.34)
const BEARING := Nest.DECK + Vector3(0.92, 1.05, 2.08)
const STATIONS: Array[Vector3] = [CHIME + Vector3.DOWN * 0.51, PORT, BEARING, LAMP]
const FOX := "res://assets/third_party/tripo/bay_foxglove/model.glb"
const LACE := "res://assets/third_party/tripo/bay_cow_parsley/model.glb"
const DRAWERS := "res://assets/third_party/tripo/nells_drawers/nells_drawers_light.fbx"
const PILLOW := "res://assets/third_party/tripo/window_cushion/window_cushion.fbx"

var observer: Node3D
var chime := Joinery.new()
var dials := Joinery.new()
var pearl := Joinery.new()
var _pane: MeshInstance3D
var _sun: MeshInstance3D
var _glass: StandardMaterial3D
var _shard: StandardMaterial3D
var _ripple: MeshInstance3D
var _tie: MeshInstance3D
var _deck: Pier
var _flowers: Joinery
var _seat: Joinery
var _chest: Joinery
var _age: float = 0.0
var _shells := AudioStreamPlayer3D.new()
var _quiet: float = 0.0


func build() -> void:
	name = "OurPlace"
	add_child(chime)
	chime.position = CHIME
	chime.add_child(_shells)
	_shells.stream = preload("res://assets/audio/combat/tink.tres")
	_shells.volume_db = -24.0
	_shells.unit_size = 1.5
	_shells.max_distance = 8.0
	chime.rod(Vector3(-0.97, 0.32, -0.15), Vector3(0.14, 0.32, 0), 0.051, oak)
	for x: float in [-0.27, 0.27]:
		chime.rod(Vector3(0, 0.32, 0), Vector3(x, 0, 0), 0.018, ROPE)
	chime.light_at(Vector3(0.1, -0.08, 0.62), 0.36, 1.2)
	_tie = rod(HALF, HALF + Vector3.UP * 0.76, 0.011, ROPE)
	chime.rod(Vector3.LEFT * 0.38, Vector3.RIGHT * 0.38, 0.033, oak)
	for i: int in range(-2, 3):
		var tip := Vector3(i * 0.165, -0.45 + absf(i) * 0.096, 0)
		chime.rod(Vector3(tip.x, 0, 0), tip, 0.006, ROPE)
		Rail.bind(chime, Vector3(tip.x, 0, 0), Vector3.RIGHT, 0.037, 0.008, 3)
		var shell: Node3D = Art.place(chime, Art.SHELL)
		shell.position = tip
		shell.rotation = Vector3(1.25, i * 0.2, 0)
		shell.scale = Vector3.ONE * (0.68 if i == 0 else 0.47)
	add_child(dials)
	dials.position = BEARING
	dials.rod(Vector3.DOWN * 1.1, Vector3.DOWN * 0.04, 0.13, oak)
	dials.rod(Vector3.DOWN * 0.05, Vector3.ZERO, 0.24, bark)
	Rail.bind(dials, Vector3.DOWN * 0.18, Vector3.UP, 0.138, 0.023, 4)
	add_child(pearl)
	pearl.position = LAMP
	pearl.light_at(Vector3(0, 0.16, 0.15), 1.75, 2.5).light_color = Color("46fcff")
	var water := StandardMaterial3D.new()
	water.albedo_texture = Shadows.ripples(Color("4cffff"), 42)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	water.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var wall := QuadMesh.new()
	wall.size = Vector2(1.37, 0.84)
	_ripple = pearl.piece(Vector3(-0.16, 0.11, -0.045), wall, water)
	_ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_window()
	decorate(0)


func _window() -> void:
	# The same broken colours in the glass and lying across the planks.
	var cells := FastNoiseLite.new()
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.fractal_type = FastNoiseLite.FRACTAL_NONE
	cells.frequency = 6.8
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var pane: ImageTexture = Shadows._paint(func(p: Vector2) -> Color:
		if p.length() > 1:
			return Color.TRANSPARENT
		var seam: float = cells.get_noise_2dv(p) + 1.0
		var wave: float = p.y + 0.045 * sin(14 * p.x)
		var sail: float = minf(p.y + 0.8 - absf(p.x) * 2.05, 0.16 - p.y)
		sail = minf(sail, absf(p.x) - 0.036)
		var hull: float = minf(minf(p.y - 0.23, 0.45 - p.y), 0.79 - p.y * 0.78 - absf(p.x))
		var boat: float = maxf(sail, hull)
		if boat >= -0.036:
			return Color("fff0a6") if boat > 0 else Color("854321")
		if seam < 0.055 or absf(wave - 0.5) < 0.02:
			return Color("866333")
		var base := Color("13829b") if wave > 0.5 else Color("4ecac1")
		return base.lerp(Color("fff59f"), clampf(seam * 0.65 - p.y * 0.35, 0, 1)))
	_glass = _lit(pane)
	var shard: ImageTexture = Shadows._paint(func(p: Vector2) -> Color:
		if p.length() > 1.0 or p.x > -0.07 or p.y < 0.08:
			return Color.TRANSPARENT
		return Color("55c9c6") if p.x + p.y > -0.37 else Color("ffe599"))
	_shard = _lit(shard)
	var pane_shape := QuadMesh.new()
	pane_shape.size = Vector2.ONE * 0.84
	_pane = piece(PORT, pane_shape, _shard)
	_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var floor_shape := PlaneMesh.new()
	floor_shape.size = Vector2(1.35, 2.05)
	_sun = piece(Vector3(-1.18, 0.06, 0.68), floor_shape, _shard)
	_sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _lit(tex: Texture2D) -> StandardMaterial3D:
	var glass := StandardMaterial3D.new()
	glass.albedo_texture = tex
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.emission_enabled = true
	glass.emission_texture = tex
	glass.emission = Color.WHITE
	glass.emission_energy_multiplier = 0.6
	return glass


func decorate(installed: int) -> void:
	chime.visible = (installed & 1) != 0
	_tie.visible = chime.visible
	var light: StandardMaterial3D = _glass if installed & 2 else _shard
	_pane.material_override = light
	var pool: StandardMaterial3D = light.duplicate() as StandardMaterial3D
	pool.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pool.albedo_color.a = 0.56
	_sun.material_override = pool
	dials.visible = (installed & 4) != 0
	pearl.visible = (installed & 8) != 0


func _process(delta: float) -> void:
	_age += delta
	var sway: float = 0.055 * sin(_age * 2.3) + 0.022 * sin(_age * 3.7)
	# Only the stronger reversals bring the hanging shells together.
	_quiet = maxf(0.0, _quiet - delta)
	if chime.visible and _quiet <= 0.0 and absf(sway) > 0.066 and absf(sway) < absf(
			chime.rotation.z) and is_instance_valid(observer) and observer.global_position.distance_to(
			chime.global_position) < _shells.max_distance:
		_shells.pitch_scale = 1.56 + 0.16 * sin(_age)
		_shells.play()
		_quiet = 5.0
	chime.rotation.z = sway
	_ripple.rotation.z = sin(_age * 0.7) * 0.18
	_ripple.position.x = -0.16 + sin(_age) * 0.09
	_sun.rotation.y = -0.15 + sin(_age * 0.25) * 0.018


func progress(flower: bool, planks: bool, sail: bool, net: bool, bought: bool) -> void:
	if flower and not _flowers:
		_flowers = Joinery.new()
		add_child(_flowers)
		_flowers.position = Vector3(0.82, 0.465, 2.32)
		_flowers.light_at(Vector3(0, 0.64, 0.81), 0.55, 1.96).light_color = Color("fff0c8")
		_flowers.box(Vector3.ZERO, Vector3(1.67, 0.27, 0.34), stain("218883"))
		for y: float in [-0.13, 0.13]:
			_flowers.box(Vector3.UP * y, Vector3(1.72, 0.043, 0.37), oak)
		for x: float in [-0.67, 0.67]:
			var loop: MeshInstance3D = _flowers.ring(Vector3(x, -0.01, -0.04), 0.235, 0.025, ROPE)
			loop.rotation.z = PI * 0.5
			loop.scale.x = 0.84
			Rail.bind(_flowers, Vector3(x, 0.16, -0.21), Vector3.RIGHT, 0.086, 0.016, 3)
		for i: int in range(-3, 4):
			var height: float = 0.57 if i % 2 == 0 else 0.40
			_flowers.art(FOX if i % 2 == 0 else LACE, Vector3(i * 0.229, 0.1, 0),
					Vector3(0.4, height, 0.35), i * 1.68)
	if _flowers:
		_flowers.visible = flower
	if planks and not _seat:
		_seat = Joinery.new()
		add_child(_seat)
		_seat.art(Nest.BENCH, Vector3(-2.53, 0, 0.49), Vector3(1.66, 0.79, 0.62), PI / 2)
	if _seat:
		_seat.visible = planks
	if sail and not _deck:
		_deck = Pier.new()
		add_child(_deck)
		_deck.build(observer)
	if _deck:
		_deck.present(sail, net)
	if bought and not _chest:
		_chest = Joinery.new()
		add_child(_chest)
		_chest.art(DRAWERS, Vector3(1.87, 0.02, -1.02), Vector3(1.22, 0.6, 0.58),
				0, Color("79cfc8"))
		_chest.art(PILLOW, Vector3(1.87, 0.61, -1.02), Vector3(1.13, 0.15, 0.51), 0)
	if _chest:
		_chest.visible = bought


func at_workbench(feet: Vector3) -> bool:
	return _deck != null and _deck.visible and _deck.to_local(feet).distance_to(
			Vector3(5.7, -Pier.DROP, -1.21)) < 1.6


func at_hammock(feet: Vector3) -> bool:
	return _deck != null and _deck.at_hammock(feet)
