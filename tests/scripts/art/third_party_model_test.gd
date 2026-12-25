extends GameTestSuite
## Tests for ThirdPartyModel: dressing a scene with a model when its file is
## there, fitting it to a box, and leaving the greybox when it isn't.
##
## Third-party files aren't in the repo, so these use a small test scene as
## the "model": a painted 1.1 x 0.9 x 0.6 m box sitting on its origin.

const STAND_IN_MODEL: String = "res://tests/fixtures/box_model.tscn"


func test_keeps_the_greybox_when_the_file_is_missing() -> void:
	var rig: Array[Node3D] = _new_dresser("res://assets/third_party/no_such_model.gltf")
	var dresser: ThirdPartyModel = rig[0] as ThirdPartyModel
	var greybox: MeshInstance3D = rig[1] as MeshInstance3D

	assert_object(dresser.model).is_null()
	assert_bool(greybox.visible).is_true()


func test_shows_the_model_and_hides_the_greybox() -> void:
	var rig: Array[Node3D] = _new_dresser(STAND_IN_MODEL)
	var dresser: ThirdPartyModel = rig[0] as ThirdPartyModel
	var greybox: MeshInstance3D = rig[1] as MeshInstance3D

	assert_object(dresser.model).is_not_null()
	assert_bool(greybox.visible).is_false()


func test_fits_evenly_inside_its_box() -> void:
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL, Vector3(2.2, 5.0, 5.0))[0] \
			as ThirdPartyModel
	# 2.2 / 1.1 is the tightest fit, so it doubles evenly.
	assert_vector(dresser.model.scale).is_equal_approx(Vector3(2, 2, 2), Vector3.ONE * 0.001)


func test_stretches_to_fill_its_box() -> void:
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL, Vector3(2.2, 0.45, 1.2), true)[0] \
			as ThirdPartyModel
	assert_vector(dresser.model.scale).is_equal_approx(Vector3(2, 0.5, 2), Vector3.ONE * 0.001)


func test_sits_on_its_origin_centred() -> void:
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL, Vector3(2.2, 1.8, 1.2))[0] \
			as ThirdPartyModel
	# The box already sits centred on its origin, so it stays put.
	assert_vector(dresser.model.position).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.001)


func test_keeping_its_placement_leaves_the_model_as_its_file_has_it() -> void:
	var rig: Array[Node3D] = _new_dresser(STAND_IN_MODEL, Vector3(2.2, 5.0, 5.0))
	var dresser: ThirdPartyModel = rig[0] as ThirdPartyModel
	dresser.keep_placement = true
	# Neither fitted to its box nor moved: a set built round each model's own origin.
	assert_vector(dresser.model.scale).is_equal_approx(Vector3.ONE, Vector3.ONE * 0.001)
	assert_vector(dresser.model.position).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.001)
	assert_bool((rig[1] as MeshInstance3D).visible).is_false()


func test_a_model_can_be_told_to_cast_no_shadow() -> void:
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL)[0] as ThirdPartyModel
	var meshes: Array[Node] = dresser.model.find_children("*", "MeshInstance3D", true, false)
	assert_int(meshes.size()).is_greater(0)
	for node: Node in meshes:
		assert_int((node as MeshInstance3D).cast_shadow).is_not_equal(
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	dresser.casts_shadow = false
	dresser.dress()
	for node: Node in dresser.model.find_children("*", "MeshInstance3D", true, false):
		assert_int((node as MeshInstance3D).cast_shadow).is_equal(
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func test_with_a_style_it_draws_the_model_stylised() -> void:
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL)[0] as ThirdPartyModel
	dresser.style = CharacterStyle.new()

	var material: ShaderMaterial = _box_material(dresser) as ShaderMaterial
	assert_object(material).is_not_null()
	assert_object(material.shader).is_same(CharacterStyle.SHADER)
	# It keeps the box's own paint.
	assert_that(material.get_shader_parameter(&"albedo_color")).is_equal(Color(0.6, 0.4, 0.2))


func test_clearing_the_style_draws_it_as_made_again() -> void:
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL)[0] as ThirdPartyModel
	dresser.style = CharacterStyle.new()

	dresser.style = null

	var material: StandardMaterial3D = _box_material(dresser) as StandardMaterial3D
	assert_object(material).is_not_null()
	assert_that(material.albedo_color).is_equal(Color(0.6, 0.4, 0.2))


