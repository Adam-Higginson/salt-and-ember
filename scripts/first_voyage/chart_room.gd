extends "res://scripts/first_voyage/bay_joinery.gd"
## New pieces live in den coordinates. Keep the gap at the top of the stairs free.
const TwinsDenModel = preload("res://scripts/first_voyage/twins_den.gd")
const TABLE := "res://assets/third_party/tripo/twins_table/twins_table_light.fbx"
const BOX := "res://assets/third_party/tripo/sea_chest_tripo/sea_chest_tripo_light.fbx"
const DESK := Vector3(-0.06, 0.0, 0.59)
const TIN := Vector3(-0.73, 0.8, 0.7)
const RECIPE := Vector3(0.62, 0.8, 0.77)
var chart := Node3D.new()
var tin: Node3D
var recipe := Node3D.new()


func build() -> void:
	var den := get_parent() as TwinsDenModel
	den.glow.emission_energy_multiplier = 0.78
	var cup := den.get_node_or_null(^"CupNeat") as Node3D
	if cup != null:
		cup.position = Vector3(0.71, 0.87, 0.31)
	for child: Node in den.get_children():
		if child is OmniLight3D and (child as OmniLight3D).position.z < -1.0:
			(child as OmniLight3D).light_energy *= 0.5
	var table: ThirdPartyModel = art(TABLE, DESK, Vector3(1.98, 0.78, 0.96), 0)
	if not table.model:
		box(DESK + Vector3.UP * 0.735, Vector3(1.98, 0.09, 0.96), oak)
	solid(DESK + Vector3.UP * 0.38, Vector3(1.86, 0.76, 0.85))
	add_child(chart)
	var painting := ShaderMaterial.new()
	painting.shader = preload("res://shaders/twins_chart.gdshader")
	painting.set_shader_parameter("paper", (CHART as StandardMaterial3D).albedo_texture)
	box(Vector3.ZERO, Vector3(0.94, 0.007, 0.58), painting).reparent(chart, false)
	for side: int in [-1, 1]:
		var pin := Vector3(side * 0.43, 0, -0.245)
		rod(pin, pin + Vector3.UP * 0.024, 0.022, brass).reparent(chart, false)
	var case_model := art(BOX, TIN, Vector3(0.27, 0.15, 0.18), 0.12, Color("ffc77b"))
	tin = case_model
	if case_model.model == null:
		tin = box(TIN + Vector3.UP * 0.075, Vector3(0.27, 0.15, 0.18), brass)
	add_child(recipe)
	recipe.position = RECIPE
	recipe.rotation.y = -0.23
	box(Vector3.ZERO, Vector3(0.29, 0.052, 0.35), faded).reparent(recipe, false)
	box(Vector3.UP * 0.03, Vector3(0.31, 0.018, 0.37), sea).reparent(recipe, false)
	ring(Vector3.UP * 0.042, 0.068, 0.008, brass).reparent(recipe, false)
	var post := Vector3(1.21, 1.56, -1.48)
	rod(post, post + Vector3.BACK * 0.067, 0.069, bark)
	rod(post, post + Vector3.BACK * 0.16, 0.024, brass)
	rod(post + Vector3.BACK * 0.16, post + Vector3(0, 0.10, 0.24), 0.023, brass)


func arrange(hung: bool, packed: bool) -> void:
	tin.visible = not packed
	chart.position = Vector3(0.45, 1.02, -1.33) if hung else DESK + Vector3.UP * 0.803
	chart.rotation = Vector3(PI / 2, 0, -0.035) if hung else Vector3(0, 0.08, 0)
	chart.scale = Vector3(1.32, 1, 1.23) if hung else Vector3.ONE
