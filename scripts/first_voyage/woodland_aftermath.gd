extends Node3D
## The doubles share the player's casting, but only exist while the shot owns the view.
const Planting = preload("res://scripts/first_voyage/bay_planting.gd")
const Faces = preload("res://scripts/first_voyage/balcony_faces.gd")
const BOY := preload("res://data/characters/cast/twin_boy.tres")
const GIRL := preload("res://data/characters/cast/twin_girl.tres")
const BARK := "res://assets/third_party/meshy/driftwood/model/model.glb"
const ROOTS := Vector3(-22.0, 24.0, 93.5)
const EXIT := Vector3(-25.0, 24.0, 92.0)
const INSPECT := 11.2
const NET := INSPECT + 4.5
const LEAVE := INSPECT + 9.05
const LINES := {2.18: &"wood_hurt", 10.64: &"wood_help", 13.09: &"wood_bark",
		15.38: &"wood_nell", 18.63: &"wood_hoop", 20.56: &"wood_back", 23.56: &"wood_thanks"}
var time := 0.0
var shrine := false
var goodbye := false
var _choice := false
var _hero: CharacterModel
var _clem: CharacterModel
var _player: Player3D
var _twin: Crewmate
var _talk: Conversation
var _ground: Terrain3D
var _rack: Node3D
var _a := Faces.Twin.new()
var _b := Faces.Twin.new()
var _camera := Camera3D.new()
var _lens := CameraAttributesPractical.new()
var _bank := Node3D.new()
var _shade: Array[MeshInstance3D] = []
var _rim := OmniLight3D.new()
var _sun := OmniLight3D.new()
var _bark := ThirdPartyModel.new()
var _net: Node3D
var _stump := ThirdPartyModel.new()
var _clock := 0.0
var _seen := false
var _mist := ShaderMaterial.new()


func stage(player: Player3D, twin: Crewmate, words: Conversation, ground: Terrain3D,
		rack: Node3D, leaving: bool, offer: bool, seen: bool) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_player = player
	_twin = twin
	_talk = words
	_ground = ground
	_rack = rack
	goodbye = leaving
	_seen = seen
	_player.hide()
	_twin.hide()
	var girl := Game.look == PlayerLook.Body.GIRL
	_hero = _cast(GIRL if girl else BOY, "res://assets/placeholder/anims/aftermath/hero_girl.glb"
			if girl else "res://assets/placeholder/anims/aftermath/hero_boy.glb")
	_clem = _cast(BOY if girl else GIRL, "res://assets/placeholder/anims/aftermath/clem_boy.glb"
			if girl else "res://assets/placeholder/anims/aftermath/clem_girl.glb")
	_learn_return(_hero, "res://assets/placeholder/anims/woodland_return/hero_girl.glb"
			if girl else "res://assets/placeholder/anims/woodland_return/hero_boy.glb")
	_learn_return(_clem, "res://assets/placeholder/anims/woodland_return/clem_boy.glb"
			if girl else "res://assets/placeholder/anims/woodland_return/clem_girl.glb")
	_a.bind(_hero)
	_b.bind(_clem)
	_sun.light_color = Color("ffda9e")
	_sun.light_specular = .15
	_sun.omni_range = 3.2
	_sun.light_energy = 2.15
	add_child(_sun)
	_rim.light_color = Color("ffbe69")
	_rim.omni_range = 2.85
	_rim.light_energy = 4.6
	add_child(_rim)
	add_child(_bank)
	if not leaving:
		_contacts()
		_plant(Planting.OAK_WOOD, Vector3(1.88,-.45,-.88), 7.2)
		_plant(Planting.FOXGLOVE, Vector3(-1.04,-.06,-.52), .92)
		_plant(Planting.FOXGLOVE, Vector3(.28,-.04,-1.03), .55)
		_plant(Planting.FERN_BANK, Vector3(.92,-.06,-.15), .37)
		_plant(Planting.COW_PARSLEY, Vector3(-.58,-.04,.67), .23)
		_plant(Planting.COW_PARSLEY, Vector3(.47,-.04,.61), .2)
	_bark.path = BARK
	_bark.fit_size = Vector3(.128, .046, .077)
	_bark.tint = Color(.16, .11, .09)
	add_child(_bark)
	var plume := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(.123,.177)
	plume.mesh = quad
	_mist.shader = preload("res://scripts/first_voyage/bark_wisp.gdshader")
	plume.material_override = _mist
	_bark.add_child(plume)
	plume.position.y = .096
	_net = NetFishing.MODEL.instantiate() as Node3D
	add_child(_net)
	_stump.path = "res://assets/third_party/quaternius_stylized_nature/ours/old_stump_1.glb"
	_stump.fit_size = Vector3(.81,.836,.81)
	_stump.position = Vector3(-.23,0,.692)
	add_child(_stump)
	add_child(_camera)
	_camera.near = .022
	_camera.attributes = _lens
	_lens.dof_blur_far_enabled = true
	_camera.make_current()
	time = LEAVE if goodbye else 0.0
	frame()
	if offer:
		_choice = true
		words.choice_made.connect(_choose)
		words.begin(&"twin", null, null, &"wood_memory")


