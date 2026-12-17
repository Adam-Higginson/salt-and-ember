extends GameTestSuite
## Tests for SpatialMeasure (#616): the geometric questions the live game
## answers about where things are.


func _box(parent: Node3D, where: Vector3, size: Vector3) -> MeshInstance3D:
	var shape: BoxMesh = BoxMesh.new()
	shape.size = size
	var seen: MeshInstance3D = MeshInstance3D.new()
	seen.mesh = shape
	seen.position = where
	parent.add_child(seen)
	return seen


func test_the_tighter_box_is_named_before_the_one_that_swallows_it() -> void:
	# The island's grass is one multimesh whose box covers everything, so a
	# point is "inside" it as much as it is inside the post you asked about.
	var world: Node3D = Node3D.new()
	auto_free(world)
	add_child(world)
	var field: MeshInstance3D = _box(world, Vector3.ZERO, Vector3(80.0, 20.0, 80.0))
	field.name = "Field"
	var post: MeshInstance3D = _box(world, Vector3(2.0, 1.0, 0.0), Vector3(0.2, 2.0, 0.2))
	post.name = "Post"
	var found: Array[Dictionary] = SpatialMeasure.new().nearest_visible(
			world, Vector3(2.0, 1.5, 0.0), null)
	assert_bool(found.is_empty()).is_false()
	assert_str(str(found[0]["node"])).is_equal("Post")


func test_what_you_ask_about_is_left_out_of_the_answer() -> void:
	var world: Node3D = Node3D.new()
	auto_free(world)
	add_child(world)
	var rope: Node3D = Node3D.new()
	rope.name = "Rope"
	world.add_child(rope)
	var strand: MeshInstance3D = _box(rope, Vector3(2.0, 1.5, 0.0), Vector3(0.1, 0.1, 4.0))
	strand.name = "Strand"
	var post: MeshInstance3D = _box(world, Vector3(2.0, 1.0, 0.0), Vector3(0.2, 2.0, 0.2))
	post.name = "Post"
	var found: Array[Dictionary] = SpatialMeasure.new().nearest_visible(
			world, Vector3(2.0, 1.5, 0.0), rope)
	for one: Dictionary in found:
		assert_str(str(one["node"])).is_not_equal("Rope/Strand")
	assert_bool(found.is_empty()).is_false()
	assert_str(str(found[0]["node"])).is_equal("Post")


func test_geometry_with_no_collider_is_still_found_where_rays_see_nothing() -> void:
	# The trap this was written for: village posts and eaves carry no collider,
	# so a ray says "nothing there" about a post you can plainly see.
	var world: Node3D = Node3D.new()
	auto_free(world)
	add_child(world)
	var post: MeshInstance3D = _box(world, Vector3(2.0, 1.0, 0.0), Vector3(0.2, 2.0, 0.2))
	post.name = "Post"
	var said: Dictionary = SpatialMeasure.new().at_point(world, Vector3(2.0, 1.5, 0.0), null)
	assert_bool(said["loose"]).is_true()
	var seen: Array = said["visible"]
	assert_bool(seen.is_empty()).is_false()
	assert_str(str(seen[0]["node"])).is_equal("Post")


func test_a_light_is_not_a_surface() -> void:
	# A window light's box swallowed a whole cottage and outranked the wall.
	var world: Node3D = Node3D.new()
	auto_free(world)
	add_child(world)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.name = "WindowLight"
	glow.position = Vector3(2.0, 1.5, 0.0)
	glow.omni_range = 40.0
	world.add_child(glow)
	var post: MeshInstance3D = _box(world, Vector3(2.0, 1.0, 0.0), Vector3(0.2, 2.0, 0.2))
	post.name = "Post"
	var found: Array[Dictionary] = SpatialMeasure.new().nearest_visible(
			world, Vector3(2.0, 1.5, 0.0), null)
	for one: Dictionary in found:
		assert_str(str(one["node"])).is_not_equal("WindowLight")
	assert_bool(found.is_empty()).is_false()


func test_a_particle_box_is_called_a_guess_not_a_measurement() -> void:
	# The sea spray's visibility box is 48 m across and 9 m tall. Measured as
	# geometry it says the foam reaches 2 m up, which is not a fact about foam.
	var world: Node3D = Node3D.new()
	auto_free(world)
	add_child(world)
	var spray: GPUParticles3D = GPUParticles3D.new()
	spray.name = "SeaSpray"
	spray.visibility_aabb = AABB(Vector3(-24.0, -3.0, -24.0), Vector3(48.0, 9.0, 48.0))
	world.add_child(spray)
	var said: Dictionary = SpatialMeasure.new().about(world, "SeaSpray")
	var box: Dictionary = said["bounds"]
	assert_bool(box.has("culling_boxes")).is_true()
	assert_str(str(box["warning"])).contains("not where the particles are")
