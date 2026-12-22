extends Node
## What the night in Nell's house is staged with: one camera, the people it
## borrows, and the few small things they hold. All places are in the cottage's
## own space, so they read the same as the furniture in its scene.

const Recordings = preload("res://scripts/night/night_recordings.gd")
const Facade = preload("res://scripts/intro/nells_facade.gd")
const NightNotice = preload("res://scripts/night/night_notice.gd")
const Voice = preload("res://scripts/night/night_voice.gd")
const Storm = preload("res://scripts/night/night_storm.gd")
const WindowView = preload("res://scripts/night/window_view.gd")
const Fleet = preload("res://scripts/night/night_fleet.gd")
const FADE: PackedScene = preload("res://ui/screen_fade.tscn")
const CATCH: AudioStream = preload("res://assets/audio/ui/click_002.wav")
const SLAM: AudioStream = preload("res://assets/audio/combat/impactWood_light_002.ogg")
const BOARD: AudioStream = preload("res://assets/audio/combat/impactWood_light_004.ogg")
## How fast a stick turns a view you are looking through, in radians a second.
const STICK_TURN: float = 1.1
const MOUSE_TURN: float = 0.0022

var house: Node3D
var player: Player3D
var hero: CharacterModel
var clem: Crewmate
var walk: HomeWalk
var facade: Facade
var camera: Camera3D
var notice: NightNotice = NightNotice.new()
var voice: Voice = Voice.new()
var fade: ScreenFade
## Laid over the whole picture and multiplied into it, so black stays black.
var tint: ColorRect
## What [member tint] is between flashes of lightning.
var night: Color = Color.WHITE
var storm: Storm = Storm.new()
## Outlasts the house: the ships are still there when you come out of it.
var fleet: Fleet = Fleet.new()
## What the player is being waited for to do (see [method ask]), or null.
var asking: Interactable3D
var _restore: Array[Callable] = []
var _ambience: Ambience
var _roof: AudioStreamPlayer
var _roof_db: float
var _easing: Tween
## Who is sitting, and what each of them is looking at (null for nothing).
var _seated: Dictionary[Node3D, Node3D] = {}
## The middle of a view the player can turn, and how far it may turn either way.
var _aim: Vector3
var _eye: Camera3D
var _reach: Vector2
var _turned: Vector2
var _looking: bool = false


func setup(world: Node3D, who: Player3D) -> void:
	house = world.get_node(^"NellsCottage") as Node3D
	facade = world.get_node(^"NellsCottageViews") as Facade
	walk = world.get_node(^"Walk") as HomeWalk
	clem = world.get_node(^"Islanders/Twin") as Crewmate
	player = who
	hero = player.get_node(^"Model/Character") as CharacterModel
	# A conversation hands every body back when it ends. Not to people on stools.
	walk.conversation.ended.connect(_keep_seated.unbind(1))
	add_child(notice)
	add_child(voice)
	_ambience = world.get_node(^"IslandStorm/Weather/Ambience") as Ambience
	fade = FADE.instantiate() as ScreenFade
	add_child(fade)
	set_process_unhandled_input(false)


## Brings the storm to the house and the ships to the bay, for the whole night.
func begin(world: Node3D) -> void:
	house.add_child(storm)
	storm.begin(world, facade)
	world.add_child(fleet)
	fleet.begin(world)


## The rain on this roof, which [method lull] turns down with the rest.
func hear_roof(rain: AudioStreamPlayer, db: float) -> void:
	_roof = rain
	_roof_db = db


## Turns the whole storm down by [param db] (0 brings it back), over
## [param seconds]. A quiet house only frightens anyone who has heard it loud.
func lull(db: float, seconds: float) -> void:
	if _easing != null:
		_easing.kill()
	_easing = create_tween().set_parallel()
	_easing.tween_property(_ambience.mix, "lull_db", db, seconds)
	if is_instance_valid(_roof):
		_easing.tween_property(_roof, "volume_db", _roof_db + db, seconds)


## Eases the whole picture to a darker or lighter night.
func darken(to: Color, seconds: float) -> void:
	create_tween().tween_property(self, "night", to, seconds)