# The island sun loses the smallest contacts under the grass in this low shot.
func _contacts() -> void:
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(.5, .5)
	fade.fill_to = Vector2(1, .5)
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0, .42, 1])
	fade.gradient.colors = PackedColorArray([Color(.06,.025,.01,.92),
			Color(.075,.035,.018,.58), Color(.083,.036,.018,0)])
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = fade
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var patch := PlaneMesh.new()
	patch.material = paint
	patch.size = Vector2(.57,.58)
	for i: int in 6:
		var spot := MeshInstance3D.new()
		spot.mesh = patch
		spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bank.add_child(spot)
		_shade.append(spot)


func _feet(t: float) -> void:
	for i: int in _shade.size():
		var body := _hero if i < 2 else _clem
		var foot := "LeftFoot" if i % 2 == 0 else "RightFoot"
		var spot := _shade[i]
		var at := _joint(foot, body) - body.basis.z * .037
		if i == 4:
			at = _joint("Hips", body)
			spot.scale = Vector3.ONE * 1.54
			spot.transparency = smoothstep(5.35,5.9,t)
		elif i == 5:
			at = _joint("RightLowerLeg", _hero)
			spot.scale = Vector3.ONE * .82
			spot.transparency = smoothstep(.16, .34, at.y)
		else:
			spot.transparency = smoothstep(.16,.33,at.y - body.position.y)
		var here := to_global(at)
		var surface := GroundSnap.height_or_sea(_ground, here.x, here.z)
		at.y = surface - global_position.y + (.055 if i == 4 else .032)
		# Conform to the bank so the front edge cannot sink under the turf.
		var edge := GroundSnap.height_or_sea(_ground, here.x, here.z + .18)
		spot.rotation.x = atan2(surface - edge, .18)
		spot.position = at


func _plant(path: String, at: Vector3, height: float) -> void:
	var prop := ThirdPartyModel.new()
	prop.path = path
	prop.fit_size = Vector3(3, 1, 3) * height
	prop.position = at
	_bank.add_child(prop)


func _choose() -> void:
	if _choice:
		shrine = _talk.selected_choice() == 1
		_choice = false


func _cast(parts: CharacterParts, path: String) -> CharacterModel:
	var body := CharacterModel.new()
	body.parts_override = parts
	add_child(body)
	if ResourceLoader.exists(path):
		body.learn(&"Glade", path)
	return body


func _learn_return(body: CharacterModel, path: String) -> void:
	if ResourceLoader.exists(path):
		body.learn(&"Return", path)


func play(delta: float) -> bool:
	_clock += delta
	if not _talk.is_active():
		if shrine:
			return true
		var before := time
		time += delta
		for at: float in LINES:
			if before < at and at <= time:
				var section: StringName = LINES[at]
				if section == &"wood_hoop" and _seen:
					section = &"wood_herring"
				_talk.begin(&"twin", null, null, section)
				break
	frame()
	return time >= (25.14 if goodbye else 20.21)


func _place(at: Vector3) -> void:
	at.y = GroundSnap.height_or_sea(_ground, at.x, at.z)
	global_position = at


func _shot(eye: Vector3, aim: Vector3, fov: float, deep: float = .24) -> void:
	_camera.position = eye
	_camera.look_at(to_global(aim))
	_camera.fov = fov
	_lens.dof_blur_far_distance = eye.distance_to(aim) + deep
	_lens.dof_blur_far_transition = 1.6
	_lens.dof_blur_amount = .106
	_sun.light_energy = 1.3 if time < 5.64 else 2.15
	_rim.light_energy = 3.1 if time < 5.64 else 5.1
	_rim.position = aim + Vector3(.58,.85,-.83)
	_sun.position = aim + Vector3(-.58, .77, .74)