func test_changes_to_its_style_show_at_once() -> void:
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL)[0] as ThirdPartyModel
	var style: CharacterStyle = CharacterStyle.new()
	dresser.style = style

	style.shadow_threshold = 0.4
	style.outline = false

	var material: ShaderMaterial = _box_material(dresser) as ShaderMaterial
	var threshold: float = material.get_shader_parameter(&"shadow_threshold")
	assert_float(threshold).is_equal_approx(0.4, 0.0001)
	assert_object(material.next_pass).is_null()


func test_a_style_left_behind_no_longer_changes_it() -> void:
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL)[0] as ThirdPartyModel
	var old: CharacterStyle = CharacterStyle.new()
	dresser.style = old
	dresser.style = CharacterStyle.new()

	old.shadow_threshold = 0.9

	var material: ShaderMaterial = _box_material(dresser) as ShaderMaterial
	var threshold: float = material.get_shader_parameter(&"shadow_threshold")
	assert_float(threshold).is_less(0.5)


# The material over the test box's mesh.
func _box_material(dresser: ThirdPartyModel) -> Material:
	return (dresser.model.get_node("Mesh") as MeshInstance3D).material_override


# A greybox mesh and a ThirdPartyModel that hides it, in the tree. Returns
# [the model node, the greybox].
func _new_dresser(path: String, fit: Vector3 = Vector3.ZERO,
		stretch: bool = false) -> Array[Node3D]:
	var holder: Node3D = Node3D.new()
	auto_free(holder)
	var greybox: MeshInstance3D = MeshInstance3D.new()
	greybox.mesh = BoxMesh.new()
	holder.add_child(greybox)
	var dresser: ThirdPartyModel = ThirdPartyModel.new()
	dresser.path = path
	dresser.fit_size = fit
	dresser.stretch = stretch
	dresser.stand_ins = [greybox]
	holder.add_child(dresser)
	add_child(holder)
	var rig: Array[Node3D] = [dresser, greybox]
	return rig


# Faces are kept free of the painted strokes (#999) by their bones.
func test_the_head_and_neck_bones_of_a_skin_are_marked_as_face() -> void:
	var skeleton: Skeleton3D = auto_free(Skeleton3D.new())
	for bone: String in ["Hips", "neck", "Head", "LeftEye", "LeftHand"]:
		skeleton.add_bone(bone)
	skeleton.set_bone_parent(1, 0)
	skeleton.set_bone_parent(2, 1)
	skeleton.set_bone_parent(3, 2)
	skeleton.set_bone_parent(4, 0)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.skin = Skin.new()
	for bone: String in ["Hips", "neck", "Head", "LeftEye", "LeftHand"]:
		mesh.skin.add_named_bind(bone, Transform3D.IDENTITY)
	skeleton.add_child(mesh)
	mesh.skeleton = NodePath("..")

	# The neck, the head and what hangs off it: binds 1, 2 and 3.
	assert_that(ThirdPartyModel.face_bones(mesh)).is_equal(Vector2i(0b1110, 0))


func test_binds_past_the_first_32_are_in_the_second_half_up_to_the_64th() -> void:
	var skeleton: Skeleton3D = auto_free(Skeleton3D.new())
	skeleton.add_bone("Hips")
	skeleton.add_bone("Head")
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.skin = Skin.new()
	for bind: int in 64:
		mesh.skin.add_named_bind("Head" if bind in [31, 32, 63] else "Hips", Transform3D.IDENTITY)
	skeleton.add_child(mesh)
	mesh.skeleton = NodePath("..")

	assert_that(ThirdPartyModel.face_bones(mesh)) \
			.is_equal(Vector2i(-0x80000000, -0x7FFFFFFF))