## Turns down the light that has no lamp behind it, for the film camera only.
func dim_the_air(energy: float, seconds: float) -> void:
	if camera.environment == null:
		camera.environment = house.get_world_3d().environment.duplicate() as Environment
	create_tween().tween_property(camera.environment, "ambient_light_energy", energy, seconds)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func sound(clip: AudioStream, db: float, pitch: float = 1.0) -> AudioStreamPlayer:
	var player_of_it: AudioStreamPlayer = AudioStreamPlayer.new()
	add_child(player_of_it)
	player_of_it.stream = clip
	player_of_it.volume_db = db
	player_of_it.pitch_scale = pitch
	player_of_it.finished.connect(player_of_it.queue_free)
	player_of_it.play()
	return player_of_it


## A sound that comes from a place in the house, so you can point at it.
func sound_at(clip: AudioStream, at: Vector3, db: float, pitch: float = 1.0) -> void:
	var spot: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	house.add_child(spot)
	spot.position = at
	spot.stream = clip
	spot.volume_db = db
	spot.pitch_scale = pitch
	spot.unit_size = 6.0
	spot.max_db = 6.0
	spot.finished.connect(spot.queue_free)
	spot.play()


func latch() -> void:
	facade.lift_latch()
	sound(CATCH, -9.0, 0.64)
	await wait(0.29)
	sound(Recordings.clip(Recordings.SHUTTER, SLAM), -11.0, 1.04)


func open_door() -> void:
	facade.swing_door(true)
	storm.door(true)
	sound(SLAM, -6.0, 0.63)


func shut_door() -> void:
	facade.swing_door(false)
	await wait(0.42)
	storm.door(false)
	sound(SLAM, -3.0, 0.55)


func say(section: StringName) -> void:
	await Voice.talk(walk.conversation, section)


#region The camera


## Cuts to a film camera and takes the controls away.
func shot(eye: Vector3, target: Vector3, fov: float) -> void:
	if camera == null:
		camera = Camera3D.new()
		camera.near = 0.025
		camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		house.add_child(camera)
	_stop_looking()
	storm.restless = false
	voice.hush()
	player.controls_enabled = false
	player.reset_motion()
	walk.hud.hide()
	camera.position = eye
	camera.look_at(house.to_global(target))
	camera.fov = fov
	camera.reset_physics_interpolation()
	camera.make_current()


## Like [method shot], but the player can turn the view a little: up to
## [param reach] degrees across and up.
func peer(eye: Vector3, target: Vector3, fov: float, reach: Vector2) -> void:
	shot(eye, target, fov)
	_eye = camera
	_aim = camera.rotation
	_reach = Vector2(deg_to_rad(reach.x), deg_to_rad(reach.y))
	_turned = Vector2.ZERO
	_looking = true
	set_process_unhandled_input(true)


## Moves a [method peer] view while it is being looked through.
func lean(eye: Vector3, target: Vector3) -> void:
	camera.position = eye
	camera.look_at(house.to_global(target))
	_aim = camera.rotation


## Gives the player's own camera and the controls back, facing [param towards].
func let_go(towards: Vector3 = Vector3.ZERO) -> void:
	_stop_looking()
	if towards != Vector3.ZERO:
		player.camera_rig.look_along(house.global_basis * towards)
	player.camera_rig.camera.make_current()
	player.controls_enabled = true
	walk.hud.show()
	storm.restless = true


func drop_camera() -> void:
	_stop_looking()
	if camera != null:
		camera.queue_free()
		camera = null


## Puts the player's nose to the glass, looking out towards [param target], a
## place on the island. End it with [method WindowView.finish] and another shot.
func look_out(target: Vector3, fov: float, reach: Vector2) -> WindowView:
	peer(Vector3(-1.6, 1.5, -3.5), Vector3(-1.6, 1.5, -7.0), fov, reach)
	var view: WindowView = WindowView.new()
	facade.add_child(view)
	view.begin(facade.get_node(^"Window") as Node3D,
			facade.get_node(^"../Island/Cottage3") as Node3D)
	view.camera.fov = fov
	view.camera.look_at(target)
	view.camera.make_current()
	_eye = view.camera
	_aim = _eye.rotation
	return view


