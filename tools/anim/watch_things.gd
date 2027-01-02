extends Node3D
## Turns tools/anim/watch_things.json (what the clip scripts say is in each hand, and when) into
## the three [WorkPropSet]s the game uses, and measures how high each of them lies in bed.
##
##     py tools/quiet/godot.py --path . --quit-after 900 res://tools/anim/watch_things.tscn
##
## Where a thing lies before it's picked up is where the hand is when it takes it. Needs the art.

const WHO: Array[String] = ["bram", "sarr", "wilf"]
const LATER: float = 1.0e6
## Taken from a pocket or the belt, so never seen lying anywhere.
const FROM_A_POCKET: PackedStringArray = ["spyglass", "rag", "flag", "compass", "ladle", "watch_cap", "log_book", "netting_needle"]
## Out of the way but for when it's in use: the net in a heap on the floor, the letter in on the table. When
## it's there and when it's in its place, in seconds into the first clip and the last, and how it lies there.
const HEAPS: Dictionary[String, Array] = {
	"Mend_Net_Seated": [Vector2(2.05, 2.78), Vector2(1.10, 0.48),
			Transform3D(Vector3(-1, 0, 0), Vector3(0, 0.06, 0), Vector3(0, 0, -0.8), Vector3(0, 0.004, -0.39)), 0.045],
	"Read_Letter": [Vector2(2.26, 2.62), Vector2(1.54, 1.19),
			Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, 0.765, -0.265)), 0.0],
}
## Done with the thing in hand from the first frame to the last, so it never lies anywhere either.
const NEVER_PUT_DOWN: PackedStringArray = ["Bench_Drink"]
const OUT: String = "res://data/characters/props/watch_%s.tres"
const SLEEPERS: String = "res://tools/props/watch_sleepers.json"
const HELD: String = "res://assets/placeholder/watch_props/"
## Cells of the height map over a bunk, along it from the head and across, in metres.
const CELL: float = 0.05


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var text: String = FileAccess.get_file_as_string("res://tools/anim/watch_things.json")
	var all: Dictionary = JSON.parse_string(text)
	var heights: Dictionary[String, Array] = {}
	DirAccess.make_dir_recursive_absolute("res://data/characters/props")
	for who: String in WHO:
		var person: CharacterModel = CharacterModel.new()
		person.parts_override = load("res://data/characters/cast/watch_%s.tres" % who) as CharacterParts
		add_child(person)
		for i: int in 5:
			await get_tree().process_frame
		var clips: Dictionary = all[who]
		var made: WorkPropSet = WorkPropSet.new()
		var found: Dictionary[String, WorkProp] = {}
		for clip: String in clips:
			var entries: Array = clips[clip]
			for entry: Dictionary in entries:
				var model: String = entry["thing"]
				var bone: String = entry["bone"]
				var rows: Array = entry["rows"]
				# Carried the same way by every clip of one job.
				var job: String = clip.trim_suffix("_Down").trim_suffix("_Up")
				var key: String = "%s %s %s" % [job, model, bone]
				if "watch_cap" in model:
					continue
				if not found.has(key):
					var new_one: WorkProp = WorkProp.new()
					new_one.model = model
					new_one.bone = bone
					found[key] = new_one
					made.things.append(new_one)
				var prop: WorkProp = found[key]
				var since: float = entry["since"]
				var until: float = minf(float(str(entry["until"])), LATER)
				prop.held[StringName(clip)] = Vector2(since, until)
				if not clip.ends_with("_Down") and not clip.ends_with("_Up"):
					prop.held_at = _seat(rows)
				if _is_pocketed(model) or job in NEVER_PUT_DOWN:
					continue
				if clip.ends_with("_Down"):
					prop.lies[StringName(clip)] = Vector2(-1.0, since)
				elif clip.ends_with("_Up"):
					prop.lies[StringName(clip)] = Vector2(until, LATER)
		for key: String in found:
			var prop: WorkProp = found[key]
			if prop.lies.is_empty():
				continue
			var job: String = key.get_slice(" ", 0)
			var when: Vector2 = prop.held[StringName(job + "_Down")]
			prop.lies_at = await _hand(person, StringName(job + "_Down"), when.x, prop)
			print(who, " ", key, " lies at ", prop.lies_at.origin)
			_heap(prop, job)
		for stays: Array in [["Sitting_Eat", "stew.glb", Transform3D(Basis.IDENTITY, Vector3(0, 0.752, -0.305))],
				# Its own ahead is +Z, and theirs is -Z.
				["Mend_Net_Seated", "lap_net.glb", Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3.ZERO)],
				# The others write at the desk, which has a ledger and ink of its own.
				["Write", "writing.glb", Transform3D(Basis.IDENTITY, Vector3(0, 0.752, 0))]]:
			var job: String = stays[0]
			if not clips.has(job) or (job == "Write" and who != "wilf"):
				continue
			var still: WorkProp = WorkProp.new()
			still.model = HELD + str(stays[1])
			still.lies_at = stays[2]
			for ending: String in ["_Down", "", "_Up"]:
				still.lies[StringName(job + ending)] = Vector2(-1.0, LATER)
			_heap(still, job)
			made.things.append(still)
		print(who, " saved ", _save(made, OUT % who))
		heights[who] = await _lying(person)
		person.queue_free()
		await get_tree().process_frame
	var file: FileAccess = FileAccess.open(SLEEPERS, FileAccess.WRITE)
	file.store_string(JSON.stringify(heights))
	file.close()
	get_tree().quit()


