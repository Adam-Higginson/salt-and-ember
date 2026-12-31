extends "res://scripts/first_voyage/bay_joinery.gd"
## Study in metres. The stone shelf is the cast's shared ground plane.
const Bay = preload("res://scripts/first_voyage/bay_planting.gd")
var ledge := ShaderMaterial.new()
var wash := ShaderMaterial.new()


func build() -> void:
	ledge.shader = preload("res://scripts/first_voyage/lift/ledge.gdshader")
	ledge.set_shader_parameter("foam",preload("res://assets/placeholder/reef/caustics.png"))
	var sky := Sky.new()
	var air:=ShaderMaterial.new()
	air.shader=preload("res://scripts/first_voyage/lift/horizon.gdshader")
	air.set_shader_parameter("clouds",preload("res://data/ship/ship_sky.tres").get_shader_parameter("cloud_noise"))
	sky.sky_material=air
	var light := Environment.new()
	light.background_mode = Environment.BG_SKY
	light.sky = sky
	light.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	light.ambient_light_color = Color("bfdaef")
	light.ambient_light_energy = 0.54
	light.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	light.tonemap_exposure = 0.78
	light.fog_enabled = true
	light.fog_sky_affect = .03
	light.fog_density = 0.009
	light.fog_light_color = Color("9bc8e0")
	light.ssao_enabled = true
	light.ssao_radius = 0.17
	light.ssao_intensity = 2.6
	var daylight := WorldEnvironment.new()
	daylight.environment = light
	add_child(daylight)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.light_color = Color("ffe0aa")
	sun.light_energy = 1.83
	sun.rotation_degrees = Vector3(-45,-61,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 10
	sun.shadow_bias = 0.018
	sun.shadow_normal_bias = 0.54
	var back := DirectionalLight3D.new()
	add_child(back)
	back.light_color = Color("fff0ce")
	back.light_energy = 1.58
	back.rotation_degrees = Vector3(-26,130,0)
	var sea := PlaneMesh.new()
	sea.size = Vector2(120,120)
	sea.subdivide_width = 160
	sea.subdivide_depth = 160
	wash.shader = preload("res://scripts/first_voyage/lift/pool.gdshader")
	wash.set_shader_parameter("rays",preload("res://assets/placeholder/reef/caustics.png"))
	piece(Vector3(0,-.1,0),sea,wash).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 1173
	_old_arch()
	for i: int in 10:
		var d := rng.randf_range(1.2,5.6)
		art("res://assets/third_party/tripo/gull_chalk/model.glb",Vector3(rng.randf_range(-22,22),-.77,-rng.randf_range(14,23)),Vector3(d*1.32,d*.54,d),i*2.3,Color(0.67,0.76,0.9))
	for i: int in 40:
		var x := rng.randf_range(-4.2,4.2)
		var z := rng.randf_range(-3.6,2.0)
		var high := 0.72 if absf(x) < 1.42 else rng.randf_range(.65,1.42)
		if absf(x)<1.5 and z>-.8:
			continue
		art(Bay.WEED_ROCK,Vector3(x,-.52,z),Vector3(1.32,high,1.1),i*1.5)
	for i: int in 30:
		var at := Vector3(rng.randf_range(-2.2,2.2),-.58,rng.randf_range(.48,2.55))
		art(Bay.SHORE_ROCK,at,Vector3(.77,rng.randf_range(.25,.41),.6),i*.81,Color(1.7,1.65,1.48))
	_shelf(Vector3(.49,0,-.16),Vector2(1.04,.64),0.)
	_shelf(Vector3(.14,.28,.30),Vector2(.158,.193),-.27)
	_shelf(Vector3(.521,.215,.241),Vector2(.316,.215),-1.04)
	_shelf(Vector3(-.121,.031,.18),Vector2(.172,.202),-.04)
	for i: int in 13:
		var x := .06+.088*i
		var p := Vector3(x,-.295+rng.randf_range(-.07,.024),.48+.065*sin(i*.64))
		art(Bay.WEED_ROCK,p,Vector3(.34,.386+rng.randf()*.17,.33),i*1.34,Color(.76,.72,.62))
	_shelf(Vector3(1.07,.016,.24),Vector2(.278,.284),-.32)
	for i: int in 23:
		var kind: String = ["coral_fan","eelgrass","coral_antler","anemone"][i%4]
		var plant:=MeshInstance3D.new()
		plant.mesh=ReefKit.mesh(kind)
		plant.material_override=ReefKit.paint(kind)
		plant.position=Vector3((-1 if i%3 else 1)*rng.randf_range(.85,1.95),-.16,rng.randf_range(-1.8,.6))
		if plant.position.x < 0:
			plant.position.x -= .78
			plant.position.z -= .65
		elif plant.position.z > -.65:
			plant.position.x += .76
		plant.scale=Vector3.ONE*rng.randf_range(.24,.58)
		plant.rotation.y=rng.randf_range(-.7,.7)
		add_child(plant)
	art("res://assets/third_party/meshy/driftwood/model/model.glb",Vector3(-.975,-.225,.52),Vector3(.92,.47,.54),.2)


# Low, flat-topped chalk benches. Preserve the precise hand and knee planes.
func _shelf(at: Vector3, spans: Vector2, yaw: float) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shape := [Vector2(0,0),Vector2(.85,0),Vector2(.94,-.016),
			Vector2(1,-.053),Vector2(1.08,-.16),Vector2(1.18,-.59)]
	var steps := 32
	for h: Vector2 in shape:
		for j: int in steps:
			var a := float(j) * TAU/steps
			var wave := h.x * (1.0 + .071*sin(5*a+.19) + .047*sin(9*a+.23) + .055*cos(3*a))
			var uv := Vector2(cos(a),sin(a))
			var p := Vector2(signf(uv.x)*pow(absf(uv.x),.6),signf(uv.y)*pow(absf(uv.y),.6))*spans*wave
			s.add_vertex(Vector3(p.x,h.y*(1.+.12*sin(a*4.)),p.y))
	for h: int in shape.size()-1:
		for j: int in steps:
			var a := h*steps+j
			var b := h*steps+(j+1)%steps
			for i: int in [a,a+steps,b+steps,a,b+steps,b]:
				s.add_index(i)
	s.generate_normals()
	piece(at,s.commit(),ledge).rotation.y=yaw

func _old_arch() -> void:
	var reef := preload("res://scripts/first_voyage/rowing/sunken_arch.gd").new()
	reef._rng.seed = 1154
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(-4,5):
		reef._wedge(s,i)
	var mat:=ShaderMaterial.new()
	mat.shader=reef.STONE
	mat.set_shader_parameter("light_net",reef.SUN)
	mat.set_shader_parameter("brush",ReefKit.paint("rock_lump_c").get_shader_parameter("brush"))
	var arch:=piece(Vector3.ZERO,s.commit(),mat)
	arch.scale=Vector3.ONE*.40
	arch.rotation=Vector3(.91,-.43,.15)
	arch.position=Vector3(-1.44,-.49,-4.25)-arch.basis*Vector3(0,-3.15,.44)
	reef.free()
