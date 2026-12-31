extends SceneTree
## Packs what leaf_spots.py worked out as a picture the game reads: a column a leaf, its place in
## the first row and the way it faces in the second (#1154).
##
##     godot_console --headless --path . -s tools/terrain/bay/lay_leaves.gd -- <spots.raw> <model folder>


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var spots: PackedFloat32Array = FileAccess.get_file_as_bytes(args[0]).to_float32_array()
	var count: int = spots.size() / 6
	var leaves: Image = Image.create_empty(count, 2, false, Image.FORMAT_RGBF)
	for i: int in count:
		leaves.set_pixel(i, 0, Color(spots[i * 6], spots[i * 6 + 1], spots[i * 6 + 2]))
		leaves.set_pixel(i, 1, Color(spots[i * 6 + 3], spots[i * 6 + 4], spots[i * 6 + 5]))
	var to: String = "res://assets/third_party/tripo/%s/leaves.res" % args[1]
	print("Leaves saved: ", error_string(ResourceSaver.save(leaves, to, ResourceSaver.FLAG_COMPRESS)))
	quit()
