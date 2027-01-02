extends Node3D
## The high path out of the bay fades into a ribbon of worn turf at the net.
## World coordinates here, beyond the limits of the bay's painted terrain.
const Banks = preload("res://scripts/first_voyage/bay_planting.gd")
const TRACK: Array[Vector2] = [
	Vector2(-32.37, 94.67), Vector2(-30.57, 91.7), Vector2(-29.37, 90.48),
	Vector2(-28.0, 90.35), Vector2(-26.45, 90.78), Vector2(-24.26, 91.6),
	Vector2(-22.9, 91.86), Vector2(-21.14, 92.44), Vector2(-19.56, 93.35),
	Vector2(-18.4, 94.65), Vector2(-17.78, 96.4), Vector2(-17.56, 97.91)]
const SAND := 8
const DAPPLE: Texture2D = preload("res://assets/placeholder/greatwood/dapple.png")

var _gaps: Array[SpotLight3D] = []
var _bounce: Array[OmniLight3D] = []
var _terrain: Terrain3D


func wear_path(ground: Terrain3D) -> void:
	_terrain = ground
	_press(TRACK)
	_press(Banks.CLEARING_TURN)
	var uphill: Array[Vector2] = []
	for mark: Vector2 in Banks.WOOD_PATH:
		uphill.append(BayFrame.spot(mark.x, mark.y))
	_press(uphill)
	var data := ground.data
	for at: Vector2 in IslandCurve.vertices_in(ground, Rect2(-34, 88, 19, 12)):
		var gap := INF
		for i: int in range(1, TRACK.size()):
			var on_line := Geometry2D.get_closest_point_to_segment(at, TRACK[i - 1], TRACK[i])
			gap = minf(gap, at.distance_to(on_line))
		var worn := smoothstep(-32.0, -29.0, at.x)
		var grass := smoothstep(-25.0, -16.0, at.x)
		var edge := .95 - .4 * grass + .11 * sin(at.y * 3.5 + at.x)
		var weight := worn * (1.0 - smoothstep(edge - .32, edge + .39, gap))
		if weight < .01:
			continue
		var here := Vector3(at.x, 0, at.y)
		IslandCurve.paint(data, at.x, at.y, IslandGrass.GRASS)
		data.set_control_overlay_id(here, SAND)
		data.set_control_blend(here, weight * (1.0 - .22 * grass))
		data.set_color(here, Color(1, 1, 1, .5).lerp(Color(.83, .79, .71, .5), weight))


func _press(line: Array[Vector2]) -> void:
	var path := GrassPath.new()
	for point: Vector2 in line:
		path.points.append(Vector3(point.x, 0, point.y))
	path.width = 1.6
	path.edge_fade = .4
	path.ragged = 0
	path.tuft_chance = 0
	path.density_factor = .08
	path.height_factor = .12
	add_child(path)


## Use the lookout's pattern of sun through the oak. Both pools fade to
## nothing after sunset, leaving the two lanterns to guide the walk back.
func sunlight(sky: VoyageSky) -> void:
	_opening(Vector2(-52.8, 77.4), Vector3(3.3, 8, -4.3))
	_opening(Vector2(-41.15, 104.0), Vector3(6, 9.6, 4.5))
	var bend := Vector2(-34.55, 97.82)
	for point: Vector2 in [Vector2(-50.1, 78.7), bend, Vector2(-17.8, 97.1)]:
		var patch := SpotLight3D.new()
		patch.position = Vector3(point.x, GroundSnap.height_at(_terrain, point.x, point.y) + 3.4,
				point.y)
		patch.rotation.x = -PI * .5
		patch.spot_range = 5.5
		patch.spot_angle = 36.0 if point == bend else 26.0
		patch.shadow_enabled = true
		patch.light_projector = DAPPLE
		patch.distance_fade_enabled = true
		patch.distance_fade_begin = 12.0
		# Shadows are drawn again every frame, for the swaying leaves: no farther than they show (#1215).
		patch.distance_fade_shadow = 6.0
		patch.distance_fade_length = 5.0
		patch.spot_angle_attenuation = 1.65
		patch.spot_attenuation = .8
		patch.light_specular = 0
		patch.light_volumetric_fog_energy = 0
		add_child(patch)
		_gaps.append(patch)
	# Soft light reflected back off both banks. Keep it local to the walker.
	for point: Vector2 in [Vector2(-54.1, 76.3), Vector2(-48.8, 79.9),
			Vector2(-47.7, 105.8), Vector2(-40.7, 103.9), Vector2(-34.5, 97.6)]:
		var bounce := OmniLight3D.new()
		bounce.position = Vector3(point.x, GroundSnap.height_at(_terrain, point.x, point.y) + 2.95,
				point.y)
		bounce.omni_range = 6.8
		bounce.omni_attenuation = .65
		bounce.light_specular = 0
		bounce.light_volumetric_fog_energy = 0
		bounce.distance_fade_enabled = true
		bounce.distance_fade_begin = 19.0
		bounce.distance_fade_length = 7.0
		add_child(bounce)
		_bounce.append(bounce)
	sky.evening.applied.connect(_hour.bind(sky))
	_hour(sky)


