@tool
class_name AudioLibrary
extends RefCounted
## The music and sounds the game can ask for by name: every [MusicTrack] in
## [constant MUSIC_FOLDER] and every [SoundClip] in [constant SOUND_FOLDER],
## named after its file.
##
## [code]@tool[/code] so the editor can list them. Nothing is cached here, so a
## file you've just saved shows at once.

## Where the music tracks live.
const MUSIC_FOLDER: String = "res://data/audio/music"
## Where the sounds live.
const SOUND_FOLDER: String = "res://data/audio/sounds"


## Every music track's id, in order.
static func music_ids() -> Array[StringName]:
	return _ids(MUSIC_FOLDER)


## Every sound's id, in order.
static func sound_ids() -> Array[StringName]:
	return _ids(SOUND_FOLDER)


## Whether there's a track called [param id].
static func has_music(id: StringName) -> bool:
	return ResourceLoader.exists(_path(MUSIC_FOLDER, id))


## Whether there's a sound called [param id].
static func has_sound(id: StringName) -> bool:
	return ResourceLoader.exists(_path(SOUND_FOLDER, id))


## The track called [param id], or null if there's none.
static func music(id: StringName) -> MusicTrack:
	if not has_music(id):
		return null
	return load(_path(MUSIC_FOLDER, id)) as MusicTrack


## The sound called [param id], or null if there's none.
static func sound(id: StringName) -> SoundClip:
	if not has_sound(id):
		return null
	return load(_path(SOUND_FOLDER, id)) as SoundClip


static func _path(folder: String, id: StringName) -> String:
	return "%s/%s.tres" % [folder, id]


# ResourceLoader lists a build's files by their own names, not the .remap ones.
static func _ids(folder: String) -> Array[StringName]:
	var ids: Array[StringName] = []
	var files: PackedStringArray = ResourceLoader.list_directory(folder)
	files.sort()
	for file: String in files:
		if file.ends_with(".tres"):
			ids.append(StringName(file.trim_suffix(".tres")))
	return ids
