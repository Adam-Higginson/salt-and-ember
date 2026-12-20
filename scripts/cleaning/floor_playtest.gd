extends "res://scripts/cleaning/window_playtest.gd"
## Run directly to clean the boot tracks inside Nell's front door.
const Mud := preload("res://scripts/cleaning/muddy_boards.gd")
const Brush := preload("res://scripts/cleaning/scrub_brush.gd")
const SPAN := Vector2(1.8,1.26)
var film: ShaderMaterial = ShaderMaterial.new()
var damp_map: ImageTexture
var last_revision: int = -1
var drying: float = 1.


func _setup_view(kitchen: Node3D) -> void:
	brush = true
	# Keep the arrival choreography outside this standalone close-up.
	var world: Node = kitchen.get_parent()
	for actor: NodePath in [^"Player", ^"Islanders/Twin", ^"Islanders/Neighbours/Nell"]:
		var person: Node3D = world.get_node(actor) as Node3D
		person.process_mode = Node.PROCESS_MODE_DISABLED
		person.hide()
	prop = Brush.new()
	pane = MeshInstance3D.new()
	var boards: QuadMesh = QuadMesh.new()
	boards.size = SPAN
	pane.mesh = boards
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.rotation_degrees.x = -90.
	pane.position = Vector3(.45,.006,-2.04)
	film.shader = preload("res://scripts/cleaning/mud.gdshader")
	pane.material_override = film
	kitchen.add_child(pane)
	pane.add_child(camera)
	camera.position = Vector3(-.38,0,1.68)


func _reset_surface() -> void:
	var mud: Mud = Mud.new()
	surface = mud
	texture = ImageTexture.create_from_image(mud.mask)
	damp_map = ImageTexture.create_from_image(mud.damp)
	film.set_shader_parameter("wash_map", texture)
	film.set_shader_parameter("damp_map", damp_map)
	last_revision = -1
	drying = 1.


func _bounds() -> Rect2:
	var top: Vector2 = camera.unproject_position(pane.to_global(Vector3(-SPAN.x,SPAN.y,0)*.5))
	var bottom: Vector2 = camera.unproject_position(pane.to_global(Vector3(SPAN.x,-SPAN.y,0)*.5))
	return Rect2(top,bottom-top)


func _process(delta: float) -> void:
	super(delta)
	if last_revision != surface.revision:
		last_revision = surface.revision
		damp_map.update((surface as Mud).damp)
	if surface.complete:
		drying = move_toward(drying,0.,delta/9.)
	film.set_shader_parameter("drying",drying)
