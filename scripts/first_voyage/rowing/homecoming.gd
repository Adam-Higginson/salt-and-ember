extends Node3D
## The final length alongside the pier. Both performances are baked in Blender.
const Study := preload("res://scripts/first_voyage/lift/lift.gd")
const END := DayRowing.VILLAGE + Vector3.UP * .33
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


func setup(hull: Rowboat, girl: bool) -> void:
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
	boat = hull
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
		boat.heading = lerp_angle(yaw,PI,u)
		boat.ride()
		var settle := smoothstep(.5,1.,u)
		boat.global_position.y = lerpf(boat.global_position.y,END.y,settle)
		boat.rotation.x = lerpf(boat.rotation.x,.018*sin(seconds*3),settle)
		boat.rotation.z = lerpf(boat.rotation.z,.035*sin(seconds*2),settle)
		if seconds < 1.35:
			camera.global_position = boat.global_position + Vector3(.84,1.46,-5.65)
			camera.look_at(boat.global_position + Vector3(.19,1.05,.48))
			camera.fov = 48
		else:
			camera.global_position = Vector3(31.1,1.8,-1.4).lerp(Vector3(31.7,1.59,.5),u)
			camera.look_at(boat.global_position.lerp(Vector3(37,2,7),.38))
			camera.fov = 39
		return
	var t := seconds - CUT
	var bob := .033*sin(3*t) - .085*exp(-55*pow(t-1.06,2))
	boat.global_position = END + Vector3.UP*bob
	boat.global_rotation = Vector3(0,PI,.025*sin(3*t))
	hero.global_position = boat.global_position + Vector3(0,.25,.14)
	twin.global_position = END + Vector3(0,.25 + bob*(1-smoothstep(1.,1.6,t)),-1.1)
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
	if t >= 2.17:
		var push := smoothstep(2.17,6.93,t)
		camera.global_position = Vector3(33.82,1.08,3.75).lerp(Vector3(34.06,1.13,3.69),push)
		camera.look_at(Vector3(36.05,1.11,6.62))
		camera.fov = 22.6
		focus.dof_blur_far_distance = camera.global_position.distance_to(Vector3(36,1.25,6.55))+.78
		return
	var drift := smoothstep(0,6,t)
	camera.global_position = Vector3(32.75,1.57,4.89).lerp(Vector3(33.69,1.43,4.88),drift)
	camera.look_at(Vector3(36.0,1.26+.21*exp(-5*pow(t-1.41,2)),6.45))
	camera.fov = lerpf(33,35,drift)


func _tether() -> void:
	if not rig:
		return
	var wrist := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("RightHand"))
	var grip := wrist.origin.lerp(rig.to_global(rig.get_bone_global_pose(rig.find_bone("RightMiddleProximal")).origin),.88)
	# Attach to the outside edge of the stern rail in the hull's own space.
	var cleat := boat.to_global(Vector3(.586,.161,1.005))
	line.global_position = cleat
	var points := PackedVector3Array()
	var slack := lerpf(.77,.10,smoothstep(.3,1.87,grip.distance_to(cleat)))
	var across := (grip-cleat).cross(Vector3(-1,0,-.8)).normalized()
	for i: int in line.LINKS+1:
		var u := float(i)/line.LINKS
		points.append((grip-cleat)*u - Vector3.UP*slack*u*(1-u))
	line.custom_aabb = AABB(Vector3.ZERO,Vector3.ZERO).expand(grip-cleat).grow(.25)
	line._fibre.set_shader_parameter(&"side",across)
	line._fibre.set_shader_parameter(&"centres",points)