func _stop_looking() -> void:
	_looking = false
	set_process_unhandled_input(false)


func _unhandled_input(event: InputEvent) -> void:
	var mouse: InputEventMouseMotion = event as InputEventMouseMotion
	if mouse != null:
		_turn(-mouse.relative * MOUSE_TURN)


func _process(delta: float) -> void:
	if is_instance_valid(tint):
		tint.color = night.lerp(Color.WHITE, storm.flash)
	if not _looking:
		return
	_turn(-Input.get_vector(&"camera_left", &"camera_right", &"camera_up", &"camera_down")
			* STICK_TURN * delta)


func _turn(by: Vector2) -> void:
	_turned = (_turned + by).clamp(-_reach, _reach)
	# A held breath: the view is never quite still.
	var sway: float = sin(Time.get_ticks_msec() * 0.0012) * 0.0035
	_eye.rotation = _aim + Vector3(_turned.y + sway, _turned.x, 0.0)


#endregion
#region Things to do


## Waits for the player to walk up to a place in the house and press Interact.
## [param nudge] is called every [param every] seconds while they don't.
func ask(at: Vector3, size: Vector3, words: String, nudge: Callable = Callable(),
		every: float = 14.0) -> void:
	var spot: Interactable3D = Interactable3D.new()
	spot.focus_height = 0.4
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	spot.add_child(shape)
	spot.describe_interact = func(_who: Player3D) -> String: return words
	house.add_child(spot)
	spot.position = at
	if nudge.is_valid():
		var clock: Timer = Timer.new()
		clock.wait_time = every
		clock.autostart = true
		clock.timeout.connect(nudge)
		spot.add_child(clock)
	asking = spot
	await spot.interacted
	asking = null
	spot.queue_free()


#endregion
#region People


func put(actor: Node3D, at: Vector3, facing: Vector3) -> void:
	var walker: GroundWalker = actor.get_node_or_null(^"Walker") as GroundWalker
	if walker != null:
		walker.stop()
	actor.global_position = house.to_global(at)
	face(actor, facing)
	actor.reset_physics_interpolation()


func face(actor: Node3D, towards: Vector3) -> void:
	var at: Vector3 = house.to_global(towards)
	if actor is Crewmate:
		(actor as Crewmate).face_towards(at)
	elif actor is Player3D:
		(actor as Player3D).face_towards(at)


## Walks an actor straight through points in the house, turning the body itself
## first so the model and the body never counter-rotate.
func send(actor: Crewmate, points: PackedVector3Array, speed: float,
		facing: Vector3 = Vector3.ZERO) -> void:
	var walker: GroundWalker = actor.get_node(^"Walker") as GroundWalker
	var model: Node3D = actor.get_node(^"Model") as Node3D
	var route: PackedVector3Array = PackedVector3Array()
	for point: Vector3 in points:
		route.append(house.to_global(point))
	actor.rest()
	model.rotation.y = 0.0
	var first: Vector3 = Vector3(route[0].x, actor.global_position.y, route[0].z)
	if not actor.global_position.is_equal_approx(first):
		actor.look_at(first)
	actor.reset_physics_interpolation()
	walker.speed = speed
	walker.walk_via(route, house.global_basis * facing)


## Takes an actor who has reached the threshold out onto the island and away
## through [param points], still in the house's space but past its front door,
## so the doorway shows them go. Follow it with [method Crewmate.set_present].
func send_outside(actor: Crewmate, points: PackedVector3Array, speed: float,
		facing: Vector3 = Vector3.ZERO) -> void:
	var walker: GroundWalker = actor.get_node(^"Walker") as GroundWalker
	var route: PackedVector3Array = PackedVector3Array()
	for point: Vector3 in points:
		route.append(on_ground(facade.outdoors(house.to_global(point))))
	walker.stop()
	actor.global_position = on_ground(facade.outdoors(actor.global_position))
	(actor.get_node(^"Model") as Node3D).rotation.y = 0.0
	actor.look_at(Vector3(route[0].x, actor.global_position.y, route[0].z))
	actor.reset_physics_interpolation()
	walker.follow_ground = true
	walker.speed = speed
	var turned: Vector3 = facade.outdoors(house.to_global(facing)) \
			- facade.outdoors(house.to_global(Vector3.ZERO))
	walker.walk_via(route, turned)


