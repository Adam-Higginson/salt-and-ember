extends Node
## Continuous stage in the clearing. Coordinates are relative to the stump.
## The seed carries one loose leaf from the first hop to its escape.

const CONTACT: float = 7.62
const END: float = 12.55
const CUES: Dictionary[float, StringName] = {
	0.32: &"flutter", 2.06: &"roots", 3.15: &"eyes", 4.82: &"roots",
	5.25: &"flutter", CONTACT - 0.17: &"blow", 9.52: &"draw",
}

var caption: Label = Label.new()
var time: float = 0.0
var _camera: Camera3D = Camera3D.new()
var _seed: Driftseed = Driftseed.new()
var _enemy: Stumpback
var _player: Player3D
var _twin: Crewmate
var _clem: CharacterModel
var _standing_height: float
var _hero: CharacterModel
var _knife: Node3D
var _fighter: Duellist
var _centre: Vector3
var _stone: Node3D
var _terrain: Terrain3D
var _key: OmniLight3D = OmniLight3D.new()
var _quiet: Array[Driftseed] = []
var _end_view: Transform3D
var _end_fov: float


func stage(enemy: Stumpback, player: Player3D, twin: Crewmate, clem: CharacterModel,
		wood: Node3D, terrain: Terrain3D) -> void:
	_enemy = enemy
	_player = player
	_twin = twin
	_clem = clem
	_standing_height = clem.position.y
	_hero = player.get_node(^"Model/Character") as CharacterModel
	_fighter = player.get_node(^"Duellist") as Duellist
	_knife = _fighter.knife
	_terrain = terrain
	_centre = enemy.global_position
	_stone = wood.get_node(^"ShrineStone") as Node3D
	for node: Node in wood.find_children("*", "Node3D", true, false):
		if node is Driftseed and (node as Driftseed).global_position.distance_to(_centre) < 10:
			var other: Driftseed = node as Driftseed
			_quiet.append(other)
			other.set_process(false)
			other.hide()
	add_child(_camera)
	_camera.near = 0.025
	_camera.make_current()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_seed.carries_leaf = true
	add_child(_seed)
	_seed.rotation.y = PI
	add_child(_key)
	_key.global_position = _centre + Vector3(1.4, 2.6, -1.8)
	_key.light_color = Color("ffdc9e")
	_key.light_energy = 1.16
	_key.omni_range = 6.0
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	layer.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	caption.position.y = get_viewport().get_visible_rect().size.y * 0.82
	caption.theme_type_variation = &"HudLabel"
	caption.add_theme_color_override(&"font_color", Color("fff2cf"))
	caption.add_theme_color_override(&"font_outline_color", Color("221b19db"))
	caption.add_theme_constant_override(&"outline_size", 6)
	caption.add_theme_font_size_override(&"font_size", 19)
	_twin.global_position = _floor(0.16, -1.02)
	_twin.hide()
	_player.hide()
	_twin.face_towards(_centre)
	_twin.reset_physics_interpolation()
	_stand(1.03, -2.24)
	opening(0.0)


func _stand(x: float, z: float) -> void:
	_player.global_position = _floor(x, z)
	_player.face_towards(_centre)
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_player.camera_rig.look_along(_centre - _player.global_position)
	_player.camera_rig.pitch = deg_to_rad(-16.0)


func _floor(x: float, z: float) -> Vector3:
	var spot: Vector3 = _centre + Vector3(x, 0, z)
	spot.y = GroundSnap.height_or_sea(_terrain, spot.x, spot.z)
	return spot


func words(line: String) -> void:
	caption.text = line
	var screen: Vector2 = get_viewport().get_visible_rect().size
	caption.size.x = screen.x * 0.92
	caption.position.x = screen.x * 0.04


