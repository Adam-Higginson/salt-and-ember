extends Node3D
## The storm as Nell's house feels it (#834): lightning through the window, over
## the walls and in under the door, and the rain you can see through both. It
## answers the storm's own [Lightning], so any flash outside is a flash in here.
## A child of the cottage, in the cottage's own space.

const Recordings = preload("res://scripts/night/night_recordings.gd")
const Thunder = preload("res://scripts/night/night_thunder.gd")
const DoorstepRain = preload("res://scripts/night/doorstep_rain.gd")
const Bolt = preload("res://scripts/night/lightning_bolt.gd")
const Facade = preload("res://scripts/intro/nells_facade.gd")
const StormOutside = preload("res://scripts/night/storm_outside.gd")
const DOOR_LIGHT: Shader = preload("res://shaders/door_light.gdshader")
const WINDOW_RAIN: Shader = preload("res://shaders/window_rain.gdshader")
const COLD: Color = Color("cfe0ff")
const DOORWAY: Vector3 = Vector3(0.7, 0.0, -3.93)
const WINDOW: Vector3 = Vector3(-1.6, 1.5, -4.01)
const PANE: Vector2 = Vector2(1.2, 1.0)
## How bright the gap under the door is on an ordinary dark night, and in a flash.
const GAP_DARK: float = 0.17
const GAP_LIT: float = 1.7

## How bright the flash is now, 0 to 1.
var flash: float = 0.0
## Struck without being asked, now and then, while this is true.
var restless: bool = false
var _storm: IslandStorm
var _lightning: Lightning
var _threshold: float = 0.0
var _until_next: float = 9.0
var _through_window: SpotLight3D
var _through_door: SpotLight3D
var _over_all: OmniLight3D
var _over_garden: OmniLight3D
## What all of it sounds like from in here.
var outside: StormOutside = StormOutside.new()
var _bolt: Bolt = Bolt.new()
var _gap: ShaderMaterial
var _sheet: MeshInstance3D
var _slit: StandardMaterial3D
var _slit_piece: MeshInstance3D
var _glass: ShaderMaterial
var _spray: CPUParticles3D
var _rain: DoorstepRain
var _shuffling: Tween
# Where the front windows are on the island, and which way they look.
var _seen_from: Vector3
var _out: Vector3


func begin(world: Node3D, facade: Facade) -> void:
	_storm = world.get_node(^"IslandStorm") as IslandStorm
	_lightning = _storm.weather.get_node(^"Lightning") as Lightning
	_threshold = _lightning.min_intensity
	# Only when it is asked for: a flash is part of what is being told.
	_lightning.min_intensity = 1.0
	add_to_group(Lightning.LIT_GROUP)
	add_child(outside)
	_make_lights()
	_make_gap()
	_make_rain(facade)
	set_lightning(0.0)


## The player goes down under the floor, or comes back up. Spray from the open
## door would fall through the boards on them.
func go_under(under: bool, seconds: float = 2.5) -> void:
	outside.bury(under, seconds)
	_spray.visible = not under


## You are out in it now, and it can strike when it likes again.
func finish() -> void:
	_lightning.min_intensity = _threshold
	outside.reparent(_storm)
	outside.leave(9.0)
	queue_free()


func _make_lights() -> void:
	_through_window = _spot(WINDOW + Vector3(-0.5, 1.5, -2.6), Vector3(-0.9, 0.0, 0.2), 34.0, 11.0)
	_through_door = _spot(DOORWAY + Vector3(0.35, 2.7, -3.0), DOORWAY + Vector3(-0.2, 0.0, 3.0), 30.0, 11.0)
	_over_all = OmniLight3D.new()
	_over_all.light_color = COLD
	_over_all.omni_range = 9.0
	_over_all.omni_attenuation = 0.6
	_over_all.light_volumetric_fog_energy = 0.0
	add_child(_over_all)
	_over_all.position = Vector3(-0.6, 2.35, -3.0)


func _spot(from: Vector3, at: Vector3, angle: float, reach: float) -> SpotLight3D:
	var light: SpotLight3D = SpotLight3D.new()
	light.light_color = COLD
	light.spot_angle = angle
	light.spot_range = reach
	light.spot_attenuation = 0.4
	light.shadow_enabled = true
	light.shadow_bias = 0.03
	light.light_volumetric_fog_energy = 0.4
	add_child(light)
	light.look_at_from_position(to_global(from), to_global(at))
	return light


# A slit of storm under the door, and the light it throws over the boards.
func _make_gap() -> void:
	_slit = StandardMaterial3D.new()
	_slit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var plank: BoxMesh = BoxMesh.new()
	plank.size = Vector3(0.98, 0.014, 0.04)
	plank.material = _slit
	_slit_piece = MeshInstance3D.new()
	_slit_piece.mesh = plank
	_slit_piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_slit_piece)
	_slit_piece.position = DOORWAY + Vector3(0, 0.03, 0.03)
	_gap = ShaderMaterial.new()
	_gap.shader = DOOR_LIGHT
	_gap.set_shader_parameter(&"shuffle", 0.0)
	var floor_sheet: PlaneMesh = PlaneMesh.new()
	floor_sheet.size = Vector2(2.1, 3.1)
	floor_sheet.material = _gap
	_sheet = MeshInstance3D.new()
	_sheet.mesh = floor_sheet
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sheet)
	_sheet.position = DOORWAY + Vector3(0, 0.043, 1.6)