func on_ground(at: Vector3) -> Vector3:
	at.y = GroundSnap.height_or_sea(GroundSnap.terrain_in(get_tree()), at.x, at.z)
	return at


## Takes an islander off their round for the night. [method give_back] returns
## them exactly as they were.
func borrow(actor: Crewmate) -> void:
	var routine: Islander = actor.get_node(^"Routine") as Islander
	var walker: GroundWalker = actor.get_node(^"Walker") as GroundWalker
	var reach: Interactable3D = actor.get_node(^"Reach") as Interactable3D
	var home: Transform3D = actor.global_transform
	var turned: float = (actor.get_node(^"Model") as Node3D).rotation.y
	var directed: bool = actor.directed
	var enabled: bool = reach.enabled
	var ground: bool = walker.follow_ground
	var pace: float = walker.speed
	_restore.append(func() -> void:
		walker.stop()
		routine.animator.release_pose()
		walker.speed = pace
		walker.follow_ground = ground
		actor.global_transform = home
		(actor.get_node(^"Model") as Node3D).rotation.y = turned
		actor.directed = directed
		reach.enabled = enabled
		actor.set_present(false))
	actor.directed = true
	reach.enabled = false
	walker.stop()
	walker.follow_ground = false
	walker.personal_space = 0.0
	actor.rest()


func give_back() -> void:
	for restore: Callable in _restore:
		restore.call()
	_restore.clear()


## Sits someone down with their hips at [param hips], facing [param towards] and
## looking at [param at].
func sit(actor: Node3D, hips: Vector3, towards: Vector3, at: Vector3) -> void:
	_forget_seat(actor)
	put(actor, Vector3(hips.x, 0.02, hips.z), towards)
	var model: CharacterModel = actor.get_node(^"Model/Character") as CharacterModel
	# Neither the walker nor the player's own feet may take the pose back.
	if actor is Crewmate:
		(actor.get_node(^"Walker") as Node).set_physics_process(false)
	else:
		actor.set_physics_process(false)
	var gaze: Marker3D = Marker3D.new()
	house.add_child(gaze)
	gaze.position = at
	_seated[actor] = gaze
	_hold_seat(actor)
	await get_tree().process_frame
	if model.skeleton == null:
		return
	var bone: int = model.skeleton.find_bone(model.bone_name("pelvis"))
	if bone < 0:
		return
	var centre: Vector3 = model.skeleton.to_global(
			model.skeleton.get_bone_global_pose(bone).origin)
	actor.global_position += house.to_global(hips) - centre
	actor.reset_physics_interpolation()


## Turns a sitting person's head to somewhere else.
func glance(actor: Node3D, at: Vector3) -> void:
	if _seated.has(actor):
		_seated[actor].position = at


func _hold_seat(actor: Node3D) -> void:
	var model: CharacterModel = actor.get_node(^"Model/Character") as CharacterModel
	if actor is Crewmate:
		(actor.get_node(^"Animator") as CrewAnimator).direct(&"Sitting_Idle", &"loop")
	else:
		model.direct(&"Sitting_Idle", &"loop")
	model.settle_direct(0.5)
	model.watch = _seated[actor]
	model.turn_head(0.9)


func _keep_seated() -> void:
	for actor: Node3D in _seated:
		_hold_seat(actor)


func _forget_seat(actor: Node3D) -> void:
	if _seated.has(actor):
		_seated[actor].queue_free()
		_seated.erase(actor)


func stand(actor: Node3D) -> void:
	_forget_seat(actor)
	var model: CharacterModel = actor.get_node(^"Model/Character") as CharacterModel
	if actor is Crewmate:
		(actor.get_node(^"Walker") as Node).set_physics_process(true)
		(actor.get_node(^"Animator") as CrewAnimator).release_pose()
	else:
		actor.set_physics_process(true)
		model.release_pose()
	model.watch = null
	model.turn_head(0.0)
	model.reach_for = null
	model.reach = 0.0
	model.hand_grip = 0.0


