extends Node3D
## The final length alongside the pier. Both performances are baked in Blender.
const Study := preload("res://scripts/first_voyage/lift/lift.gd")
# Bring the stern into the gap between the two hanging fenders.
const END := DayRowing.VILLAGE + Vector3(.10, .33, .10)
const ALONGSIDE := PI - .26
const CUT := 3.2
const Reaction := preload("res://scripts/first_voyage/lift/curiosity.gd")
var seats: Array[MeshInstance3D] = []
var focus := CameraAttributesPractical.new()
var hero_face := Reaction.new()
var twin_face := Reaction.new()
var words := Conversation.new()
var shade := ColorRect.new()
var hero: CharacterModel
var twin: CharacterModel
var shell: Node3D
var boat: Rowboat
var camera := Camera3D.new()
var rig: Skeleton3D
var line := preload("res://scripts/first_voyage/rail_rope.gd").new()
var start: Vector3
var yaw: float
var _pier_lamp: Lantern
var _prior_glow: float
var _locks: Dictionary[Node3D, Transform3D] = {}


## A private sky and colour curve for the two homeward cameras. The village
## clock keeps driving the actual sun, water and lamps, including on reload.
static func sunset(world: World3D) -> Environment:
	var source := world.environment
	if not source:
		return null
	var evening := source.duplicate() as Environment
	var curve := Gradient.new()
	curve.offsets = PackedFloat32Array([0, .2, .42, .68, .89, 1])
	curve.colors = PackedColorArray([Color("080715"), Color("352d42"), Color("706367"),
			Color("bba790"), Color("f3ceaa"), Color("fff2da")])
	var grade := GradientTexture1D.new()
	grade.gradient = curve
	evening.adjustment_enabled = true
	evening.adjustment_color_correction = grade
	evening.adjustment_saturation = 1.01
	evening.adjustment_contrast = 1.095
	evening.fog_density = .00165
	evening.fog_light_color = Color("9b7188")
	evening.fog_sky_affect = .12
	if source.sky and source.sky.sky_material is ShaderMaterial:
		evening.sky = source.sky.duplicate() as Sky
		var sky := source.sky.sky_material.duplicate() as ShaderMaterial
		evening.sky.sky_material = sky
		sky.set_shader_parameter(&"horizon_away_color", Color("ffab62"))
		sky.set_shader_parameter(&"mid_color", Color("885880"))
		sky.set_shader_parameter(&"low_bands", .22)
		sky.set_shader_parameter(&"streak_cover", .46)
		sky.set_shader_parameter(&"cloud_cover", .55)
		sky.set_shader_parameter(&"glow_tightness", 6.)
		sky.set_shader_parameter(&"mid_height", .16)
		sky.set_shader_parameter(&"shadow_color", Color("563858"))
		sky.set_shader_parameter(&"shade_color", Color("a16472"))
	return evening