func test_the_face_is_marked_on_its_material_and_hair_of_its_own_is_not() -> void:
	var skeleton: Skeleton3D = auto_free(Skeleton3D.new())
	skeleton.add_bone("Head")
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	var hair_paint: StandardMaterial3D = StandardMaterial3D.new()
	hair_paint.resource_name = "jo_hair"
	var meshes: Array[MeshInstance3D] = []
	var parts: Dictionary[String, StandardMaterial3D] = {
		"Face": paint, "Hair_001": paint, "Locks": hair_paint,
	}
	for part: String in parts:
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.name = part
		var box: BoxMesh = BoxMesh.new()
		box.material = parts[part]
		mesh.mesh = box
		mesh.skin = Skin.new()
		mesh.skin.add_named_bind("Head", Transform3D.IDENTITY)
		skeleton.add_child(mesh)
		mesh.skeleton = NodePath("..")
		meshes.append(mesh)
	var dresser: ThirdPartyModel = auto_free(ThirdPartyModel.new())
	dresser.style = CharacterStyle.new()

	dresser._convert(skeleton, {})

	var marked: Array[Vector2i] = []
	for mesh: MeshInstance3D in meshes:
		var made: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial
		marked.append(made.get_shader_parameter(&"face_bones"))
	assert_array(marked).is_equal([Vector2i(1, 0), Vector2i.ZERO, Vector2i.ZERO])


# A triangle following eight bones a point, which the shader can't read the bones
# of (#1033). Its first point hangs off the head by the second four alone, the
# next not at all, the last by half.
func _finely_skinned_head(skeleton: Skeleton3D) -> MeshInstance3D:
	skeleton.add_bone("Hips")
	skeleton.add_bone("Head")
	var bones: PackedInt32Array = []
	var weights: PackedFloat32Array = []
	for head_slots: Array in [[4, 5, 6, 7], [], [0, 1]]:
		for slot: int in 8:
			var on_head: bool = slot in head_slots
			bones.append(1 if on_head else 0)
			weights.append(0.25 if on_head else (1.0 - 0.25 * head_slots.size()) / (8 - head_slots.size()))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var shape: ArrayMesh = ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	shape.surface_set_material(0, StandardMaterial3D.new())
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = shape
	mesh.skin = Skin.new()
	mesh.skin.add_named_bind("Hips", Transform3D.IDENTITY)
	mesh.skin.add_named_bind("Head", Transform3D.IDENTITY)
	skeleton.add_child(mesh)
	mesh.skeleton = NodePath("..")
	return mesh


func test_a_finely_skinned_head_gets_the_face_treatment_all_the_same() -> void:
	var skeleton: Skeleton3D = auto_free(Skeleton3D.new())
	var mesh: MeshInstance3D = _finely_skinned_head(skeleton)
	var dresser: ThirdPartyModel = auto_free(ThirdPartyModel.new())
	dresser.style = CharacterStyle.new()

	dresser._convert(skeleton, {})

	var made: ShaderMaterial = mesh.get_surface_override_material(0) as ShaderMaterial
	assert_bool(made.get_shader_parameter(&"finely_skinned")).is_true()
	assert_that(made.get_shader_parameter(&"face_shares")).is_not_null()
	var shares: Image = ThirdPartyModel.face_shares(mesh.mesh as ArrayMesh, 0,
			ThirdPartyModel.face_bones(mesh))
	assert_float(shares.get_pixel(0, 0).r).is_equal_approx(1.0, 0.02)
	assert_float(shares.get_pixel(1, 0).r).is_equal_approx(0.0, 0.02)
	assert_float(shares.get_pixel(2, 0).r).is_equal_approx(0.5, 0.02)


func test_a_mesh_with_no_skin_has_no_face() -> void:
	var mesh: MeshInstance3D = auto_free(MeshInstance3D.new())

	assert_that(ThirdPartyModel.face_bones(mesh)).is_equal(Vector2i.ZERO)


