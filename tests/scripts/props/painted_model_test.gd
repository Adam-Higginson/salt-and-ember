extends GameTestSuite
## Tests for PaintedModel: our own models, shown with their painted coats.

const BOTTLED_SHIP: PackedScene = preload("res://scenes/prototype/dressing/bottled_ship.tscn")
const CRAB_POT: PackedScene = preload("res://scenes/props/home/crab_pot.tscn")


func _placed(scene: PackedScene) -> PaintedModel:
	var prop: PaintedModel = scene.instantiate() as PaintedModel
	auto_free(prop)
	add_child(prop)
	return prop


func _parts(of: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for node: Node in of.find_children("*", "MeshInstance3D", true, false):
		found.append(node as MeshInstance3D)
	return found


func test_every_part_is_painted() -> void:
	var pot: PaintedModel = _placed(CRAB_POT)
	var parts: Array[MeshInstance3D] = _parts(pot)
	assert_array(parts).is_not_empty()
	for part: MeshInstance3D in parts:
		for i: int in part.mesh.get_surface_count():
			assert_object(part.get_active_material(i)).is_instanceof(ShaderMaterial)


func test_a_part_can_have_a_material_of_its_own() -> void:
	var ship: PaintedModel = _placed(BOTTLED_SHIP)
	var glass: Material = ship.instead["ClearGlass"]
	var worn: int = 0
	for part: MeshInstance3D in _parts(ship):
		for i: int in part.mesh.get_surface_count():
			worn += 1 if part.get_active_material(i) == glass else 0
	assert_int(worn).is_equal(1)


func test_changing_the_model_leaves_only_the_new_one() -> void:
	var prop: PaintedModel = _placed(CRAB_POT)
	prop.model = _placed(BOTTLED_SHIP).model
	assert_int(prop.get_child_count()).is_equal(1)
	prop.model = null
	assert_int(prop.get_child_count()).is_equal(0)
