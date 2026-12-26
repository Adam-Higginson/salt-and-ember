class_name NightCrossing
extends Node3D
## From Nell's step to the Hollow's own place and back (#876). The storm is put away while
## you're gone, and it's all behind the fog that closes over the lens: you never see
## yourself moved.

## The mask has fallen.
signal won
## Back on the step, with the fog still over the lens.
signal landed
## You can move again.
signal returned

const Hollow = preload("res://hollow/hollow.gd")
const PLACE: PackedScene = preload("res://hollow/drowned.tscn")
const FOE: PackedScene = preload("res://hollow/drowned_foe.tscn")
const VEIL: Shader = preload("res://shaders/fog_veil.gdshader")
const STIR: AudioStream = preload("res://assets/audio/grave/stir.ogg")
## Straight up from where you stood, far over the rooms that are also kept in the sky.
const HEIGHT: float = 600.0
## How open the veil is when none of it shows.
const CLEAR: float = 3.4
## How fast the fog shuts as it reaches you.
const SLAM: float = 0.12
## From the mask falling to the door opening: the face below has gone by then.
const AFTERMATH: float = 6.4
## How long the fog stays shut when you are beaten, and how long it takes to open again.
const BEATEN: float = 0.45
const BACK_UP: float = 0.9
## The view as the fog first opens: from over your shoulder, all of the place and what is in it.
const WIDE: Vector3 = Vector3(1.6, 4.4, 6.2)
const WIDE_SECONDS: float = 2.6
## Where you stand as Nell's door opens, clear of the lamps.
const FACING_HOME: Vector3 = Vector3(0.0, 0.05, -2.5)

var place: DrownedPlace
var foe: Hollow
var reckoning: Reckoning
## Whether you are there, or on the way.
var away: bool = false
var coach: FightCoach = FightCoach.new()

var _player: Player3D
var _world: Node3D
var _storm: IslandStorm
# The island while you're away from it, and how each part of it was.
var _aside: Array[Node3D] = []
var _was_shown: Array[bool] = []
var _was_mode: Array[Node.ProcessMode] = []
var _hud: CanvasLayer
var _rain_was: float = 0.0
var _fog_was: float = 0.0
var _hushed: bool = false
var _dark_lights: Array[DirectionalLight3D] = []
var _veil: ColorRect = ColorRect.new()
var _paint: ShaderMaterial = ShaderMaterial.new()
var _drawing: Tween
var _eye: Camera3D
# Whether the pan has turned a blow yet.
var _turned: bool = false
var _gathering: bool = false
var _open: bool = false


func setup(world: Node3D, player: Player3D) -> void:
	_player = player
	_world = world
	_storm = world.get_node_or_null(^"IslandStorm") as IslandStorm
	var home: HomeWaters = world as HomeWaters
	if home != null:
		_hud = home.walk.hud
	if _veil.is_inside_tree():
		return
	var lens: CanvasLayer = CanvasLayer.new()
	# Over the hearts, the coins and the toolbar, under a menu.
	lens.layer = 90
	add_child(lens)
	_paint.shader = VEIL
	_veil.material = _paint
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	lens.add_child(_veil)
	add_child(coach)
	(_player.get_node(^"Duellist") as Duellist).parried.connect(func() -> void:
		if away:
			_turned = true)
	_draw_veil(CLEAR)


## Makes the place ready, out of sight, while you are still on your way to the door: it takes a
## moment, and there should be none when it looks at you.
func prepare(over: Vector3) -> void:
	if is_instance_valid(place):
		return
	place = PLACE.instantiate() as DrownedPlace
	add_child(place)
	place.global_position = Vector3(over.x, over.y + HEIGHT, over.z)
	place.hide()


## Takes the hearts and the toolbar off the picture.
func clear_the_view() -> void:
	if _hud != null:
		_hud.hide()


## Every sound of the storm stops, and the rain with it.
func hush() -> void:
	if _hushed:
		return
	_hushed = true
	_mute(true)
	if _storm != null:
		_rain_was = _storm.rain
		_fog_was = _storm.fog
		_storm.ease_dial(&"rain", 0.0, 0.3)


## It never came to that: the storm goes on as it was.
func give_up() -> void:
	if away or not _hushed:
		return
	if _storm != null:
		_storm.ease_dial(&"rain", _rain_was, 1.2)
	if _hud != null:
		_hud.show()
	_mute(false)
	_hushed = false