func test_double_sided_and_stylised_its_back_faces_are_drawn_as_an_inside() -> void:
	# An islander's hat brim vanished from underneath (#318): the stylised
	# shader throws away back faces except on cloth.
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL)[0] as ThirdPartyModel
	dresser.style = CharacterStyle.new()
	var mesh: MeshInstance3D = dresser.model.get_node("Mesh") as MeshInstance3D
	assert_float(_cloth(mesh)).is_equal(0.0)

	dresser.double_sided = true

	mesh = dresser.model.get_node("Mesh") as MeshInstance3D
	assert_float(_cloth(mesh)).is_equal(1.0)


func test_double_sided_and_unstyled_its_materials_draw_both_sides() -> void:
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL)[0] as ThirdPartyModel
	var original: BaseMaterial3D = _box_material(dresser) as BaseMaterial3D

	dresser.double_sided = true

	var both: BaseMaterial3D = _box_material(dresser) as BaseMaterial3D
	assert_object(both).is_not_same(original)
	assert_int(both.cull_mode).is_equal(BaseMaterial3D.CULL_DISABLED)
	assert_int(original.cull_mode).is_equal(BaseMaterial3D.CULL_BACK)


func test_every_islander_draws_both_sides() -> void:
	var scene: PackedScene = load("res://scenes/prototype/people/islander.tscn") as PackedScene
	var islander: Node = scene.instantiate()
	auto_free(islander)
	assert_bool((islander.get_node("Model/Meshy") as ThirdPartyModel).double_sided).is_true()


# The [code]cloth[/code] instance uniform on [param mesh], 0 if unset.
func _cloth(mesh: MeshInstance3D) -> float:
	var value: Variant = mesh.get_instance_shader_parameter(&"cloth")
	if value == null:
		return 0.0
	var cloth: float = value
	return cloth


func test_a_model_is_loaded_once_and_kept() -> void:
	# Making the ship again (as every test does) mustn't load its models from
	# disk again (#196).
	var first: PackedScene = ThirdPartyModel._load_model(STAND_IN_MODEL)
	assert_object(first).is_not_null()
	assert_object(ThirdPartyModel._load_model(STAND_IN_MODEL)).is_same(first)

func test_tints_a_copy_of_the_source_material() -> void:
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL)[0] as ThirdPartyModel
	var original: BaseMaterial3D = _box_material(dresser) as BaseMaterial3D
	dresser.tint = Color(0.5, 0.75, 1.0)
	dresser.dress()

	var tinted: BaseMaterial3D = _box_material(dresser) as BaseMaterial3D
	assert_object(tinted).is_not_same(original)
	assert_that(tinted.albedo_color).is_equal(original.albedo_color * dresser.tint)
	assert_that(original.albedo_color).is_equal(Color(0.6, 0.4, 0.2))


func test_dressing_as_another_model_in_another_outfit_dresses_it_once() -> void:
	var made: Array[Node3D] = _new_dresser(STAND_IN_MODEL)
	var dresser: ThirdPartyModel = made[0] as ThirdPartyModel
	var dressings: Array[bool] = []
	dresser.dressed.connect(func(shown: bool) -> void: dressings.append(shown))
	var outfit: CharacterOutfit = CharacterOutfit.new()

	dresser.dress_as("res://assets/third_party/nobody/dressed.glb", outfit)

	assert_int(dressings.size()).is_equal(1)
	assert_bool(dressings[0]).override_failure_message("its file isn't there").is_false()
	assert_object(dresser.outfit).is_same(outfit)

	dresser.dress_as(STAND_IN_MODEL, null)
	assert_int(dressings.size()).is_equal(2)
	assert_bool(dressings[1]).is_true()
	assert_object(dresser.model).is_not_null()
	assert_object(dresser.outfit).is_null()


