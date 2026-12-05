class_name SeAudioTestFiles
extends RefCounted
## Throwaway conversations, tracks and sounds for the Audio area's tests, in a
## folder of this process's own.

## A recording that is in the repository, so CI has it.
const RECORDING: String = "res://assets/audio/intro/island_bells.mp3"
const CONVERSATION: String = "~ start\nfisher: Evening.\nfisher: Sit down.\n- Yes -> yes\n" \
		+ "- No -> yes\n\n~ yes\nfisher: Good.\n? home_met_fisher\nfisher: Again.\n"


## The folder, empty.
static func fresh() -> String:
	var folder: String = "user://audio_test%s_%d" % [
			OS.get_environment("TEST_SHARD"), OS.get_process_id()]
	remove(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	return folder


static func remove(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	for name: String in DirAccess.get_directories_at(folder):
		remove(folder.path_join(name))
	DirAccess.remove_absolute(folder)


static func write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## The open location's stand-in: a root with a timeline player in "clips" whose
## clip "arrive" is two seconds long. The test frees it.
static func location() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Here"
	var player: AnimationPlayer = AnimationPlayer.new()
	player.name = "Clips"
	root.add_child(player)
	player.owner = root
	player.add_to_group(SeTimelineSound.CLIPS)
	var clip: Animation = Animation.new()
	clip.length = 2.0
	var library: AnimationLibrary = AnimationLibrary.new()
	library.add_animation(&"arrive", clip)
	player.add_animation_library(&"", library)
	return root