## The fog slams shut, and opens on the other place. The player must already be held.
func go() -> void:
	away = true
	hush()
	var stir: AudioStreamPlayer = AudioStreamPlayer.new()
	stir.stream = STIR
	stir.pitch_scale = 0.5
	add_child(stir)
	stir.finished.connect(stir.queue_free)
	await _veil_to(0.0, SLAM, 0.0)
	# Nothing at all, for as long as it takes to wonder.
	await get_tree().create_timer(0.7, false).timeout
	stir.play()
	_put_the_storm_away()
	place.show()
	foe = FOE.instantiate() as Hollow
	reckoning = Reckoning.new()
	add_child(foe)
	add_child(reckoning)
	foe.set_physics_process(false)
	foe.global_position = place.to_global(reckoning.foe_start)
	foe.reset_physics_interpolation()
	var toward: Vector3 = foe.global_position
	_stand(place.to_global(reckoning.player_start), toward)
	# A little to one side, or you would hide it.
	_player.camera_rig.look_along((toward - _player.global_position).rotated(Vector3.UP, 0.17))
	_player.camera_rig.camera.make_current()
	place.enter(_player, foe)
	_look_from_above(toward)
	# What hasn't been drawn before is made ready behind the fog.
	await get_tree().create_timer(0.9, false).timeout
	_veil_to(CLEAR, 2.4, 0.5)
	await get_tree().create_timer(0.9, false).timeout
	await _come_down()
	if _hud != null:
		_hud.show()
	reckoning.won.connect(_on_won)
	reckoning.fell.connect(_on_fell)
	reckoning.begin(_player, foe, place)
	foe.set_physics_process(true)
	_player.controls_enabled = true
	# There is nothing else here to look at.
	(_player.get_node(^"LockOn") as LockOn).focus(foe)


func _look_from_above(toward: Vector3) -> void:
	var way: Vector3 = Duellist.flat_direction(_player.global_position, toward)
	_eye = Camera3D.new()
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_eye.environment = place.air
	add_child(_eye)
	_eye.fov = 52.0
	_eye.global_position = _player.global_position + way.cross(Vector3.UP) * WIDE.x \
			+ Vector3.UP * WIDE.y - way * WIDE.z
	_eye.look_at(_player.global_position.lerp(toward, 0.45))
	_eye.make_current()


# Down to where you see from, which must not jump as it takes over.
func _come_down() -> void:
	var own: Camera3D = _player.camera_rig.camera
	var from: Transform3D = _eye.global_transform
	var lens: float = _eye.fov
	var down: Tween = create_tween()
	down.tween_method(func(share: float) -> void:
		_eye.global_transform = from.interpolate_with(own.global_transform, share)
		_eye.fov = lerpf(lens, own.fov, share), 0.0, 1.0, WIDE_SECONDS) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await down.finished
	own.make_current()
	_eye.queue_free()


# Everything has already been put back by the time the fog opens again.
func _on_fell() -> void:
	coach.start_over()
	_draw_veil(0.0)
	var under: AudioStreamPlayer = AudioStreamPlayer.new()
	under.stream = STIR
	under.pitch_scale = 0.8
	add_child(under)
	under.finished.connect(under.queue_free)
	under.play()
	if _drawing != null:
		_drawing.kill()
	_drawing = create_tween()
	_drawing.tween_interval(BEATEN)
	_drawing.tween_method(_draw_veil, 0.0, CLEAR, BACK_UP).set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_IN)


# The lantern says what to do as a blow gathers, until you have turned one with the pan. Its button
# stays in the corner as long, but for a blow the pan won't stop, which asks for a dodge.
func _guide() -> void:
	var fighting: bool = is_instance_valid(foe) and foe.present and not foe.is_dead() \
			and _player.controls_enabled
	var has_pan: bool = (_player.get_node(^"Duellist") as Duellist).has_pan()
	var gathering: bool = fighting and foe.cycle.state == CrabCycle.State.WINDUP
	if gathering and not _gathering:
		if has_pan and not foe.move.can_parry:
			coach.tell(&"hollow_jump")
		elif has_pan and not _turned:
			coach.tell(&"hollow_pan")
	_gathering = gathering
	var open: bool = fighting and foe.cycle.is_open()
	if open and not _open:
		coach.tell(&"hollow_open")
	_open = open
	var prompts: Dictionary[StringName, String] = {}
	if fighting and has_pan and not _turned:
		prompts[&"parry"] = "Pan up"
	if gathering and has_pan and not foe.move.can_parry:
		prompts = {&"interact": "Dodge"}
	(_player.get_node(^"InteractionDetector") as InteractionDetector3D).duel_prompts = prompts


func _process(_delta: float) -> void:
	if away:
		_guide()
	if is_instance_valid(foe) and is_instance_valid(_player) and not foe.is_dead():
		# Everything waits while a menu or a line has the player.
		if is_instance_valid(reckoning) and reckoning.is_physics_processing():
			foe.set_physics_process(_player.controls_enabled)


func _on_won() -> void:
	coach.start_over()
	won.emit()
	await get_tree().create_timer(AFTERMATH, false).timeout
	await _go_home()


