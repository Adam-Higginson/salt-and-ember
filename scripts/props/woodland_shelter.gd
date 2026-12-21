extends Node3D
## The baked canvas and timber share one origin. Keep the simple shelter
## and all its finds playable when the private meshes aren't installed.

const FRAME: String = "res://assets/third_party/tripo/hideout_shell/hideout_shell.fbx"
const CLOTH: Array[String] = [
	"res://assets/third_party/tripo/hideout_shell/cloth_drape4/roof_long.glb",
	"res://assets/third_party/tripo/hideout_shell/cloth_drape4/roof_short.glb",
	"res://assets/third_party/tripo/hideout_shell/cloth_drape4/windbreak.glb",
]

@onready var _shelter: Node3D = $Shelter


func _ready() -> void:
	if not ResourceLoader.exists(FRAME):
		return
	for path: String in CLOTH:
		if not ResourceLoader.exists(path):
			return
	var beams: Node3D = (load(FRAME) as PackedScene).instantiate() as Node3D
	add_child(beams)
	# Drape 4 was baked against a ten-metre frame, centred at the foot of its posts.
	var bounds: AABB
	var local: Transform3D = global_transform.affine_inverse()
	for part: MeshInstance3D in beams.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = local * part.global_transform * part.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	if not bounds.has_volume():
		beams.queue_free()
		return
	var foot: Vector3 = bounds.get_center()
	foot.y = bounds.position.y
	var fit: Basis = Basis(Vector3.UP, -PI * 0.5) * (10.0 / bounds.size.x)
	beams.transform = Transform3D(fit, Vector3(0, -0.6, 2.1) - fit * foot) * beams.transform
	for path: String in CLOTH:
		var sheet: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		var linen: StandardMaterial3D = StandardMaterial3D.new()
		linen.albedo_texture = preload("res://assets/placeholder/textures/canvas.png")
		linen.albedo_color = Color("7595ae") if "windbreak" in path else Color("fff0cc")
		linen.cull_mode = BaseMaterial3D.CULL_DISABLED
		for mesh: MeshInstance3D in sheet.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = linen
		add_child(sheet)
	for part: String in ["RoofCanvas", "RoofPatch", "BackPostL", "BackPostR", "FrontPostR"]:
		(_shelter.get_node(part) as Node3D).hide()