func _make_rain(facade: Facade) -> void:
	_bolt.top_level = true
	add_child(_bolt)
	var outside: Transform3D = facade.outdoor_window()
	_seen_from = outside.origin
	_out = -outside.basis.z
	_over_garden = OmniLight3D.new()
	_over_garden.light_color = COLD
	_over_garden.omni_range = 60.0
	_over_garden.omni_attenuation = 0.7
	_over_garden.light_volumetric_fog_energy = 0.0
	_over_garden.top_level = true
	add_child(_over_garden)
	_over_garden.global_position = facade.outdoors(to_global(Vector3(-6.0, 13.0, -22.0)))
	_rain = DoorstepRain.new()
	_rain.on = Node3D.new()
	add_child(_rain.on)
	_rain.top_level = true
	add_child(_rain)
	_rain.on.global_position = facade.outdoors(to_global(DOORWAY + Vector3(-1.0, 1.0, -6.0)))
	_glass = ShaderMaterial.new()
	_glass.shader = WINDOW_RAIN
	_glass.set_shader_parameter(&"pane", PANE)
	# Every window in the house, upstairs and down.
	for glass: Node in get_parent().find_children("*", "PortalWindow", true, false):
		var frame: PortalWindow = glass as PortalWindow
		if frame.name == &"DoorView":
			continue
		var wet: QuadMesh = QuadMesh.new()
		wet.size = frame.size
		wet.material = _glass
		var pane: MeshInstance3D = MeshInstance3D.new()
		pane.mesh = wet
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pane)
		pane.global_transform = frame.global_transform.translated_local(Vector3(0, 0, 0.02))
	_spray = CPUParticles3D.new()
	_spray.amount = 90
	_spray.lifetime = 0.55
	_spray.direction = Vector3(-0.25, -0.5, 1.0)
	_spray.spread = 9.0
	_spray.initial_velocity_min = 2.6
	_spray.initial_velocity_max = 4.4
	_spray.gravity = Vector3(0, -7.0, 0)
	_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_spray.emission_box_extents = Vector3(0.5, 0.95, 0.05)
	_spray.particle_flag_align_y = true
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	coat.albedo_color = Color(0.75, 0.85, 1.0, 0.5)
	_spray.mesh = RainEffect.streak_mesh(0.008, 0.11, coat)
	_spray.emitting = false
	add_child(_spray)
	_spray.position = DOORWAY + Vector3(0, 1.05, 0.02)


## The door is open (or shut again): rain blows in, and the light comes in
## through the whole doorway instead of under it.
func door(open: bool) -> void:
	_sheet.visible = not open
	_slit_piece.visible = not open
	_spray.emitting = open
	outside.open_up(open)


## Somebody is standing on the step. You only see where they stop the light.
func feet(there: bool) -> void:
	if _shuffling != null:
		_shuffling.kill()
		_shuffling = null
	_gap.set_shader_parameter(&"feet", 1.0 if there else 0.0)
	if there:
		_shuffling = create_tween().set_loops()
		_shuffling.tween_interval(2.0)
		_shuffling.tween_property(_gap, ^"shader_parameter/shuffle", 0.028, 0.16)
		_shuffling.tween_interval(1.5)
		_shuffling.tween_property(_gap, ^"shader_parameter/shuffle", -0.01, 0.2)


## Lightning now, and the thunder [param late] seconds after it.
func strike(late: float = 1.2, db: float = -8.0, near: bool = false) -> void:
	_until_next = randf_range(9.0, 17.0)
	var way: Vector3 = _out.rotated(Vector3.UP, randf_range(-0.55, 0.4))
	var foot: Vector3 = _seen_from + way * randf_range(300.0, 420.0)
	foot.y = 0.0
	_bolt.fall(foot, _seen_from)
	_storm.strike()
	await get_tree().create_timer(late, false).timeout
	var clap: AudioStreamPlayer = AudioStreamPlayer.new()
	clap.stream = Recordings.clip(Recordings.CRACK if near else Recordings.ROLL, Thunder.new(near))
	# Through the walls it is all weight and no edge, which wants more of it.
	clap.volume_db = db + lerpf(9.0, 4.0, outside.openness)
	clap.bus = StormOutside.BUS
	clap.pitch_scale = randf_range(0.84, 1.0)
	add_child(clap)
	clap.finished.connect(clap.queue_free)
	clap.play()


func _process(delta: float) -> void:
	# What blows in at the door falls through the floor, and it's dry down there.
	var eye: Camera3D = get_viewport().get_camera_3d()
	_spray.visible = eye == null or to_local(eye.global_position).y > -0.2
	if not restless:
		return
	_until_next -= delta
	if _until_next <= 0.0:
		strike(randf_range(0.9, 2.4), -11.0)


## How bright the flash is now: 0 dark, 1 the brightest moment.
func set_lightning(brightness: float) -> void:
	flash = clampf(brightness, 0.0, 1.0)
	var lit: bool = flash > 0.001
	_through_window.visible = lit
	_through_door.visible = lit and _spray.emitting
	_over_all.visible = lit
	_over_garden.visible = lit
	_bolt.shine(flash)
	_over_garden.light_energy = flash * 11.0
	_through_window.light_energy = flash * 26.0
	_through_door.light_energy = flash * 26.0
	_over_all.light_energy = flash * 1.5
	_gap.set_shader_parameter(&"brightness", lerpf(GAP_DARK, GAP_LIT, flash))
	_slit.albedo_color = COLD * lerpf(0.4, 5.0, flash)
	_glass.set_shader_parameter(&"brightness", lerpf(0.16, 1.1, flash))
