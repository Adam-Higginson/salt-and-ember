extends GameTestSuite
## Tests for Bunting and FlowerCluster (the village dressing): the rope hangs
## on a catenary between its two ends, the flags match the settings, and a
## flower clump has the flowers it was asked for.

const BUNTING_SCENE: String = "res://scenes/props/home/bunting.tscn"
const FLOWERS_SCENE: String = "res://scenes/props/home/flower_cluster.tscn"
const POT_SCENE: String = "res://scenes/props/home/painted_pot.tscn"


func _new_bunting() -> Bunting:
	var bunting: Bunting = (load(BUNTING_SCENE) as PackedScene).instantiate() as Bunting
	bunting.start = Vector3(0.0, 4.0, 0.0)
	bunting.end = Vector3(6.0, 4.0, 0.0)
	bunting.sag = 0.6
	bunting.flag_count = 8
	add_child(bunting)
	auto_free(bunting)
	return bunting


func test_rope_is_tied_at_both_ends() -> void:
	var bunting: Bunting = _new_bunting()
	assert_vector(bunting.point_at(0.0)).is_equal_approx(bunting.start, Vector3.ONE * 0.001)
	assert_vector(bunting.point_at(1.0)).is_equal_approx(bunting.end, Vector3.ONE * 0.001)


func test_rope_sags_by_the_set_amount_in_the_middle() -> void:
	var bunting: Bunting = _new_bunting()
	assert_float(bunting.point_at(0.5).y).is_equal_approx(4.0 - 0.6, 0.001)
	# And it is lower in the middle than a quarter of the way along.
	assert_bool(bunting.point_at(0.5).y < bunting.point_at(0.25).y).is_true()


func test_no_sag_gives_a_straight_rope() -> void:
	var bunting: Bunting = _new_bunting()
	bunting.sag = 0.0
	assert_float(bunting.point_at(0.5).y).is_equal_approx(4.0, 0.001)


func test_one_triangle_per_flag() -> void:
	var bunting: Bunting = _new_bunting()
	var arrays: Array = bunting.drawn.mesh.surface_get_arrays(1)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	assert_int(verts.size()).is_equal(8 * 3)


func test_changing_the_flag_count_rebuilds_the_cloth() -> void:
	var bunting: Bunting = _new_bunting()
	bunting.flag_count = 12
	var verts: PackedVector3Array = bunting.drawn.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	assert_int(verts.size()).is_equal(12 * 3)


func test_same_seed_hangs_the_same_flags() -> void:
	var one: Bunting = _new_bunting()
	var two: Bunting = _new_bunting()
	var a: PackedVector3Array = one.drawn.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	var b: PackedVector3Array = two.drawn.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	assert_array(a).is_equal(b)


func test_flower_cluster_has_the_flowers_asked_for() -> void:
	for kind: int in FlowerCluster.Kind.values():
		var flowers: FlowerCluster = (load(FLOWERS_SCENE) as PackedScene).instantiate() \
				as FlowerCluster
		flowers.kind = kind as FlowerCluster.Kind
		flowers.count = 25
		flowers.follow_ground = false
		add_child(flowers)
		auto_free(flowers)
		assert_int(flowers.drawn.multimesh.instance_count).is_equal(25)
		assert_object(flowers.drawn.material_override).is_not_null()


func test_painted_pot_takes_its_paint() -> void:
	var pot: PaintedPot = (load(POT_SCENE) as PackedScene).instantiate() as PaintedPot
	pot.paint = Color(0.15, 0.42, 0.45)
	add_child(pot)
	auto_free(pot)
	var band: MeshInstance3D = pot.get_node("Band") as MeshInstance3D
	var material: StandardMaterial3D = band.material_override as StandardMaterial3D
	assert_bool(material.albedo_color.is_equal_approx(Color(0.15, 0.42, 0.45))).is_true()


func test_saving_a_painted_pot_keeps_its_turned_meshes_out() -> void:
	var pot: PaintedPot = (load(POT_SCENE) as PackedScene).instantiate() as PaintedPot
	add_child(pot)
	auto_free(pot)
	assert_object((pot.get_node("Body") as MeshInstance3D).mesh).is_not_null()
	var saved: PackedScene = PackedScene.new()
	saved.pack(pot)
	var again: Node = saved.instantiate()
	auto_free(again)
	assert_object(again.get_node_or_null("Body")).is_null()
