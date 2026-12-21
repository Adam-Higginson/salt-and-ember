extends "res://scripts/cleaning/wash_tool.gd"
## A rounded wooden back and a field of bristle bundles, all instanced together.
var bristles: MultiMeshInstance3D
var hairs: StandardMaterial3D = StandardMaterial3D.new()


func _ready() -> void:
	super()
	var brush: Node3D = models[0]
	brush.get_child(0).queue_free()
	var back: SphereMesh = SphereMesh.new()
	back.radius = 1.
	back.height = 2.
	_part(brush,back,Vector3(1.1,.61,.18),Vector3(0,0,.12))
	_part(brush,back,Vector3(.84,.26,.2),Vector3(0,0,.42))
	bristles = MultiMeshInstance3D.new()
	bristles.layers = 1 << (PortalWindow.HOUSE_LAYER-1)
	bristles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tuft: CylinderMesh = CylinderMesh.new()
	tuft.radial_segments = 7
	tuft.top_radius = .052
	tuft.bottom_radius = .067
	tuft.height = .58
	hairs.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hairs.vertex_color_use_as_albedo = true
	tuft.material = hairs
	var bundles: MultiMesh = MultiMesh.new()
	bundles.transform_format = MultiMesh.TRANSFORM_3D
	bundles.use_colors = true
	bundles.mesh = tuft
	bundles.instance_count = 17*9
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 23
	var index: int = 0
	for x: int in range(-8,9):
		for y: int in range(-4,5):
			if abs(x)+abs(y)>10:
				continue
			var axis: Vector3 = Vector3(.119*x,.12*y,-.255)
			var basis_: Basis = Basis(Vector3.RIGHT,PI/2 + .025*y).rotated(Vector3.UP,-.012*x)
			bundles.set_instance_transform(index,Transform3D(basis_,axis))
			bundles.set_instance_color(index,Color("edc37c").darkened(rng.randf_range(.05,.46)))
			index += 1
	bundles.visible_instance_count = index
	bristles.multimesh = bundles
	brush.add_child(bristles)


func follow(camera: Camera3D, point: Vector2, tool: Kit.Tool, used: float,
		pressure: float, radius: float, delta: float) -> void:
	super(camera,point,tool,used,pressure,radius,delta)
	if tool != Kit.Tool.SPONGE:
		return
	finish.set_shader_parameter("kind",2)
	rotation = Vector3(-.72+press*.22,.23+lean,-.22+lean)
	bristles.scale.z = 1.-press*.32
	bristles.position.x = -lean*press*.38
	hairs.albedo_color = Color.WHITE.lerp(Color("52280d"),used)
