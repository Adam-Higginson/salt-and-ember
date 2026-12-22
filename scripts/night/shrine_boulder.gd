extends Node3D
## The great mossy stone in the wood: the one Gran used to bring the twins to
## (#818), and the one they sing to on the night the beacon goes out, its
## carving lit by the song. Without the art the old stand-in stays.

const MODEL: String = "res://assets/third_party/tripo/shrine_stone/shrine_stone.fbx"
const CARVING: String = "res://assets/third_party/tripo/shrine_stone/shrine_stone_carving_mask.png"
## The longest side, in metres.
const LENGTH: float = 4.4
## How brightly the carving burns when the whole song has been sung.
const FULL: float = 5.5

var _face: StandardMaterial3D


## Stands the stone where [param old] is, its foot on the ground at
## [param ground], and hides the old one's looks. Returns whether it could.
func raise(old: Node3D, ground: float) -> bool:
	if not ResourceLoader.exists(MODEL):
		return false
	var model: Node3D = (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child(model)
	var found: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if found.is_empty():
		model.queue_free()
		return false
	var rock: MeshInstance3D = found[0] as MeshInstance3D
	var bounds: AABB = global_transform.affine_inverse() * rock.global_transform * rock.get_aabb()
	var size: float = LENGTH / bounds.get_longest_axis_size()
	global_transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * size),
			Vector3(old.global_position.x, ground - 0.12 - bounds.position.y * size,
			old.global_position.z))
	_face = (rock.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	_face.metallic = 0.0
	_face.roughness = 1.0
	_face.albedo_color = Color(0.6, 0.62, 0.66)
	_face.emission_enabled = true
	_face.emission = Color("ffb04a")
	_face.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_face.emission_texture = load(CARVING) as Texture2D
	_face.emission_energy_multiplier = 0.0
	rock.material_override = _face
	rock.create_convex_collision()
	for part: Node in old.get_children(true):
		if part is MeshInstance3D:
			(part as MeshInstance3D).hide()
	return true


## Lights the carving: 0 dark, 1 the whole song.
func sing(level: float) -> void:
	if _face != null:
		_face.emission_energy_multiplier = FULL * level
