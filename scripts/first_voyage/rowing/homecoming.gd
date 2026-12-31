extends Node3D
## The final length alongside the pier. Both performances are baked in Blender.
const Study := preload("res://scripts/first_voyage/lift/lift.gd")
const END := DayRowing.VILLAGE + Vector3.UP * .33
const CUT := 3.2
const Reaction := preload("res://scripts/first_voyage/lift/curiosity.gd")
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
var line := MeshInstance3D.new()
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
	line.mesh = ImmediateMesh.new()
	var rope := StandardMaterial3D.new()
	rope.emission_enabled = true
	rope.emission = Color("885125")
	rope.albedo_color = Color("d89955")
	rope.cull_mode = BaseMaterial3D.CULL_DISABLED
	line.material_override = rope
	frame(0)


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
	hero.visible = close
	twin.visible = close
	shell.visible = close
	line.visible = close
	if not close:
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
	shell.global_position = hero.global_position + Vector3(-.1,.04,.49)
	_tether()
	var drift := smoothstep(0,6,t)
	camera.global_position = Vector3(32.75,1.57,4.89).lerp(Vector3(33.69,1.43,4.88),drift)
	camera.look_at(Vector3(36.0,1.26+.21*exp(-5*pow(t-1.41,2)),6.45))
	camera.fov = lerpf(33,35,drift)


func _tether() -> void:
	if not rig:
		return
	var wrist := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("RightHand"))
	var grip := wrist.origin.lerp(rig.to_global(rig.get_bone_global_pose(rig.find_bone("RightMiddleProximal")).origin),.88)
	var cleat := boat.global_position + Vector3(.4,.28,-.6)
	var cord := line.mesh as ImmediateMesh
	cord.clear_surfaces()
	cord.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var across := (grip-cleat).cross(Vector3.RIGHT).normalized()
	for i: int in 17:
		var u := i/16.
		var p := grip.lerp(cleat,u) - Vector3.UP*.13*u*(1-u)
		for side: float in [-1.,1.]:
			cord.surface_set_normal(Vector3.LEFT)
			cord.surface_add_vertex(to_local(p+across*.013*side))
	cord.surface_end()