func mood(actor: Node3D, called: StringName, strength: float) -> void:
	var expression: FacePerformer = actor.get_node_or_null(^"Model/Character/Face") \
			as FacePerformer
	if expression != null:
		expression.set_mood(called, strength, 0.4)


func calm(actor: Node3D) -> void:
	var expression: FacePerformer = actor.get_node_or_null(^"Model/Character/Face") \
			as FacePerformer
	if expression != null:
		expression.release()


#endregion
#region Things to hold


static func paint(colour: Color, glow: float = 0.0) -> StandardMaterial3D:
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.albedo_color = colour
	coat.roughness = 0.85
	if glow > 0.0:
		coat.emission_enabled = true
		coat.emission = colour
		coat.emission_energy_multiplier = glow
	return coat


static func round_part(top: float, bottom: float, height: float, coat: Material) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 20
	mesh.material = coat
	part.mesh = mesh
	return part


## A candle on a tin dish, its flame and its light. [code]Flame[/code] and
## [code]Glow[/code] go out together (see [method snuff]).
static func make_candle() -> Node3D:
	var candle: Node3D = Node3D.new()
	var dish: MeshInstance3D = round_part(0.075, 0.055, 0.016, paint(Color("6b5a3f")))
	dish.position.y = 0.008
	candle.add_child(dish)
	var wax: MeshInstance3D = round_part(0.021, 0.025, 0.105, paint(Color("e8c98f"), 0.3))
	wax.position.y = 0.066
	candle.add_child(wax)
	var flame: MeshInstance3D = MeshInstance3D.new()
	var drop: SphereMesh = SphereMesh.new()
	drop.radius = 0.013
	drop.height = 0.058
	drop.material = paint(Color("ffa63d"), 1.7)
	flame.mesh = drop
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.name = "Flame"
	flame.position.y = 0.147
	candle.add_child(flame)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color("ffb566")
	glow.light_energy = 1.2
	glow.omni_range = 4.2
	glow.omni_attenuation = 1.3
	glow.light_volumetric_fog_energy = 0.2
	glow.position.y = 0.2
	candle.add_child(glow)
	return candle


static func snuff(candle: Node3D) -> void:
	(candle.get_node(^"Flame") as Node3D).hide()
	(candle.get_node(^"Glow") as OmniLight3D).hide()


## A mug with its chocolate inside. [code]Drink[/code] rises as it is poured.
static func make_mug(colour: Color) -> Node3D:
	var mug: Node3D = Node3D.new()
	var glaze: StandardMaterial3D = paint(colour)
	glaze.roughness = 0.35
	glaze.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wall: MeshInstance3D = round_part(0.047, 0.042, 0.1, glaze)
	(wall.mesh as CylinderMesh).cap_top = false
	wall.name = "Wall"
	wall.position.y = 0.05
	mug.add_child(wall)
	var ear: MeshInstance3D = MeshInstance3D.new()
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.02
	ring.outer_radius = 0.031
	ring.material = glaze
	ear.mesh = ring
	ear.rotation.x = PI * 0.5
	ear.position = Vector3(0.056, 0.05, 0.0)
	mug.add_child(ear)
	var drink: MeshInstance3D = round_part(0.043, 0.043, 0.004, paint(Color("4a2817")))
	drink.name = "Drink"
	drink.hide()
	mug.add_child(drink)
	return mug


## How full a mug is, from empty (0) to brimming (1).
static func fill(mug: Node3D, amount: float) -> void:
	var drink: Node3D = mug.get_node(^"Drink") as Node3D
	drink.visible = amount > 0.02
	drink.position.y = lerpf(0.012, 0.094, clampf(amount, 0.0, 1.0))


static func steam_over(mug: Node3D) -> CPUParticles3D:
	var steam: CPUParticles3D = PanFeel.make_steam()
	steam.position.y = 0.11
	steam.emission_sphere_radius = 0.022
	steam.amount = 7
	steam.lifetime = 1.3
	steam.scale_amount_min = 0.22
	steam.scale_amount_max = 0.46
	steam.initial_velocity_min = 0.08
	steam.initial_velocity_max = 0.16
	steam.emitting = true
	mug.add_child(steam)
	return steam


#endregion
