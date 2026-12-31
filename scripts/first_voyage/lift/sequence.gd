extends "res://scripts/first_voyage/lift/lift.gd"
## One performance in the actual walkable cove. Camera cuts never reset the grip.
signal finished
const Curiosity = preload("res://scripts/first_voyage/lift/curiosity.gd")
const Shoal = preload("res://scripts/first_voyage/lantern_shoal.gd")
const BOX := preload("res://ui/dialogue_box.tscn")
const REPLY := 15.55
const BEFORE := 5.0
const TOGETHER := 15.04
const LENGTH := BEFORE + TOGETHER + 2.4
# Imported clips centre their hips on the first frame. Restore the lift's
# offset in each actor's local axes, including after turning onto the beach.
const CARRY_OFFSET := Vector3(-.12083,0,.11589)
const RETURN_OFFSET := Vector3(-.05052,0,.12591)
const PLAYER_MARK := Vector3(-47.92,.105,-41.93)
const CLEM_MARK := Vector3(-47.13,.165,-41.86)
var first := Curiosity.new()
var second := Curiosity.new()
var talk := Conversation.new()
var _scripted_lines: DialogueTree
var _reading := 0.0
var active := false
var _stride := 1.0
var _grip: Vector3
var _hand := -1
var _previous: Camera3D


func _ready() -> void:
	autoplay = false


func start(world: Node3D, girl: bool) -> void:
	_previous = world.get_viewport().get_camera_3d()
	play_as_girl = girl
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_rotation.y = .59
	global_position = Shoal.REST - global_basis * Vector3(-.34,-.19,.60)
	super._ready()
	first.bind(hero)
	second.bind(twin)
	_stride = maxf(.1,twin.clip_length(&"Walk"))
	hero.learn(&"WalkBack","res://assets/placeholder/anims/lift/carry_girl.glb" if girl else "res://assets/placeholder/anims/lift/carry_boy.glb")
	twin.learn(&"WalkBack","res://assets/placeholder/anims/lift/return_boy.glb" if girl else "res://assets/placeholder/anims/lift/return_girl.glb")
	_remember_grip()
	_scripted_lines = DialogueLibrary.find(&"stranded_wick")
	var layer := CanvasLayer.new()
	layer.layer = 80
	add_child(layer)
	talk.box = BOX.instantiate() as DialogueBox
	layer.add_child(talk.box)
	add_child(talk)
	active = true
	frame(0.)


func _dress() -> void:
	cove.ledge.shader = preload("res://scripts/first_voyage/lift/ledge.gdshader")
	cove.ledge.set_shader_parameter("foam",preload("res://assets/placeholder/reef/caustics.png"))
	cove._shelf(Vector3(.41,0,-.16),Vector2(.95,.60),0.)
	cove._shelf(Vector3(.14,.28,.30),Vector2(.158,.193),-.27)
	cove._shelf(Vector3(.521,.215,.241),Vector2(.316,.215),-1.04)
	cove._shelf(Vector3(-.121,.031,.18),Vector2(.172,.202),-.04)
	cove._shelf(Vector3(1.07,.016,.24),Vector2(.278,.284),-.32)
	var tide := PlaneMesh.new()
	tide.size = Vector2(4.3,3.2)
	tide.subdivide_width = 56
	tide.subdivide_depth = 48
	cove.wash.shader = preload("res://scripts/first_voyage/lift/tide.gdshader")
	cove.wash.set_shader_parameter("rays",preload("res://assets/placeholder/reef/caustics.png"))
	cove.wash.render_priority = 5
	cove.piece(Vector3(-.29,-.10,.58),tide,cove.wash).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 70
	for i:int in 11:
		var at := Vector3(.006+.106*i,-.29,.53+.04*sin(i))
		cove.art(cove.Bay.WEED_ROCK,at,Vector3(.30,rng.randf_range(.32,.46),.31),i*.82,Color(.74,.64,.59))
	cove.art(cove.Bay.MOSS_BOULDER,Vector3(-1.18,-.47,.71),Vector3(1.,1.1,.94),.83)
	var fill := OmniLight3D.new()
	fill.light_color = Color("ffe4bf")
	fill.light_energy = .88
	fill.omni_range = 2.8
	fill.position = Vector3(.14,1.39,1.24)
	add_child(fill)
	var rim := OmniLight3D.new()
	rim.light_color = Color("ffce86")
	rim.light_energy = 2.25
	rim.omni_range = 2.7
	rim.position = Vector3(-.38,1.47,-.45)
	add_child(rim)


