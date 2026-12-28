extends SceneTree
## Packs what bay_shape.py wrote into the one file the bay loads: height in red, the ground's
## texture slot in green (255 for "by the slope", -1 for ground left as the island has it).
##
##   C:/Godot/godot_console.exe --headless --path . -s tools/terrain/bay/lay_bay.gd -- <folder>

const SIZE: int = 264
const OUT: String = "res://data/terrain/bay/bay_land.res"


func _initialize() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	var heights: PackedFloat32Array = _read(folder + "/bay_ground.raw")
	var slots: PackedFloat32Array = _read(folder + "/bay_paint.raw")
	var land: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGF)
	for i: int in SIZE * SIZE:
		land.set_pixel(i % SIZE, i / SIZE, Color(heights[i], slots[i], 0.0))
	print("Bay land saved: ", error_string(ResourceSaver.save(land, OUT, ResourceSaver.FLAG_COMPRESS)))
	quit()


func _read(path: String) -> PackedFloat32Array:
	return FileAccess.get_file_as_bytes(path).to_float32_array()