# Nell's door opens at last, and the light comes out and takes the picture.
func _go_home() -> void:
	_player.reset_motion()
	_player.controls_enabled = false
	await _veil_to(0.0, 0.5, 0.0)
	if _hud != null:
		_hud.hide()
	var door: Vector3 = place.to_global(DrownedPlace.DOOR)
	_stand(place.to_global(FACING_HOME), door)
	var way: Vector3 = Duellist.flat_direction(_player.global_position, door)
	var side: Vector3 = way.cross(Vector3.UP)
	var stood: Vector3 = _player.global_position
	_eye = Camera3D.new()
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_eye.environment = place.air
	add_child(_eye)
	_eye.fov = 36.0
	_eye.global_position = stood - way * 2.9 + side * 0.8 + Vector3.UP * 1.7
	_eye.look_at(door + Vector3.UP * 1.15)
	_eye.make_current()
	_veil_to(CLEAR, 1.0, 0.0)
	await get_tree().create_timer(1.1, false).timeout
	place.open_the_door(2.2)
	var nearer: Tween = create_tween()
	nearer.tween_property(_eye, "global_position", stood - way * 0.9 + side * 0.72 + Vector3.UP * 1.6,
			4.6).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(2.5, false).timeout
	await _veil_to(0.0, 1.7, 1.0, _eye.unproject_position(door + Vector3.UP * 1.1))
	place.leave()
	_eye.queue_free()
	place.queue_free()
	reckoning.queue_free()
	if is_instance_valid(foe):
		foe.queue_free()
	_bring_the_storm_back()
	_player.camera_rig.camera.make_current()
	landed.emit()
	_warm_the_step()
	await get_tree().create_timer(0.9, false).timeout
	if _hud != null:
		_hud.show()
	_veil_to(CLEAR, 2.4, 0.8)
	await get_tree().create_timer(1.1, false).timeout
	away = false
	_player.controls_enabled = true
	returned.emit()


# Some of the kitchen's light comes back out with you, for a moment.
func _warm_the_step() -> void:
	var spill: OmniLight3D = OmniLight3D.new()
	spill.light_color = DrownedPlace.FLAME
	spill.light_energy = 3.5
	spill.omni_range = 6.0
	add_child(spill)
	spill.global_position = _player.global_position - _player.facing * 1.1 + Vector3.UP * 1.3
	var fade: Tween = create_tween()
	fade.tween_interval(2.2)
	fade.tween_property(spill, "light_energy", 0.0, 2.6)
	fade.tween_callback(spill.queue_free)


func _stand(at: Vector3, facing: Vector3) -> void:
	_player.global_position = at
	_player.reset_motion()
	_player.reset_physics_interpolation()
	_player.face_towards(facing)


func _put_the_storm_away() -> void:
	if _storm != null:
		_storm.ease_dial(&"rain", 0.0)
		_storm.ease_dial(&"fog", 0.0)
	for light: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var moon: DirectionalLight3D = light as DirectionalLight3D
		if moon.visible:
			_dark_lights.append(moon)
			moon.hide()
	_set_the_island_aside()


# Far below, none of it can be seen or heard, and left drawing and thinking it takes about half
# of every frame (#1059). Everything with a place in the world stops; you, this and the storm's
# dials don't, nor what has no place: the story, the hearts and the saves.
func _set_the_island_aside() -> void:
	for part: Node in _world.get_children():
		var spot: Node3D = part as Node3D
		if spot == null or spot == _storm or spot == _player \
				or spot.is_ancestor_of(_player) or spot.is_ancestor_of(self):
			continue
		_aside.append(spot)
		_was_shown.append(spot.visible)
		_was_mode.append(spot.process_mode)
		spot.visible = false
		spot.process_mode = Node.PROCESS_MODE_DISABLED


func _bring_the_island_back() -> void:
	for i: int in _aside.size():
		if is_instance_valid(_aside[i]):
			_aside[i].visible = _was_shown[i]
			_aside[i].process_mode = _was_mode[i]
	_aside.clear()
	_was_shown.clear()
	_was_mode.clear()


func _bring_the_storm_back() -> void:
	# Before the moons, which were put out first.
	_bring_the_island_back()
	for moon: DirectionalLight3D in _dark_lights:
		if is_instance_valid(moon):
			moon.show()
	_dark_lights.clear()
	if _storm != null:
		_storm.ease_dial(&"fog", _fog_was)
		_storm.ease_dial(&"rain", _rain_was, 1.2)
	_mute(false)
	_hushed = false


# The bus outlives the night: it is never left silent.
func _exit_tree() -> void:
	if _hushed:
		_mute(false)


func _mute(quiet: bool) -> void:
	var bus: int = AudioServer.get_bus_index(Ambience.BUS)
	if bus >= 0:
		AudioServer.set_bus_mute(bus, quiet)


# Closes or opens the fog over the lens, [param heat] being how much his light warms the edge.
func _veil_to(radius: float, seconds: float, heat: float, on: Vector2 = Vector2.INF) -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size
	_paint.set_shader_parameter(&"centre", on / screen if on.is_finite() else Vector2(0.5, 0.45))
	_paint.set_shader_parameter(&"aspect", screen.x / screen.y)
	_paint.set_shader_parameter(&"heat", heat)
	if _drawing != null:
		_drawing.kill()
	_drawing = create_tween()
	var from: float = CLEAR if radius <= 0.0 else 0.0
	_drawing.tween_method(_draw_veil, from, radius, seconds) \
			.set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_OUT if radius <= 0.0 else Tween.EASE_IN)
	await _drawing.finished


func _draw_veil(radius: float) -> void:
	_veil.visible = radius < CLEAR - 0.01
	_paint.set_shader_parameter(&"radius", radius)
