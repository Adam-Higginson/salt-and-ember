extends RefCounted
## The roof repair turns the pail over about its centre. Keep that pivot on
## the parent, independent of the origin of the imported model.

const PAIL := "res://assets/third_party/tripo/den_bucket/model.glb"
const CUP := "res://assets/third_party/tripo/den_mug/model.glb"


static func bucket() -> Node3D:
	return _vessel(PAIL, Vector3(0.39, 0.36, 0.43), -1.36)


static func mug() -> Node3D:
	return _vessel(CUP, Vector3(0.16, 0.16, 0.21), -1.52)


static func _vessel(path: String, size: Vector3, turn: float) -> Node3D:
	var pivot := Node3D.new()
	var art := ThirdPartyModel.new()
	art.path = path
	art.stretch = true
	art.fit_size = size
	art.position.y = -size.y * 0.5
	art.rotation.y = turn
	pivot.add_child(art)
	return pivot