func _opening(point: Vector2, offset: Vector3) -> void:
	var target := Vector3(point.x, GroundSnap.height_at(_terrain, point.x, point.y), point.y)
	var sun := SpotLight3D.new()
	sun.position = target + offset
	sun.basis = Basis.looking_at(-offset)
	sun.spot_range = offset.length() + 7.0
	sun.spot_angle = 32.0
	sun.spot_attenuation = .6
	sun.light_projector = DAPPLE
	sun.shadow_enabled = true
	sun.shadow_bias = .06
	sun.light_specular = .15
	sun.light_volumetric_fog_energy = 0.0
	sun.light_energy = 6.0
	sun.distance_fade_enabled = true
	sun.distance_fade_begin = 22.0
	sun.distance_fade_shadow = 10.0
	sun.distance_fade_length = 8.0
	# Register the projector with its final bounds to avoid stale culling pairs.
	add_child(sun)
	_gaps.append(sun)
	var shafts := CanopyShafts.new()
	shafts.position = target
	shafts.light = sun
	shafts.length = offset.length()
	shafts.energy = .021
	shafts.patches = PackedVector3Array([Vector3(-1, -.6, .6), Vector3(.8, .4, .9),
			Vector3(1.6, 0, .42), Vector3(-1.6, -.5, .32)])
	add_child(shafts)


func _hour(sky: VoyageSky) -> void:
	var low := 1.0 - smoothstep(.24, .76, sky.towards_light().y)
	for sun: SpotLight3D in _gaps:
		sun.light_color = Color("ffdfa0").lerp(Color("ffad57"), low)
		var energy := 4.4 if sun.spot_range > 6.0 else 19.0
		sun.light_energy = energy * (1.0 - sky.dark)
	for bounce: OmniLight3D in _bounce:
		bounce.light_color = Color("ffdf9f").lerp(Color("ffbe74"), low)
		bounce.light_energy = 1.74 * (1.0 - sky.dark)


