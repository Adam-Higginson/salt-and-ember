extends GameTestSuite
## Tests that the tool scripts which build a mesh onto their own node never let
## a save write it into the scene (#430): packing the node keeps its author
## inputs and none of what it built.


func test_a_chain_is_packed_without_its_links() -> void:
	var chain: HangingChain = HangingChain.new()
	chain.sag = 2.5
	_add(chain)
	assert_object(chain.multimesh).is_not_null()
	var stored: Dictionary[StringName, Variant] = _stored(chain)
	assert_bool(stored.has(&"multimesh")).is_false()
	assert_that(stored.get(&"sag")).is_equal(2.5)


func test_a_sea_skirt_is_packed_without_its_ring() -> void:
	var sea: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.subdivide_width = 9
	plane.subdivide_depth = 9
	sea.mesh = plane
	var skirt: SeaSkirt = SeaSkirt.new()
	skirt.rings = 12
	sea.add_child(skirt)
	_add(sea)
	assert_object(skirt.mesh).is_not_null()
	var stored: Dictionary[StringName, Variant] = _stored(skirt)
	for name: StringName in [&"mesh", &"material_override", &"extra_cull_margin"]:
		assert_bool(stored.has(name)).override_failure_message(
				"%s was saved" % name).is_false()
	assert_that(stored.get(&"rings")).is_equal(12)


func test_grass_is_packed_without_its_tufts() -> void:
	var grass: GrassPatch = GrassPatch.new()
	grass.shape = IslandShape.new()
	grass.count = 50
	_add(grass)
	assert_object(grass.multimesh).is_not_null()
	var stored: Dictionary[StringName, Variant] = _stored(grass)
	assert_bool(stored.has(&"multimesh")).is_false()
	assert_that(stored.get(&"count")).is_equal(50)


func test_sun_shafts_are_packed_without_their_shafts() -> void:
	var shafts: SunShafts = SunShafts.new()
	shafts.shape = IslandShape.new()
	shafts.count = 8
	_add(shafts)
	assert_object(shafts.multimesh).is_not_null()
	var stored: Dictionary[StringName, Variant] = _stored(shafts)
	assert_bool(stored.has(&"multimesh")).is_false()
	assert_that(stored.get(&"count")).is_equal(8)


func test_hills_are_packed_without_their_mesh() -> void:
	var hills: IslandBackdrop = IslandBackdrop.new()
	hills.ridges = 2
	_add(hills)
	assert_object(hills.mesh).is_not_null()
	var stored: Dictionary[StringName, Variant] = _stored(hills)
	assert_bool(stored.has(&"mesh")).is_false()
	assert_that(stored.get(&"ridges")).is_equal(2)


## What saving [param node] as a scene would write for the node itself, and
## nothing of it holds a generated mesh anywhere.
func _stored(node: Node) -> Dictionary[StringName, Variant]:
	var packed: PackedScene = PackedScene.new()
	assert_int(packed.pack(node)).is_equal(OK)
	var state: SceneState = packed.get_state()
	var found: Dictionary[StringName, Variant] = {}
	for index: int in state.get_node_property_count(0):
		var value: Variant = state.get_node_property_value(0, index)
		found[state.get_node_property_name(0, index)] = value
		assert_bool(value is ArrayMesh or value is MultiMesh).is_false()
	return found


func _add(node: Node) -> void:
	auto_free(node)
	add_child(node)
