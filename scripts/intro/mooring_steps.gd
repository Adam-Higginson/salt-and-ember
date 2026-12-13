@tool
extends CollisionShape3D
## A walkable slope over the stepped stone courses. Keep the calculated
## points out of the saved island, just like the terrain's own slopes.


func _ready() -> void:
	var rings: PackedVector3Array = []
	for i: int in 20:
		var angle: float = TAU * i / 20.0
		var outwards: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		rings.append(outwards * 6.25 - Vector3.UP * 0.12)
		rings.append(outwards * 3.73 + Vector3.UP * 1.88)
	var steps: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	steps.points = rings
	shape = steps


func _validate_property(property: Dictionary) -> void:
	Unsaved.not_stored(property, [&"shape"])