func setup(hull: Rowboat, girl: bool, home_sky: Environment = null) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var layer := CanvasLayer.new()
	layer.layer = 80
	add_child(layer)
	words.box = preload("res://ui/dialogue_box.tscn").instantiate() as DialogueBox
	layer.add_child(words.box)
	add_child(words)
	shade.color = Color.BLACK
	shade.modulate.a = 0.
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The first harbour light comes up as we arrive. The day clock is paused
	# for this shot, then takes over the same fixture when the film starts.
	_pier_lamp = get_node_or_null(^"../Island/Lamps/Lamp1/LanternHook/Lantern") as Lantern
	if _pier_lamp:
		_prior_glow = _pier_lamp.flame_burning()
		_pier_lamp.set_glow(1.0)
	boat = hull
	for key: String in ["OarPort", "OarStarboard"]:
		var oar := boat.get_node(key) as Node3D
		_locks[oar] = oar.transform
	# The rowing figures take their cushions with them when hidden.
	# Keep the support under each hip from the thwart up to the seat.
	var cushion := boat.get_node(^"Rower/SeatCushion") as MeshInstance3D
	for i: int in 2:
		var seat := MeshInstance3D.new()
		seat.mesh = cushion.mesh
		seat.material_override = cushion.material_override
		seat.scale = Vector3(1.28,1.8 if i == 0 else 1.45,1)
		add_child(seat)
		seats.append(seat)
	start = boat.global_position
	yaw = boat.heading
	boat.controls_enabled = false
	boat.velocity = Vector2.ZERO
	hero = _actor(Study.GIRL if girl else Study.BOY,
			"res://assets/placeholder/anims/homecoming/lookout_girl.glb" if girl else "res://assets/placeholder/anims/homecoming/lookout_boy.glb")
	twin = _actor(Study.BOY if girl else Study.GIRL,
			"res://assets/placeholder/anims/homecoming/moor_boy.glb" if girl else "res://assets/placeholder/anims/homecoming/moor_girl.glb")
	var skeletons := twin.find_children("*","Skeleton3D",true,false)
	if not skeletons.is_empty():
		rig = skeletons[0] as Skeleton3D
		hero_face.bind(hero)
		twin_face.bind(twin)
	add_child(camera)
	camera.make_current()
	camera.attributes = focus
	camera.environment = home_sky if home_sky else sunset(get_world_3d())
	focus.dof_blur_far_enabled = true
	focus.exposure_multiplier = .77
	focus.dof_blur_far_transition = 1.8
	# Warm bounce off the hull, with a rim from the lamps along the wall.
	_bounce(Vector3(34.39,1.94,5.54),Color("ffe6c0"),.91,3.6)
	_bounce(Vector3(36.65,2.36,7.45),Color("ffad58"),4.6,3.1)
	shell = Study.LAMP.instantiate() as Node3D
	add_child(shell)
	shell.scale = Vector3.ONE * 1.24
	for child: Node in shell.find_children("*","MeshInstance3D",true,false):
		var mesh := child as MeshInstance3D
		for i: int in mesh.mesh.get_surface_count():
			var src := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if src == null:
				continue
			var mat := ShaderMaterial.new()
			mat.shader = Study.METAL
			mat.set_shader_parameter("base",src.albedo_color)
			if "Glass" in mesh.name or "Glass" in src.resource_name:
				mat.shader = preload("res://scripts/first_voyage/lift/glass.gdshader")
				mat.render_priority = 7
			mesh.set_surface_override_material(i,mat)
	add_child(line)
	# Reuse the den's twisted hemp. The baked grip drives it instead of rail physics.
	line.hang(Vector3.ZERO,Vector3.RIGHT*1.65,null)
	line._fibre.set_shader_parameter(&"radius",.013)
	line._fibre.set_shader_parameter(&"sun_bleached",.6)
	line.set_physics_process(false)
	frame(0)