## Tuck the trees into the shoulders and lower shelf. Leave the central
## fighting ground, the look at the stone and the eastern landing open.
static func extend_wood(trees: Array[Dictionary]) -> void:
	trees.append_array([
		{"tree": "twisted_tree_3", "pos": Vector3(-23.5, 0, 84.4), "yaw": 65.0, "scale": .85},
		{"tree": "twisted_tree_2", "pos": Vector3(-20.7, 0, 105.25), "yaw": 25.0, "scale": .68},
		{"tree": "twisted_tree_5", "pos": Vector3(-8.6, 0, 92.8), "yaw": -50.0, "scale": .88},
		{"tree": "twisted_tree_2", "pos": Vector3(-6, 0, 102), "yaw": 74.0, "scale": .88},
		{"tree": "twisted_tree_3", "pos": Vector3(-2, 0, 104), "yaw": 143.0, "scale": .72},
		{"tree": "twisted_tree_5", "pos": Vector3(-8, 0, 106), "yaw": -98.0, "scale": 1.06},
		{"tree": "twisted_tree_1", "pos": Vector3(-4, 0, 107), "yaw": -38.0, "scale": .8},
		{"tree": "twisted_tree_4", "pos": Vector3(-29, 0, 101), "yaw": 90.0, "scale": .64},
		{"tree": "twisted_tree_5", "pos": Vector3(-5, 0, 115), "yaw": 230.0, "scale": .82},
		{"tree": "twisted_tree_1", "pos": Vector3(-12, 0, 119), "yaw": -58.0, "scale": .87},
		{"tree": "twisted_tree_4", "pos": Vector3(-15, 0, 122), "yaw": -80.0, "scale": .73},
		{"tree": "twisted_tree_3", "pos": Vector3(-10, 0, 123), "yaw": 36.0, "scale": .6},

		# Flank the shrine and frame the net from the beach trail.
		{"tree": "twisted_tree_3", "pos": Vector3(-10.1, 0, 99.2), "yaw": 31.0, "scale": 0.93},
		{"tree": "twisted_tree_5", "pos": Vector3(-15.7, 0, 104.1), "yaw": 114.0, "scale": 0.75},
		{"tree": "twisted_tree_4", "pos": Vector3(-25.8, 0, 104.4), "yaw": -55.0, "scale": 1.1},
		{"tree": "twisted_tree_1", "pos": Vector3(-29.2, 0, 108.1), "yaw": 76.0, "scale": 1.27},
		{"tree": "twisted_tree_4", "pos": Vector3(-32.6, 0, 100.6), "yaw": -61.0, "scale": 1.12},
		{"tree": "twisted_tree_2", "pos": Vector3(-34.1, 0, 89.9), "yaw": 35.0, "scale": 1.08},
		{"tree": "twisted_tree_5", "pos": Vector3(-30.4, 0, 85.6), "yaw": 96.0, "scale": 0.84},
		{"tree": "twisted_tree_1", "pos": Vector3(-16.4, 0, 84.6), "yaw": -72.0, "scale": 0.69},
		# Overlapping crowns below the rim hide the drop to the sea.
		{"tree": "twisted_tree_4", "pos": Vector3(-35.1, 0, 107.8), "yaw": 61.0, "scale": 1.09},
		{"tree": "twisted_tree_2", "pos": Vector3(-32.1, 0, 111.6), "yaw": -83.0, "scale": 1.18},
		{"tree": "twisted_tree_3", "pos": Vector3(-28.6, 0, 112.6), "yaw": 4.0, "scale": 1.29},
		{"tree": "twisted_tree_4", "pos": Vector3(-23.8, 0, 112.9), "yaw": -73.0, "scale": 1.22},
		{"tree": "twisted_tree_1", "pos": Vector3(-19, 0, 112.9), "yaw": 127.0, "scale": 1.41},
		{"tree": "twisted_tree_2", "pos": Vector3(-14.1, 0, 111.9), "yaw": 12.0, "scale": 1.23},
		{"tree": "twisted_tree_3", "pos": Vector3(-9.3, 0, 111.3), "yaw": -49.0, "scale": 1.18},
		{"tree": "twisted_tree_4", "pos": Vector3(-4.2, 0, 110), "yaw": 88.0, "scale": 0.95},
		{"tree": "twisted_tree_1", "pos": Vector3(1.1, 0, 106), "yaw": 169.0, "scale": 1.12},
		{"tree": "twisted_tree_3", "pos": Vector3(-1.8, 0, 96.6), "yaw": 56.0, "scale": 1.08},
		{"tree": "twisted_tree_4", "pos": Vector3(-4.4, 0, 91.1), "yaw": -62.0, "scale": 0.95},
		{"tree": "twisted_tree_2", "pos": Vector3(-37.2, 0, 101.2), "yaw": 142.0, "scale": 1.4},
		{"tree": "twisted_tree_5", "pos": Vector3(-34, 0, 83.2), "yaw": 30.0, "scale": 1.1},
		# Young growth under the high branches.
		{"tree": "twisted_tree_1", "pos": Vector3(-31.8, 0, 106.5), "yaw": 150.0, "scale": 0.55},
		{"tree": "twisted_tree_5", "pos": Vector3(-22.6, 0, 107.3), "yaw": -48.0, "scale": 0.44},
		{"tree": "twisted_tree_2", "pos": Vector3(-17.8, 0, 108.2), "yaw": 54.0, "scale": 0.52},
		{"tree": "twisted_tree_3", "pos": Vector3(-9.1, 0, 102.1), "yaw": 28.0, "scale": 0.41},
		{"tree": "twisted_tree_1", "pos": Vector3(-6.4, 0, 96.7), "yaw": 16.0, "scale": 0.49},
		{"tree": "twisted_tree_4", "pos": Vector3(-32.1, 0, 87.5), "yaw": 82.0, "scale": 0.48},
		{"tree": "twisted_tree_3", "pos": Vector3(-27.9, 0, 84.9), "yaw": 125.0, "scale": 0.48},
		{"tree": "twisted_tree_3", "pos": Vector3(-34.2, 0, 103.9), "yaw": -24.0, "scale": 0.66},
	])