func frame() -> void:
	var t := time
	var clip := &"Glade" if t < INSPECT else &"Return"
	var pose_time := t if t < INSPECT else t - INSPECT
	_hero.hold(clip, pose_time)
	_clem.hold(clip, pose_time)
	var push := Faces._beat(t, 4.84, 5.55, 5.92, 6.47)
	var relief := Faces._beat(t, 6.85, 7.7, 8.24, 9.12) + Faces._beat(t, 9.82, 10.53, 10.88, INSPECT)
	var joy := relief * .49 + .45 * Faces._beat(t, 17.44, 18.52, 19.06, 20.14) + .57 * Faces._beat(t, 22.17, 23.04, 23.87, 24.61)
	var worry := Faces._beat(t, 11.6, 12.5, 15.05, 16.4)
	_a.eyes(Faces._blink(fmod(_clock, 3.7), [1.21]), push * .44, .31 * worry, joy * .32)
	_b.eyes(Faces._blink(fmod(_clock, 4.8), [2.08]), .24 * worry + push * .71, .14, joy * .36)
	_a.look(.05, .19 * Faces._beat(t, 1, 2, 4, 6))
	_b.look(0, .32 * Faces._beat(t, 2.36, 2.8, 3.34, 3.71))
	_a.brows(.32, .39 * worry, joy)
	_b.brows(.31, .65 * worry, joy)
	_a.mouth(_clock, false, joy, .16 * worry, 0)
	_b.mouth(_clock, _talk.is_typing(), joy * 1.25, .32 * worry + .54 * push, 0)
	_bank.visible = t < NET
	_bark.visible = t >= INSPECT and t < NET
	_net.visible = t >= NET and not goodbye
	_stump.visible = _net.visible
	if not goodbye:
		_rack.visible = not _net.visible
	if goodbye:
		_farewell(t)
	elif t >= NET:
		_hoop(t)
	else:
		_roots(t)


func _joint(bone: String, body: CharacterModel = null) -> Vector3:
	var rig := (_clem if body == null else body).skeleton
	if not rig:
		return Vector3.UP
	var id := rig.find_bone(bone)
	if id < 0:
		return Vector3.UP
	return to_local(rig.to_global(rig.get_bone_global_pose(id).origin))


func _roots(t: float) -> void:
	_place(ROOTS)
	_hero.position = Vector3(-.869, -.078, -.095)
	_hero.rotation.y = -PI / 2
	_clem.position = Vector3(.541, -.070 - .022 * (1.0 - smoothstep(5.25,5.87,t)), .091)
	_clem.rotation.y = PI / 2
	_feet(t)
	if t < 5.64:
		var settle := smoothstep(.38, 2.25, t)
		_shot(Vector3(-.2,.76,2.47-.28*settle), Vector3(-.12,.68-.19*settle,0), 34)
	elif t < INSPECT:
		var up := smoothstep(5.5,6.51,t)
		_shot(Vector3(-.11,.93,1.66-.12*up), Vector3(-.11,.644+.391*up,0), 30)
	else:
		_hero.hide()
		var hand := _joint("RightHand").lerp(_joint("RightMiddleProximal"), .72)
		_bark.position = hand + Vector3.UP * .019
		_bark.rotation.y = .14
		_mist.set_shader_parameter(&"age", .28 + .45*smoothstep(12.45,15.05,t))
		if t < 14.16:
			_shot(Vector3(-.369,1.229,.261), Vector3(.084,.824+.196*smoothstep(11.45,12.93,t),.064), 26, .02)
			_lens.dof_blur_far_transition = .79
		else:
			_shot(Vector3(-.53,1.216,.43), Vector3(.28,1.116,0), 31)


func _hoop(t: float) -> void:
	_place(_rack.global_position + Vector3(-1.28,0,.25))
	_hero.show()
	_clem.position = Vector3(-.23,0,0)
	_clem.rotation.y = PI
	_hero.position = Vector3(.707,0,.23)
	_hero.rotation.y = PI / 2
	_net.rotation = Vector3(1.24,.31,-.04)
	_net.scale = Vector3.ONE * .72
	var grip := (_joint("RightMiddleProximal") + _joint("LeftMiddleProximal"))*.5
	var lifted := smoothstep(17.09,17.41,t) - smoothstep(19.55,19.81,t)
	var rest := Vector3(-.23,.92,.46)
	_net.position = rest.lerp(grip,lifted) - _net.basis * Vector3(0,0,-1.465)
	_shot(Vector3(.19,1.37,2.64),Vector3(.18,.847,.27),33-.67*(t-NET))


func _farewell(t: float) -> void:
	_place(EXIT)
	rotation.y = 1.95
	_hero.position = Vector3(.937,0,.23)
	_hero.rotation.y = PI / 2
	_clem.position = Vector3.ZERO
	_clem.rotation.y = PI
	if t < 22.13:
		_shot(Vector3(1.98,1.19,2.96),Vector3(.23,.78,0),34,.8)
		return
	var turn := smoothstep(22.13,23.53,t)
	_shot(Vector3(1.53,1.42,.86),Vector3(-.21,1.062,.035),26-3*turn,.28)
	_lens.dof_blur_near_enabled = true
	_lens.dof_blur_near_distance = 1.2
	_lens.dof_blur_near_transition = .64


func finish() -> void:
	if _talk.choice_made.is_connected(_choose):
		_talk.choice_made.disconnect(_choose)
	if _talk.talking == &"twin":
		_talk.drop()
	_a.release()
	_b.release()
	if not goodbye:
		_rack.show()
	_player.show()
	_twin.show()
	_player.camera_rig.reframe()
	_player.camera_rig.camera.make_current()
	queue_free()