func _process(delta: float) -> void:
	if not active:
		return
	if talk.is_active():
		# Keep the eyes alive while the player considers the wick.
		_reading += delta
		second.play(elapsed-BEFORE,true, _reading)
		first.play(elapsed-BEFORE,false, _reading)
		return
	var previous := elapsed
	elapsed += delta
	if previous < REPLY and elapsed >= REPLY:
		elapsed = REPLY
		talk.end_aside()
		talk.preview(_scripted_lines,null,null,&"reply",DialogueState.new())
	_words(previous,elapsed)
	if previous < 6.18 and elapsed >= 6.18:
		_sound(Shoal.TAP,-19.)
	if previous < 8.13 and elapsed >= 8.13:
		_sound(preload("res://assets/audio/reef/surf_drain_2.wav"),-14.)
	if elapsed >= LENGTH:
		skip()
	else:
		frame(elapsed)


# The moving shots have no advance arrow. Only the reply waits for input.
func _words(previous: float, now: float) -> void:
	_line(previous, now, .28, 4.15, &"start")
	_line(previous, now, 4.65, 7.77, &"handle")
	_line(previous, now, 12.12, 15.38, &"wick")
	_line(previous, now, REPLY+.22, 18.29, &"strange")
	_line(previous, now, 18.55, LENGTH, &"home")


func _line(previous: float, now: float, begin: float, end: float, section: StringName) -> void:
	if previous < begin and now >= begin:
		var line := _scripted_lines.steps[_scripted_lines.sections[section]]
		talk.say_aside(line.speaker, line.text)
	if previous < end and now >= end:
		talk.end_aside()


func _sound(clip: AudioStream, level: float) -> void:
	var sound := AudioStreamPlayer.new()
	sound.stream = clip
	sound.volume_db = level
	add_child(sound)
	sound.play()


func skip() -> void:
	if not active:
		return
	active = false
	talk.end_aside()
	talk.drop()
	if is_instance_valid(_previous):
		_previous.make_current()
	hide()
	finished.emit()


func _view(eye: Vector3, target: Vector3, degrees: float, depth: float, amount: float) -> void:
	camera.position = eye
	camera.look_at(to_global(target))
	camera.fov = degrees
	focus.dof_blur_far_distance = eye.distance_to(target)+depth
	focus.dof_blur_far_transition = .78 + depth
	focus.dof_blur_amount = amount


