extends GameTestSuite
## LastLight shows the twin twice: cheering on the jetty once they are seen, and later
## with Nell in the desperate shot. Nothing of the first may carry into the second.

const Shot := preload("res://scripts/intro/last_light.gd")


func test_the_cheer_leaves_nothing_behind_for_the_next_shot() -> void:
	var stage: Node3D = auto_free(Node3D.new())
	add_child(stage)
	var far: Node3D = Node3D.new()
	for part: String in ["Body", "Lamp"]:
		var node: Node3D = Node3D.new()
		node.name = part
		far.add_child(node)
	var halo: Node3D = Node3D.new()
	halo.name = "Halo"
	far.get_node(^"Lamp").add_child(halo)
	var spot: Marker3D = Marker3D.new()
	var view: Camera3D = Camera3D.new()
	var light: Shot = Shot.new()
	for node: Node in [far, spot, view, light]:
		stage.add_child(node)
	light.setup(far, spot, view)

	light.ready_clem()
	var twin: Node3D = light.get("_clem")
	var seen: Dictionary[GeometryInstance3D, int] = _layers(twin)
	light.stand_ready()
	light.ready_nell()
	light.raise_lamp(&"smile", &"Lamp_Cheer")
	for part: GeometryInstance3D in seen:
		assert_int(part.layers).is_equal(seen[part])
	light.from_the_boat()

	light.ready_clem()
	light.nell_stands_by()
	var again: Node3D = light.get("_clem")
	assert_object(again).is_not_same(twin)
	var nell: Node3D = light.get("_nell")
	var reaching: CharacterModel = (nell.get_node(^"Animator") as CrewAnimator).character
	assert_object(reaching.reach_for).is_not_null()
	assert_vector(reaching.reach_for.global_position) \
			.is_equal_approx(again.global_position + Shot.SHOULDER, Vector3.ONE * 0.001)


func _layers(body: Node3D) -> Dictionary[GeometryInstance3D, int]:
	var found: Dictionary[GeometryInstance3D, int] = {}
	for part: Node in body.find_children("*", "GeometryInstance3D", true, false):
		var seen: GeometryInstance3D = part as GeometryInstance3D
		found[seen] = seen.layers
	return found
