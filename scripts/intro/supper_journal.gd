extends Node3D
## The twins have laid their book open towards the far side of the table.
const PASSAGE: Texture2D = preload("res://assets/journal/passage.png")
const GRAN: Texture2D = preload("res://assets/journal/gran_at_sea.png")
const HIDE: Material = preload("res://assets/placeholder/materials/leather.tres")


func _ready() -> void:
	position = Vector3(0.56, 0.78, 0.08)
	rotation.y = -0.08
	_block(Vector3(0.37, 0.009, 0.247), 0.0, HIDE)
	var paper: StandardMaterial3D = StandardMaterial3D.new()
	paper.albedo_color = Color("d8ae7e")
	_block(Vector3(0.354, 0.015, 0.235), 0.009, paper)
	_print(PASSAGE, Vector2(0.354, 0.235), Vector3(0, 0.0245, 0), 0.0)
	_print(GRAN, Vector2(0.129, 0.161), Vector3(-0.087, 0.026, 0.02), 0.12)


func _block(size: Vector3, base: float, surface: Material) -> void:
	var block: BoxMesh = BoxMesh.new()
	block.size = size
	block.material = surface
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = block
	part.position.y = base + size.y * 0.5
	add_child(part)


func _print(texture: Texture2D, size: Vector2, at: Vector3, angle: float) -> void:
	var paper: StandardMaterial3D = StandardMaterial3D.new()
	paper.albedo_texture = texture
	paper.roughness = 0.89
	paper.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	var sheet: QuadMesh = QuadMesh.new()
	sheet.size = size
	sheet.material = paper
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = sheet
	part.basis = Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP).rotated(Vector3.UP, angle)
	part.position = at
	add_child(part)
