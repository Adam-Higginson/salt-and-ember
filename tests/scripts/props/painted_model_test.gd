extends GameTestSuite
## Tests for PaintedModel: our own models, shown with their painted coats.

const BOTTLED_SHIP: PackedScene = preload("res://scenes/prototype/dressing/bottled_ship.tscn")
const NET: PackedScene = preload("res://scenes/prototype/dressing/hung_net.tscn")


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
	var net: PaintedModel = _placed(NET)
	var parts: Array[MeshInstance3D] = _parts(net)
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
	var prop: PaintedModel = _placed(NET)
	prop.model = _placed(BOTTLED_SHIP).model
	assert_int(prop.get_child_count()).is_equal(1)
	prop.model = null
	assert_int(prop.get_child_count()).is_equal(0)


func test_only_a_model_out_in_the_wind_is_blown() -> void:
	var indoors: PaintedModel = _placed(NET)
	var outside: PaintedModel = NET.instantiate() as PaintedModel
	auto_free(outside)
	outside.wind = 1.0
	add_child(outside)
	assert_array(_winds(outside)).contains_exactly([1.0])
	# Coats are shared, so the one outside mustn't set the one indoors moving.
	assert_array(_winds(indoors)).contains_exactly([null])


func test_what_holds_a_net_up_stays_still() -> void:
	# The shader reads how far below its rope each corner hangs from the second UV.
	for part: MeshInstance3D in _parts(_placed(NET)):
		var loosest: float = 0.0
		for i: int in part.mesh.get_surface_count():
			var spare: PackedVector2Array = part.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV2]
			for corner: Vector2 in spare:
				loosest = maxf(loosest, absf(1.0 - corner.y))
		if part.name.begins_with("Pegs"):
			assert_float(loosest).is_equal_approx(0.0, 0.001)
		else:
			assert_float(loosest).is_greater(0.5)


# The different amounts of wind a model's coats take: null is a coat never given any.
func _winds(of: PaintedModel) -> Array[Variant]:
	var found: Array[Variant] = []
	for part: MeshInstance3D in _parts(of):
		for i: int in part.mesh.get_surface_count():
			var coat: ShaderMaterial = part.get_active_material(i) as ShaderMaterial
			var wind: Variant = coat.get_shader_parameter(&"wind_scale")
			if not found.has(wind):
				found.append(wind)
	return found
