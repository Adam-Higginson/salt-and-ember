extends Node3D
## Shots 03 and 04. A continuous take across the cut, independent of voyage state.
const BOY := preload("res://data/characters/cast/twin_boy.tres")
const GIRL := preload("res://data/characters/cast/twin_girl.tres")
const LAMP := preload("res://assets/placeholder/guardian.glb")
const METAL := preload("res://scripts/first_voyage/lift/patina.gdshader")
const GAUGE := 0.130
const HEIGHT := (1.49 + 0.595 + 1.665) * GAUGE
@export var play_as_girl: bool = false
@export var autoplay: bool = true
var camera := Camera3D.new()
var focus := CameraAttributesPractical.new()
var cove := preload("res://scripts/first_voyage/lift/cove.gd").new()
var runoff := preload("res://scripts/first_voyage/lift/runoff.gd").new()
var palms: MeshInstance3D
var body: Material
var warm := ShaderMaterial.new()
var shell: Node3D
var weed := MeshInstance3D.new()
var hero: CharacterModel
var twin: CharacterModel
var path := PackedVector3Array()
var elapsed := 0.0


func _ready() -> void:
	add_child(cove)
	_dress()
	camera.near = 0.013
	camera.attributes = focus
	add_child(camera)
	camera.make_current()
	shell = LAMP.instantiate() as Node3D
	add_child(shell)
	shell.scale = Vector3.ONE * (GAUGE * 10.0)
	weed.mesh = ImmediateMesh.new()
	var leaf := StandardMaterial3D.new()
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf.vertex_color_use_as_albedo = true
	weed.material_override = leaf
	add_child(weed)
	for child: Node in shell.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		for i: int in mesh.mesh.get_surface_count():
			var src := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if src == null:
				continue
			var mat := ShaderMaterial.new()
			mat.shader = METAL
			mat.set_shader_parameter("base",src.albedo_color)
			if "Glass" in mesh.name or "Glass" in src.resource_name:
				mat.shader = preload("res://scripts/first_voyage/lift/glass.gdshader")
				mat.render_priority = 7
			mesh.set_surface_override_material(i,mat)
	add_child(runoff)
	runoff.build()
	runoff.pose_at = _foot
	set_cast(play_as_girl)
	sample(0.0)


func _dress() -> void:
	cove.build()


func set_cast(girl: bool) -> void:
	if hero:
		hero.free()
		twin.free()
	play_as_girl = girl
	hero = _actor(GIRL if girl else BOY, Vector3(-.119,0,.128), PI,
			"res://assets/placeholder/anims/lift/twin_girl.glb" if girl else "res://assets/placeholder/anims/lift/twin_boy.glb")
	twin = _actor(BOY if girl else GIRL, Vector3(.89,0,.04), PI - 1.04,
			"res://assets/placeholder/anims/lift/witness_boy.glb" if girl else "res://assets/placeholder/anims/lift/witness_girl.glb")
	warm.shader=preload("res://scripts/first_voyage/lift/hand.gdshader")
	palms = hero.find_child("char1",true,false) as MeshInstance3D
	if palms:
		body=palms.get_active_material(0)
		if body is ShaderMaterial:
			warm.set_shader_parameter("pigment",(body as ShaderMaterial).get_shader_parameter("albedo_texture"))
	path.clear()
	var flight := preload("res://assets/placeholder/anims/lift/bail.tres") as Curve3D
	for i: int in flight.point_count:
		path.append(flight.get_point_position(i))


func _actor(parts: CharacterParts, at: Vector3, turn: float, clip: String) -> CharacterModel:
	var actor := CharacterModel.new()
	actor.parts_override = parts
	actor.position = at
	actor.rotation.y = turn
	add_child(actor)
	if ResourceLoader.exists(clip) and actor.learn(&"LiftStudy",clip):
		actor.hold(&"LiftStudy",0.0)
	return actor


func _process(delta: float) -> void:
	if autoplay:
		elapsed = fmod(elapsed + delta,7.0)
		sample(elapsed)


func _bar(t: float) -> Vector3:
	if path.is_empty():
		return Vector3(-.34,.30,.60).lerp(Vector3(-.32,.77,.48),smoothstep(2.85,4.75,t))
	var f := clampf(t*30.0,0,path.size()-1)
	return path[floori(f)].lerp(path[ceili(f)],f-floorf(f))


func _foot(t: float) -> Vector4:
	var free := maxf(0,t-2.92)
	var tilt := .16*(1.-smoothstep(2.62,3.5,t)) - .11*sin(8.2*free)*exp(-1.25*free)
	var p := _bar(t) + Vector3.DOWN.rotated(Vector3.BACK,tilt)*HEIGHT
	return Vector4(p.x,p.y,p.z,tilt)


func sample(t: float) -> void:
	hero.hold(&"LiftStudy",t)
	twin.hold(&"LiftStudy",t)
	var pose := _foot(t)
	var base := Vector3(pose.x,pose.y,pose.z)
	shell.rotation.z = pose.w
	shell.position = base + Vector3.UP.rotated(Vector3.BACK,pose.w)*GAUGE*1.49
	_kelp(t,pose.w)
	cove.ledge.set_shader_parameter("clock",t)
	cove.wash.set_shader_parameter("clock",t)
	var close := t < 2.0
	if palms:
		warm.set_shader_parameter("grip",to_global(_bar(t)))
		palms.set_surface_override_material(0,warm if close else body)
	var target := _bar(t) + Vector3(0,-.057,.0) if close else Vector3(.07,.352,.233)
	camera.position = Vector3(-.104,.38,1.088) if close else Vector3(-.782,.72,3.01)
	camera.fov = 25.7 if close else 28.4 - .65*smoothstep(2.,6.95,t)
	camera.look_at(to_global(target))
	focus.dof_blur_far_enabled = true
	focus.dof_blur_far_distance = camera.position.distance_to(target) + (.055 if close else .43)
	focus.dof_blur_far_transition = .31 if close else 3.
	focus.dof_blur_amount = .275 if close else .054
	runoff.sample(t,base,pose.w)


# Two ribbons of wrack snagged on the wire. Lag behind the lift, then drain.
func _kelp(t: float, tilt: float) -> void:
	var mesh := weed.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var tug := smoothstep(2.6,3.5,t) * (1. - smoothstep(3.55,5.35,t))
	for side: int in 2:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i: int in 41:
			var u := i / 40.
			var a := 21.*u + side*2.8 + t*.85
			var width := (.009+.004*sin(a))*sqrt(1.-u)
			var p := Vector3(-.086-.055*sin(u*2.6)-u*(.055+.072*side)+.012*sin(a)*u,
					.245-u*(.398-.081*side+.028*tug),.01+.045*sin(u*3.)+.048*tug*u)
			for edge: float in [-1.,1.]:
				mesh.surface_set_color(Color(.19,.139,.028).lerp(Color(.59,.48,.08),.34+.26*edge+.12*sin(a)))
				mesh.surface_set_normal(Vector3(.4*sin(a),.2,1.).normalized())
				mesh.surface_add_vertex(shell.position+(p+Vector3(width*edge,.0,width*edge*cos(a))).rotated(Vector3.BACK,tilt))
		mesh.surface_end()