func _bounce(spot: Vector3, colour: Color, energy: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = radius
	add_child(light)
	light.global_position = spot


func _actor(parts: CharacterParts, clip: String) -> CharacterModel:
	var actor := CharacterModel.new()
	actor.parts_override = parts
	actor.rotation.y = PI
	add_child(actor)
	if ResourceLoader.exists(clip):
		actor.learn(&"Landing",clip)
	return actor


func frame(seconds: float) -> void:
	shade.modulate.a = smoothstep(9.6,10.18,seconds)
	var close := seconds >= CUT
	_stow(close)
	for key: String in ["Clem","Rower"]:
		(boat.get_node(key) as Node3D).visible = not close
	for seat: MeshInstance3D in seats:
		seat.visible = close
	hero.visible = close
	twin.visible = close
	shell.visible = close
	line.visible = close
	if not close:
		focus.dof_blur_amount = .045
		focus.dof_blur_far_distance = 10.
		var u := 1.0 - pow(1.0 - seconds / CUT, 2)
		boat.global_position = start.lerp(END,u)
		boat.heading = lerp_angle(yaw, ALONGSIDE, u)
		boat.ride()
		# Keep riding the local swell until the cut to the baked step ashore.
		if seconds < 1.35:
			camera.global_position = boat.global_position + Vector3(.84,1.46,-5.65)
			camera.look_at(boat.global_position + Vector3(.19,1.05,.48))
			camera.fov = 48
		else:
			camera.global_position = Vector3(29.7,1.81,-1.48).lerp(Vector3(30.5,1.54,-.15),u)
			camera.look_at(boat.global_position.lerp(Vector3(36.42,2.9,6.3),.61))
			camera.fov = 41
		return
	var t := seconds - CUT
	# Load the stern through the push, then let the hull rise under the rower.
	var press := smoothstep(.42, 1.17, t) * (1.0 - smoothstep(1.72, 2.08, t))
	var release := maxf(0.0, t - 1.85)
	var bob := .019 * sin(3*t) - .036 * press + .052 * sin(6*release) * exp(-2*release)
	boat.global_position = END + Vector3.UP * bob
	boat.global_rotation = Vector3(0, ALONGSIDE, .018 * sin(3*t) + .035 * press)
	hero.global_position = boat.to_global(Vector3(0, .25, -.14))
	hero.global_rotation.y = ALONGSIDE
	# Lock the climb to the pier once the supporting palm takes the weight.
	var stern := Vector3(0, .25, 1.1)
	var fixed := END + Basis(Vector3.UP, ALONGSIDE) * stern
	twin.global_position = boat.to_global(stern).lerp(fixed, smoothstep(.84, 1.32, t))
	hero_face.play(t,false)
	twin_face.play(t+5.7,true)
	hero.hold(&"Landing",t)
	twin.hold(&"Landing",t)
	seats[0].global_position = boat.to_global(Vector3(-.07,.14,-.14))
	seats[1].global_position = boat.to_global(Vector3(0,.158,1.03))
	shell.global_position = boat.to_global(Vector3(.315,.22,-.225))
	_tether()
	focus.dof_blur_amount = .132
	focus.dof_blur_far_distance = 5.85
	# Follow the seated twin's eyes as Clem climbs out. Come back to both
	# of them only once the rope is taut and Clem has settled on the pier.
	if t < 3.18:
		var drift := smoothstep(0.0, 3.18, t)
		camera.global_position = Vector3(35.82, 1.29, 6.13).lerp(Vector3(35.86, 1.22, 6.21), drift)
		camera.look_at(Vector3(35.58, 1.11 + .056 * smoothstep(1.38, 2.36, t), 6.91))
		camera.fov = 39.0
		focus.dof_blur_far_distance = .99
		focus.dof_blur_far_transition = .54
	else:
		var push := smoothstep(3.18, 6.93, t)
		focus.dof_blur_far_transition = 1.8
		# Look just past the end post so the rope leads across to the lantern.
		camera.global_position = Vector3(35.14, 1.12, 2.79).lerp(Vector3(35.34, 1.07, 3.05), push)
		camera.look_at(Vector3(36.13, 1.16, 6.61))
		camera.fov = 23.5
		focus.dof_blur_far_distance = camera.global_position.distance_to(hero.global_position) + .48


# At the cut to Clem stepping off, both blades lie flat along the rails.
# Restore the actual rowlocks on exit, including when the landing is skipped.
func _stow(alongside: bool) -> void:
	for oar: Node3D in _locks:
		if not is_instance_valid(oar):
			continue
		var lock := _locks[oar]
		var side := signf(lock.origin.x)
		var flat := Basis(Vector3.BACK * side, Vector3.RIGHT * side, Vector3.UP)
		oar.transform = Transform3D(flat, Vector3(.36 * side, .215, -.81)) if alongside else lock


func _exit_tree() -> void:
	if is_instance_valid(_pier_lamp):
		_pier_lamp.set_glow(_prior_glow)
	_stow(false)


func _tether() -> void:
	if not rig:
		return
	var wrist := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("RightHand"))
	var grip := wrist.origin.lerp(rig.to_global(rig.get_bone_global_pose(rig.find_bone("RightMiddleProximal")).origin),.88)
	# Attach to the outside edge of the stern rail in the hull's own space.
	var cleat := boat.to_global(Vector3(.586,.161,1.005))
	line.global_position = cleat
	var points := PackedVector3Array()
	var slack := lerpf(.85, .07, smoothstep(.36, 1.46, grip.distance_to(cleat)))
	var across := (grip-cleat).cross(Vector3(-1,0,-.8)).normalized()
	for i: int in line.LINKS+1:
		var u := float(i)/line.LINKS
		points.append((grip-cleat)*u - Vector3.UP*slack*u*(1-u))
	line.custom_aabb = AABB(Vector3.ZERO,Vector3.ZERO).expand(grip-cleat).grow(.25)
	line._fibre.set_shader_parameter(&"side",across)
	line._fibre.set_shader_parameter(&"centres",points)