func opening(delta: float) -> bool:
	time += delta
	var t: float = time
	for cue: float in CUES:
		if t >= cue and t - delta < cue:
			_enemy.rig.sound(CUES[cue])
	_twin.visible = t >= 6.28
	_player.visible = t >= 8.86
	var rise: float = smoothstep(4.92, 5.75, t)
	var wind: float = smoothstep(6.5, 7.38, t)
	var hit: float = smoothstep(7.4, 7.78, t)
	var settle: float = smoothstep(7.9, 9.1, t)
	# Local +Z is the direction Stumpback faces. Carry its weight into the swing.
	_enemy.rig.position.z = 0.23 * sin(smoothstep(7.4, 7.87, t) * PI)
	_enemy.rig.pose(t, wind * (1.0 - hit), hit * (1.0 - settle), 0, 0,
			1.0 - rise, smoothstep(3.16, 3.43, t))
	_carrier(t, rise)
	if t < 2.38:
		_shot(Vector3(0.44 - t * 0.12, 1.32, -1.32),
				Vector3(0.13, 1.13, -0.13), 33 - t)
	elif t < 4.9:
		_shot(Vector3(-0.14 + (t - 2.38) * 0.06, 0.74, -1.95),
				Vector3(0, 0.84, -0.2), 43 - (t - 2.38) * 1.5)
	elif t < 6.28:
		_shot(Vector3(1.48, 0.43, -2.68), Vector3(0, 0.8 + rise * 0.19, 0), 46)
	elif t < 7.29:
		_shot(Vector3(0.72, 1.19, -0.26), Vector3(0.16, 1.03, -1.18), 36)
		words("What on earth was—")
	elif t < 8.86:
		words("")
		var follow: float = smoothstep(CONTACT, 8.42, t)
		_shot(Vector3(2.47, 1.54, -0.88 - follow), Vector3(0, 0.88 - follow * 0.4,
				-0.56 - follow * 1.06), 46)
		if t >= CONTACT and t - delta < CONTACT:
			impact()
	elif t < 9.68:
		_shot(Vector3(2.06, 1.48, -0.9), Vector3(0, 0.78, -1.88), 46)
	elif t < 10.48:
		var blade: Vector3 = _knife.to_global(Vector3(0, 0, -0.55)) - _centre
		_shot(blade + Vector3(-0.86, 0.32, 0.18), blade, 39)
		if t - delta < 9.68:
			_blade_light()
	else:
		# Keep the twins in frame as the shot becomes the live camera.
		var blend: float = smoothstep(10.48, END, t)
		var play: Camera3D = _player.camera_rig.camera
		var end_eye: Vector3 = play.global_position - _centre
		var end_aim: Vector3 = end_eye - play.global_basis.z * 4.0
		_shot(Vector3(2.6, 1.72, -2.4).lerp(end_eye, blend),
				Vector3(0, 0.72, -1.46).lerp(end_aim, blend), lerpf(48.0, play.fov, blend))
	if t >= CONTACT:
		_fall(t - CONTACT)
	if t >= 8.86 and t < 9.58:
		var step: float = smoothstep(8.86, 9.58, t)
		_player.global_position = _floor(1.03 * (1.0 - step), -2.24 + 0.18 * step)
		_player.face_towards(_centre)
		_hero.shown_clip = &"Jog_Fwd"
		_hero.shown_at = fmod(t - 8.86, 0.6)
	elif t >= 9.58:
		_hero.shown_clip = &"Sword_Idle"
		_hero.shown_at = fmod(t - 9.58, 1.0)
		_fighter.show_knife(0.3)
		_player.camera_rig.look_along(_centre - _player.global_position)
	return t >= END


# A short travelling reflection along the blade, only in the insert.
func _blade_light() -> void:
	var gleam: OmniLight3D = OmniLight3D.new()
	gleam.light_color = Color("ffeabe")
	gleam.omni_range = 0.38
	gleam.light_energy = 0.0
	add_child(gleam)
	var from: Vector3 = _knife.to_global(Vector3(0, 0, -0.36)) + Vector3(-0.13, 0.08, 0)
	var tip: Vector3 = _knife.to_global(Vector3(0, 0, -1.15)) + Vector3(-0.13, 0.08, 0)
	gleam.global_position = from
	var tween: Tween = gleam.create_tween()
	tween.tween_property(gleam, "global_position", tip, 0.54)
	tween.parallel().tween_property(gleam, "light_energy", 0.16, 0.17)
	tween.parallel().tween_property(gleam, "light_energy", 0.0, 0.37).set_delay(0.17) \
			.from(0.16)
	tween.tween_callback(gleam.queue_free)


func _fall(seconds: float) -> void:
	var out: float = 1.0 - pow(1.0 - clampf(seconds / 0.77, 0, 1), 2)
	_twin.global_position = _floor(0.16 - 1.23 * out, -1.02 - 1.73 * out)
	# The downhill shoulder needs a little clearance on this bank.
	_clem.position.y = _standing_height + 0.085 * smoothstep(0.42, 0.64, seconds)
	_clem.shown_clip = &"LayToIdle"
	_clem.shown_at = 1.5 * (1.0 - smoothstep(0.0, 0.64, seconds)) \
			+ 0.44 * smoothstep(0.86, 1.65, seconds)


func _carrier(t: float, rise: float) -> void:
	var flutter: float = smoothstep(4.9, 5.3, t)
	var hop: float = sin(smoothstep(0.14, 0.83, t) * PI)
	var start: float = smoothstep(0.14, 0.83, t)
	var fly: float = smoothstep(5.15, 6.4, t)
	var shield: float = smoothstep(3.68, 4.36, t)
	_seed.global_position = _centre + Vector3(0.32 * (1.0 - start) - fly * 2.3,
			0.91 + 0.1 * hop + rise * 0.37 + 0.51 * sin(fly * PI) - fly,
			-0.13 - fly * 0.5)
	_seed.rotation.y = PI + 0.55 * (1.0 - start) + fly * 1.5
	_seed.shelter_behind_leaf(t, smoothstep(0.85, 1.51, t), shield, flutter + hop)
	_seed.visible = t < 6.35


