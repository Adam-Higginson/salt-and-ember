class_name MapRegions
extends Resource
## Each anchor is a world X/Z point. The closest anchor owns the ground,
## including all the cliffs and shoreline between the walkable routes.

@export var anchors: Dictionary[String, PackedVector2Array] = {}


func region_at(at: Vector2i) -> String:
	var best: float = INF
	var owner: String = ""
	for region: String in anchors:
		for anchor: Vector2 in anchors[region]:
			var distance: float = anchor.distance_squared_to(Vector2(at))
			if distance < best:
				best = distance
				owner = region
	return owner
