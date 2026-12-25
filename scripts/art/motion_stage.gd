class_name MotionStage
extends Object
## The plain floor and light a clip is photographed on: [MotionFilm] and [CreatureFilm].


## Puts them under [param stage] and gives back the sun.
static func build(stage: Node3D) -> DirectionalLight3D:
	var world: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.62, 0.66, 0.7)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	environment.ambient_light_energy = 0.6
	world.environment = environment
	stage.add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation = Vector3(deg_to_rad(-40.0), 0.5, 0.0)
	stage.add_child(sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	ground.mesh = plane
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = Color(0.55, 0.5, 0.44)
	ground.material_override = paint
	stage.add_child(ground)
	return sun


## A camera in [param view], which has still to be put in the tree and made current.
static func eye_in(view: SubViewport, size: Vector2i) -> Camera3D:
	view.size = size
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var eye: Camera3D = Camera3D.new()
	eye.fov = 34.0
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.add_child(eye)
	return eye