# As Godot writes it, and always with the same id, so that saving a scene doesn't change it.
func _save(made: WorkPropSet, path: String) -> Error:
	# Read from the file: Godot only knows the ids of files imported since they were written.
	var head: String = FileAccess.get_file_as_string(path).get_slice("\n", 0)
	var id: int = ResourceUID.text_to_id(head.get_slice(" uid=\"", 1).get_slice("\"", 0))
	var error: Error = ResourceSaver.save(made, path)
	if error == OK:
		error = ResourceSaver.set_uid(path, id if id != ResourceUID.INVALID_ID else ResourceUID.create_id())
	# Only the editor writes the scripts' own ids.
	var text: String = FileAccess.get_file_as_string(path)
	for script: Script in [made.get_script(), made.things[0].get_script()] as Array[Script]:
		var of: String = ResourceUID.id_to_text(ResourceLoader.get_resource_uid(script.resource_path))
		text = text.replace('type="Script" path="%s"' % script.resource_path,
				'type="Script" uid="%s" path="%s"' % [of, script.resource_path])
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return error


func _heap(prop: WorkProp, job: String) -> void:
	if not HEAPS.has(job):
		return
	var heap: Array = HEAPS[job]
	prop.comes[StringName(job + "_Down")] = heap[0]
	prop.comes[StringName(job + "_Up")] = heap[1]
	prop.heap = heap[2]
	prop.lifted = heap[3]


func _is_pocketed(model: String) -> bool:
	for thing: String in FROM_A_POCKET:
		if thing in model:
			return true
	return false


func _seat(rows: Array) -> Transform3D:
	var r: PackedFloat64Array = PackedFloat64Array(rows)
	return Transform3D(Basis(Vector3(r[0], r[4], r[8]), Vector3(r[1], r[5], r[9]),
			Vector3(r[2], r[6], r[10])), Vector3(r[3], r[7], r[11]))


func _hand(person: CharacterModel, clip: StringName, at: float, prop: WorkProp) -> Transform3D:
	person.hold(clip, at)
	await get_tree().process_frame
	var bones: Skeleton3D = person.skeleton
	var bone: Transform3D = bones.global_transform * bones.get_bone_global_pose(bones.find_bone(prop.bone))
	bone.basis = bone.basis.orthonormalized()
	return person.global_transform.affine_inverse() * bone * prop.held_at


# How high they reach above the floor of the bunk room over each cell of the bed, breathing in.
# Nought along is the middle of the bed, towards the feet, which are to +X.
func _lying(person: CharacterModel) -> Array:
	person.rotation.y = -PI / 2.0
	person.position = Vector3(0, 0.46, 0)
	var map: Dictionary[Vector2i, float] = {}
	for part: int in 6:
		person.hold(&"Sleep", person.clip_length(&"Sleep") * part / 6.0)
		await get_tree().process_frame
		await get_tree().process_frame
		for node: Node in person.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = node as MeshInstance3D
			if mesh.skin == null or not mesh.visible:
				continue
			var baked: ArrayMesh = mesh.bake_mesh_from_current_skeleton_pose()
			for surface: int in baked.get_surface_count():
				var points: PackedVector3Array = baked.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for point: Vector3 in points:
					var at: Vector3 = mesh.global_transform * point
					var cell: Vector2i = Vector2i(roundi(at.x / CELL), roundi(at.z / CELL))
					var so_far: float = map.get(cell, 0.0)
					map[cell] = maxf(so_far, at.y)
	var cells: Array = []
	for cell: Vector2i in map:
		if map[cell] > 0.47:
			cells.append([cell.x, cell.y, snappedf(map[cell], 0.001)])
	return cells
