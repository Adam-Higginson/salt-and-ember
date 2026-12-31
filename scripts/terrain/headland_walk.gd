@tool
extends IslandPath
## A foot-worn trail on ungraded pasture. Keep the ridge path's climb profile
## intact and bed only the decorative stones against the existing slope.

## Whether steps and flat stones are laid along it. Off where somebody has laid their own.
@export var laid_stones: bool = true


func _build() -> void:
	var walked: PathLine = line()
	var terrain: Terrain3D = ground()
	if walked == null or terrain == null:
		return
	var original: PackedVector4Array = walked.steps.duplicate()
	for i: int in walked.steps.size():
		var tread: Vector4 = walked.steps[i]
		tread.y = GroundSnap.height_or_sea(terrain, tread.x, tread.z) - 0.055
		walked.steps[i] = tread
	if not laid_stones:
		walked.steps.clear()
	super._build()
	walked.steps = original
	_wear(walked.points, terrain)


func _has_stepping_stones() -> bool:
	return laid_stones


func _wear(points: PackedVector3Array, terrain: Terrain3D) -> void:
	var marks: Node3D = Node3D.new()
	marks.name = "WornEarth"
	Unsaved.keep_in_world(self, marks)
	var earth: Texture2D = IslandGrime.blot_picture(Color("997454"), 0.93, 6.0)
	var since: float = 0.0
	for i: int in range(1, points.size()):
		var along: Vector3 = points[i] - points[i - 1]
		since += along.length()
		if since < 0.68:
			continue
		since = 0.0
		var at: Vector3 = points[i]
		at.y = GroundSnap.height_or_sea(terrain, at.x, at.z)
		var wear: Decal = Decal.new()
		wear.texture_albedo = earth
		wear.size = Vector3(1.47, 1.05, 2.68)
		wear.position = at
		wear.rotation.y = atan2(along.x, along.z)
		wear.cull_mask = 1
		wear.distance_fade_enabled = true
		wear.distance_fade_begin = 38.0
		wear.distance_fade_length = 12.0
		marks.add_child(wear)
