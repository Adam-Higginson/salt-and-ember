extends SceneTree
## Lays the Living Reef's seabed (#1143) on a COPY of the home island's ground. The island's own
## folder is only ever read. reef_shape.py works out the shape; this reads and writes the ground.
##
## Usage (Git Bash, from the project folder), with a scratch folder for OUT:
##   C:/Godot/godot_console.exe --headless --path . -s res://tools/terrain/lay_reef.gd -- dump OUT/ground.f32
##   py tools/terrain/reef/reef_shape.py OUT/ground.f32 OUT/reef.f32 OUT/map.png
##   C:/Godot/godot_console.exe --headless --path . -s res://tools/terrain/lay_reef.gd -- lay OUT/reef.f32
##   py tools/terrain/reef/surf_map.py OUT/reef.f32.bed OUT/surf.f32
##   C:/Godot/godot_console.exe --headless --path . -s res://tools/terrain/lay_reef.gd -- surf OUT/surf.f32

const HOME: String = "res://data/terrain/home_island"
const REEF: String = "res://data/terrain/home_reef"
const FROM: Vector2 = Vector2(-128.0, -128.0)
const COUNT: Vector2i = Vector2i(512, 768)
const STEP: float = 0.5
const ROCK: int = 1
const WET_ROCK: int = 2
const SHINGLE: int = 3
const SAND: int = 8
## Bed steeper than this (the up part of its normal) is bare rock.
const STEEP: float = 0.88
## Ground this high is the island's own, and keeps its paint.
const KEEP: float = -0.45


func _initialize() -> void:
	_run()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var ground: Terrain3D = Terrain3D.new()
	ground.vertex_spacing = STEP
	root.add_child(ground)
	ground.data_directory = HOME
	await process_frame
	if args[0] == "dump":
		_dump(ground, args[1])
	elif args[0] == "surf":
		_lay_surf(args[1])
	else:
		_lay(ground, args[1])
	quit()


func _dump(ground: Terrain3D, path: String) -> void:
	var heights: PackedFloat32Array = []
	for z: int in COUNT.y:
		for x: int in COUNT.x:
			heights.append(ground.data.get_height(_spot(x, z)))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(heights.to_byte_array())
	print("GROUND read: %d points" % heights.size())


func _lay(ground: Terrain3D, path: String) -> void:
	var bed: PackedFloat32Array = FileAccess.get_file_as_bytes(path).to_float32_array()
	var changed: int = 0
	for z: int in COUNT.y:
		for x: int in COUNT.x:
			var spot: Vector3 = _spot(x, z)
			var was: float = ground.data.get_height(spot)
			var now: float = bed[z * COUNT.x + x]
			if was >= KEEP or absf(now - was) < 0.005:
				continue
			ground.data.set_height(spot, now)
			_paint(ground.data, spot, now, _up(bed, x, z))
			changed += 1
	ground.data.update_maps()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REEF))
	ground.data.save_directory(REEF)
	var map: Image = Image.create_from_data(COUNT.x / 2, COUNT.y / 2, false, Image.FORMAT_RGF,
			FileAccess.get_file_as_bytes(path + ".bed"))
	ResourceSaver.save(map, ReefBed.MAP, ResourceSaver.FLAG_COMPRESS)
	print("REEF laid: %d points" % changed)


# The map of the waves coming in, from tools/terrain/reef/surf_map.py.
func _lay_surf(path: String) -> void:
	var map: Image = Image.create_from_data(COUNT.x / 2, COUNT.y / 2, false, Image.FORMAT_RGBAF,
			FileAccess.get_file_as_bytes(path))
	var wrong: int = ResourceSaver.save(map, ReefSurf.MAP, ResourceSaver.FLAG_COMPRESS)
	print("SURF laid: %d" % wrong)


# Sand lies where it's flat, thinning into rock as the bed steepens.
func _paint(data: Terrain3DData, spot: Vector3, height: float, up: float) -> void:
	var wander: float = 0.05 * sin(spot.x * 0.7 + sin(spot.z * 0.45) * 2.0)
	var bare: float = 1.0 - smoothstep(STEEP - 0.10, STEEP + 0.12, up + wander)
	var base: int = SAND if height > -26.0 else WET_ROCK
	IslandCurve.paint(data, spot.x, spot.z, base)
	data.set_control_overlay_id(spot, ROCK)
	data.set_control_blend(spot, bare)
	data.set_color(spot, Color.WHITE.lerp(Color(0.62, 0.56, 0.58), bare))
	data.set_roughness(spot, 0.5)


func _up(bed: PackedFloat32Array, x: int, z: int) -> float:
	var left: float = bed[z * COUNT.x + maxi(x - 1, 0)]
	var right: float = bed[z * COUNT.x + mini(x + 1, COUNT.x - 1)]
	var back: float = bed[maxi(z - 1, 0) * COUNT.x + x]
	var on: float = bed[mini(z + 1, COUNT.y - 1) * COUNT.x + x]
	return Vector3(left - right, 4.0 * STEP, back - on).normalized().y


func _spot(x: int, z: int) -> Vector3:
	return Vector3(FROM.x + x * STEP, 0.0, FROM.y + z * STEP)