func frame(seconds: float) -> void:
	var t := seconds-BEFORE
	camera.near = .55 if t >= 11.85 else .013
	var motion := maxf(0.,t)
	if t < .89:
		motion = .31*smoothstep(-5.,-2.9,t)-.14*smoothstep(-2.9,-1.65,t)+.29*smoothstep(-1.65,0.,t)+.43*smoothstep(0.,.89,t)
	hero.position = Vector3(-.119,0,.128)
	hero.rotation.y = PI
	weed.transform = Transform3D.IDENTITY
	shell.rotation = Vector3.ZERO
	sample(minf(14.96,motion))
	if t < 0. and palms:
		palms.set_surface_override_material(0,body)
	cove.wash.set_shader_parameter("clock",seconds)
	twin.position = Vector3(.89,0,.04)
	twin.rotation.y = PI - 1.04
	if t >= 7.:
		twin.position.x -= .185
	if t >= TOGETHER:
		_depart(t-TOGETHER)
		return
	# The ledge ends at frame 60. Never interpolate through the cut to sand.
	if t >= 13.:
		_walk_back(minf(t-13.,2.))
	first.play(t,false)
	second.play(t,true)
	if t < -2.35:
		_view(Vector3(-1.44,.93,-1.83).lerp(Vector3(-1.24,.85,-1.52),smoothstep(-5.,-2.35,t)),
				Vector3(-.115,.44,.32),31.,.47,.085)
	elif t < 0.:
		_view(Vector3(-.59,.426,1.66),Vector3(.135,.496,.238),38.-smoothstep(-2.35,0.,t)*2.,.31,.18)
	elif t < 2.:
		_view(Vector3(-.139,.408,1.035),_bar(t)+Vector3(0,-.057,0),25.3,.035,.29)
	elif t < 7.:
		_view(Vector3(-.395,.68,2.72),Vector3(.043,.389,.23),32.8-.75*smoothstep(2.,7.,t),.26,.145)
	elif t < 11.85:
		_view(Vector3(.28,.763,2.055),Vector3(-.006,.63,.255),27.4-3.*smoothstep(7.,8.8,t)+4.*smoothstep(10.8,11.86,t),.21,.21)
	else:
		var rise := smoothstep(11.85,13.98,t)
		_view(Vector3(.15,.64,2.43).lerp(Vector3(.26,1.04,2.03),rise),
				Vector3(.145,.665,.15).lerp(Vector3(.297,1.033,.04),rise),35.-rise*6.,.17,.16)


# Attach the same point on the bail to the wrist throughout the walk.
func _remember_grip() -> void:
	var rig := hero.skeleton
	if not rig:
		return
	hero.hold(&"LiftStudy",14.96)
	_hand = rig.find_bone("RightHand")
	if _hand < 0:
		return
	_grip = _wrist().affine_inverse() * to_global(_bar(14.96))


func _wrist() -> Transform3D:
	var rig := hero.skeleton
	return rig.global_transform * rig.get_bone_global_pose(_hand)


func _walk_back(at: float) -> void:
	if hero.hold(&"WalkBack",at):
		hero.position += hero.basis.orthonormalized()*CARRY_OFFSET
	if twin.hold(&"WalkBack",at):
		twin.position += twin.basis.orthonormalized()*RETURN_OFFSET


func _depart(time: float) -> void:
	# Cut on their turn to the clear strip of sand past the driftwood.
	var u := clampf(time/(LENGTH-BEFORE-TOGETHER),0.,1.)
	var player_at := PLAYER_MARK + Vector3(0,.009,-1.78)*(1.-u)
	var clem_at := CLEM_MARK + Vector3(0,.022,-1.78)*(1.-u)
	hero.global_position = player_at - Vector3.UP*.031
	twin.global_position = clem_at - Vector3.UP*.060
	hero.global_rotation.y = PI
	twin.global_rotation.y = PI
	_walk_back(61./30.+time)
	var phase := TAU*time*.76/_stride
	var grip := player_at + Vector3(-.30,.74,.08)
	if _hand >= 0:
		grip = _wrist() * _grip
	var swing := .145*sin(phase-.65)
	var hang := Basis(Vector3.RIGHT,swing) * Basis(Vector3.BACK,.058*cos(phase))
	shell.global_position = grip - hang.y*GAUGE*(.595+1.665)
	shell.global_basis = hang.scaled(Vector3.ONE*GAUGE*10.)
	weed.basis = global_basis.inverse()*hang
	weed.position = shell.position - weed.basis * (_bar(14.96)-Vector3.UP*GAUGE*(.595+1.665))
	first.play(15.+time,false)
	second.play(15.+time,true)
	var mid := (player_at+clem_at)*.5
	var eye := mid + Vector3(-.54,.425,-2.64).lerp(Vector3(-.32,1.66,-3.02),smoothstep(.5,2.4,time))
	_view(to_local(eye),to_local(mid+Vector3(0,.648,.16)),36.+6.*u*u,.32,.08)