func test_a_surface_material_draws_every_surface_with_its_own_texture() -> void:
	# The home island's Meshy buildings (#306): one shader material, handed
	# each surface's own painted texture and colour.
	var dresser: ThirdPartyModel = _new_dresser(STAND_IN_MODEL)[0] as ThirdPartyModel
	var original: BaseMaterial3D = _box_material(dresser) as BaseMaterial3D
	var surface: ShaderMaterial = load("res://assets/placeholder/materials/meshy_building.tres") as ShaderMaterial
	dresser.surface = surface
	dresser.dress()

	var drawn: ShaderMaterial = _box_material(dresser) as ShaderMaterial
	assert_object(drawn).is_not_null()
	assert_object(drawn).is_not_same(surface)
	assert_object(drawn.shader).is_same(surface.shader)
	var texture: Variant = drawn.get_shader_parameter(&"albedo_texture")
	assert_bool(texture == original.albedo_texture).is_true()
	assert_that(drawn.get_shader_parameter(&"tint")).is_equal(original.albedo_color)
	# The buildings' windows glow; the shared material itself is untouched.
	assert_float(drawn.get_shader_parameter(&"window_glow")).is_greater(0.0)
	assert_object(surface.get_shader_parameter(&"albedo_texture")).is_null()


func test_a_model_read_in_the_background_is_then_ready_to_show() -> void:
	ThirdPartyModel.reads_at_once = false
	ThirdPartyModel._loaded.erase(STAND_IN_MODEL)

	# Not in yet, and the game goes on meanwhile.
	assert_bool(ThirdPartyModel.fetch(STAND_IN_MODEL)).is_false()
	await _until(func() -> bool: return ThirdPartyModel.fetch(STAND_IN_MODEL))

	assert_bool(ThirdPartyModel._loaded.has(STAND_IN_MODEL)).is_true()
	assert_bool(ThirdPartyModel.fetch(STAND_IN_MODEL)).is_true()
	# Without the art there is nothing to wait for: the greybox shows.
	assert_bool(ThirdPartyModel.fetch("res://assets/third_party/no_such_model.gltf")).is_true()
	assert_bool(ThirdPartyModel.fetch("")).is_true()
	ThirdPartyModel.reads_at_once = true


func test_a_model_wanted_at_once_while_its_being_read_is_collected() -> void:
	ThirdPartyModel.reads_at_once = false
	ThirdPartyModel._loaded.erase(STAND_IN_MODEL)
	assert_bool(ThirdPartyModel.fetch(STAND_IN_MODEL)).is_false()

	ThirdPartyModel._load_model(STAND_IN_MODEL)

	assert_bool(ThirdPartyModel._fetching.is_empty()).is_true()
	assert_bool(ThirdPartyModel._loaded.has(STAND_IN_MODEL)).is_true()
	ThirdPartyModel.reads_at_once = true


func test_a_file_that_cant_be_read_is_not_waited_for_again() -> void:
	# There, and named like a model, but there's no scene in it.
	var broken: String = "user://broken_model_%d.tscn" % OS.get_process_id()
	var file: FileAccess = FileAccess.open(broken, FileAccess.WRITE)
	file.store_string("[gd_resource type=\"Resource\" format=3]\n\n[resource]\n")
	file.close()
	ThirdPartyModel.reads_at_once = false
	assert_bool(ThirdPartyModel.fetch(broken)).is_false()

	await _until(func() -> bool: return ThirdPartyModel.fetch(broken))

	# A bowl with two of them in asks twice over, and both must say yes.
	assert_bool(ThirdPartyModel.fetch(broken)).is_true()
	assert_bool(ThirdPartyModel._fetching.is_empty()).is_true()
	ThirdPartyModel.reads_at_once = true
	ThirdPartyModel._broken.erase(broken)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(broken))


func test_none_is_left_half_read_when_the_player_goes() -> void:
	var player: Player3D = new_player_3d_on_floor()
	var world: Node = player.get_parent()
	add_child(world)
	ThirdPartyModel.reads_at_once = false
	ThirdPartyModel._loaded.erase(STAND_IN_MODEL)
	assert_bool(ThirdPartyModel.fetch(STAND_IN_MODEL)).is_false()

	remove_child(world)

	assert_bool(ThirdPartyModel._fetching.is_empty()).is_true()
	assert_bool(ThirdPartyModel._loaded.has(STAND_IN_MODEL)).is_true()
	ThirdPartyModel.reads_at_once = true


# Waits for something another thread is doing, for ten seconds at the most.
func _until(done: Callable) -> void:
	var from: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 10000:
		var is_done: bool = done.call()
		if is_done:
			return
		await get_tree().process_frame
	fail("It never came in.")
