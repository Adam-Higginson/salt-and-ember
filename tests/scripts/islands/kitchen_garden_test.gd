extends GameTestSuite
## Tess's kitchen garden (#1154): what keeps it playable and all of one paint.

const FIELD: PackedScene = preload("res://scenes/props/home/runner_field.tscn")
const Garden = preload("res://scripts/first_voyage/supper_garden.gd")
const PLAYER: PackedScene = preload("res://scenes/prototype/player.tscn")
const Painter = preload("res://scripts/islands/kitchen_garden.gd")
const THYME: PackedScene = preload("res://assets/placeholder/crops/tess/thyme.glb")


func test_everything_made_for_the_garden_is_painted() -> void:
	var field: Node3D = _field()
	add_child(field)
	for path: NodePath in [^"Field", ^"Can", ^"Wildflowers"] as Array[NodePath]:
		var parts: Array[Node] = field.get_node(path).find_children("*", "MeshInstance3D", true, false)
		assert_array(parts).is_not_empty()
		for part: Node in parts:
			var mesh: MeshInstance3D = part as MeshInstance3D
			assert_object(mesh.get_active_material(0)).override_failure_message(
					"%s has no paint" % mesh.name).is_instanceof(ShaderMaterial)


## Finding thyme is the island's first puzzle, and Bea says it won't grow in a bed. Only the
## supper walk may put any here.
func test_no_thyme_grows_in_the_ordinary_field() -> void:
	var field: Node3D = _field()
	for node: Node in field.find_children("*", "", true, false):
		assert_str(node.scene_file_path).is_not_equal(THYME.resource_path)


## You walk between the rows, and round the outside of them, but never through one.
func test_the_rows_are_solid_and_the_aisle_is_open() -> void:
	var field: Node3D = _field()
	add_child(field)
	await await_idle_frame()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = field.get_world_3d().direct_space_state
	assert_dict(space.intersect_ray(_across(3.0, 0.0))).is_not_empty()
	assert_dict(space.intersect_ray(_across(0.0, -3.0))).is_not_empty()
	var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(5, 0.5, -0.1), Vector3(-5, 0.5, -0.1))
	assert_dict(space.intersect_ray(down)).is_empty()


## Each thing to look at has a bed of its own, near enough to tell apart.
func test_every_crop_to_inspect_has_a_model() -> void:
	for id: StringName in Garden.INSPECTIONS:
		assert_bool(Garden.BEDS.has(id)).is_true()


## The player's camera sees past the vines and rags it brushes against. A staged shot keeps them.
func test_the_garden_thins_out_only_for_the_players_own_camera() -> void:
	add_child(_field())
	var player: Player3D = PLAYER.instantiate() as Player3D
	auto_free(player)
	add_child(player)
	player.camera_rig.camera.make_current()
	await _frames(3)
	for paint: ShaderMaterial in [Painter.GROWING, Painter.BLOOM, Painter.CLOTH]:
		var way: float = paint.get_shader_parameter(&"fade_tube")
		assert_float(way).is_greater(0.0)
	var staged: Camera3D = Camera3D.new()
	auto_free(staged)
	add_child(staged)
	staged.make_current()
	await _frames(3)
	for paint: ShaderMaterial in [Painter.GROWING, Painter.BLOOM, Painter.CLOTH]:
		var way: float = paint.get_shader_parameter(&"fade_tube")
		assert_float(way).is_equal(0.0)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _field() -> Node3D:
	var field: Node3D = FIELD.instantiate() as Node3D
	auto_free(field)
	return field


func _across(from: float, to: float) -> PhysicsRayQueryParameters3D:
	return PhysicsRayQueryParameters3D.create(Vector3(0, 0.5, from), Vector3(0, 0.5, to))