func impact() -> void:
	for i: int in 12:
		var chip: MeshInstance3D = MeshInstance3D.new()
		chip.mesh = Driftseed.LEAF
		add_child(chip)
		chip.global_position = _enemy.global_position + _enemy.global_basis.z * 0.71
		if _enemy.phase == Stumpback.Phase.SLEEP:
			chip.global_position = _twin.global_position + Vector3.UP * 0.78
		var angle: float = 2.4 * i
		var drift: Vector3 = Vector3(sin(angle), 0, cos(angle)) * (0.5 + i * 0.074)
		chip.scale = Vector3.ONE * 0.24
		var tween: Tween = chip.create_tween()
		tween.tween_property(chip, "position", chip.position + drift * 0.4
				+ Vector3.UP * (0.31 + i * 0.059), 0.24).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(chip, "rotation", Vector3(angle, 3, angle), 0.78)
		tween.parallel().tween_property(chip, "scale", Vector3.ZERO, 0.47).set_delay(0.31)
		tween.parallel().tween_property(chip, "global_position",
				chip.global_position + drift, 0.54).set_delay(0.24).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_IN)
		tween.tween_callback(chip.queue_free)


func hand_over() -> void:
	_twin.show()
	_player.show()
	caption.position.y = 40.0
	_seed.hide()
	_hero.shown_clip = &""
	_enemy.rig.position = Vector3.ZERO
	_fall(2.0)
	_stand(0, -2.06)
	words("")


func begin_afterwards() -> void:
	time = 0.0
	caption.position.y = get_viewport().get_visible_rect().size.y * 0.82
	_end_view = _player.camera_rig.camera.global_transform
	_end_fov = _player.camera_rig.camera.fov
	_camera.make_current()
	_enemy.rig.sound(&"mist")
	for i: int in 9:
		var wisp: MeshInstance3D = MeshInstance3D.new()
		var cloud: QuadMesh = QuadMesh.new()
		cloud.size = Vector2.ONE * (1.3 + 0.24 * (i % 4))
		wisp.mesh = cloud
		var veil: ShaderMaterial = ShaderMaterial.new()
		veil.shader = preload("res://scripts/intro/briar_mist.gdshader")
		wisp.material_override = veil
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wisp)
		wisp.global_position = _enemy.global_position + Vector3.UP * 0.45
		var drift: Vector3 = Vector3(sin(2.4 * i), 0.48 + 0.17 * i, cos(2.4 * i))
		var tween: Tween = wisp.create_tween()
		tween.tween_interval(0.042 * i)
		tween.tween_property(wisp, "position", wisp.position + drift, 1.9)
		tween.parallel().tween_method(func(age: float) -> void:
			veil.set_shader_parameter(&"age", age), 0.0, 1.0, 1.9)
		tween.tween_callback(wisp.queue_free)
	impact()
	words("")


func afterwards(delta: float) -> bool:
	time += delta
	var t: float = time
	var fade: float = smoothstep(0.2, 1.8, t)
	_enemy.rig.pose(t, 0, 0.86, 0, 0, fade, 1.0 - fade)
	_enemy.rig.position.y = -fade * 1.3
	_enemy.visible = fade < 1.0
	if t < 2.0:
		_camera.global_transform = _end_view
		_camera.fov = _end_fov - t * 5
	elif t < 9.3:
		_clem.position.y = _standing_height + 0.085 * (1.0 - smoothstep(2.0, 2.85, t))
		if t < 3.5:
			_clem.shown_at = minf(1.52, 0.44 + (t - 2) * 0.72)
		elif not _clem.shown_clip.is_empty():
			_clem.shown_clip = &""
			_clem.direct(&"Idle", &"loop")
		_player.face_towards(_twin.global_position)
		_twin.face_towards(_player.global_position if t < 8.51 else _stone.global_position)
		var mid: Vector3 = (_twin.global_position + _player.global_position) * 0.5 - _centre
		var line: Vector3 = _player.global_position - _twin.global_position
		var right: Vector3 = line.cross(Vector3.UP).normalized()
		var side: Vector3 = right if right.z >= 0.0 else -right
		_shot(mid + side * maxf(3.1, line.length()) + Vector3.UP * 1.52,
				mid + Vector3.UP * 0.88, 42)
		if t < 4.65:
			words("Clem    Where did you learn to do that?")
		elif t < 6.0:
			words("I didn’t.")
		elif t < 7.7:
			words("Clem    That was fog-touched.")
		else:
			words("Here? The beacon’s still burning.")
	else:
		_twin.face_towards(_stone.global_position)
		_player.face_towards(_stone.global_position)
		var stone: Vector3 = _stone.global_position - _centre
		_key.global_position = _stone.global_position + Vector3(-2.1, 2.6, -1.3)
		_shot(stone + Vector3(-5.8 + (t - 9.3) * 0.29, 1.52, -2.1),
				stone + Vector3.UP * 0.85, 36)
		words("Clem    Those marks… I’ve never seen them before.")
	return t >= 12.7


func clear() -> void:
	_twin.show()
	_player.show()
	_hero.shown_clip = &""
	_clem.shown_clip = &""
	_clem.position.y = _standing_height
	_clem.release_pose()
	for other: Driftseed in _quiet:
		other.set_process(true)


func _shot(eye: Vector3, target: Vector3, lens: float) -> void:
	_camera.global_position = _centre + eye
	_camera.look_at(_centre + target)
	_camera.fov = lens
