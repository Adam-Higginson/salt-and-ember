class_name SceneArt
extends RefCounted
## Finds the art pack files a scene will ask for, before it's made.
##
## Scenes name third-party art by path (see [ThirdPartyModel]), so loading a
## scene doesn't load its art: each model would be read as its node comes in,
## with the game frozen while it is. This walks a loaded scene and everything
## it's built from, and lists those paths, so they can be read on other threads
## while a loading screen is up. Nothing is written down anywhere, so the list
## can't go out of date.
##
## Paths written in a script are only seen by [method everything_in], which takes in the
## constants of every script it meets, and the sounds too. That's more than a place
## needs to open, so it's for reading in the background, with time to spare (#974).
## Anything not seen loads as it always did, when it's wanted.
##
## To read them, [method start], ask [method is_done] each frame, and keep this until
## the scene has been made: it holds the files so they needn't be read again.

## Where the art packs are.
const THIRD_PARTY: String = "res://assets/third_party/"
## Where all the art is, ours too, which is mostly in the scenes already.
const ANY_ART: String = "res://assets/"
## The kinds of file worth reading ahead.
const KINDS: PackedStringArray = ["glb", "gltf", "fbx", "png", "jpg"]
## The kinds [method everything_in] reads as well.
const MORE_KINDS: PackedStringArray = ["ogg", "wav", "mp3", "res", "tres", "tscn"]

var _reading: PackedStringArray = []
var _held: Array[Resource] = []
var _asked: int = 0


## Every model and picture from the packs named in [param scene], the scenes
## inside it and the resources they use, once each.
static func named_in(scene: PackedScene) -> PackedStringArray:
	return _named_from(scene)


## All that [method named_in] lists, with the sounds, and what's named in the constants of
## the scripts in it.
static func everything_in(scene: PackedScene) -> PackedStringArray:
	return _named_from(scene, true)


## Every model and picture from the packs that [param place] and what's in it will ask
## for, before it's in the tree.
static func named_on(place: Node) -> PackedStringArray:
	return _named_from(place)


static func _named_from(first: Object, everything: bool = false) -> PackedStringArray:
	var kinds: PackedStringArray = KINDS + MORE_KINDS if everything else KINDS
	var found: Dictionary[String, bool] = {}
	var seen: Dictionary[Object, bool] = {}
	var waiting: Array[Object] = [first]
	while not waiting.is_empty():
		var next: Object = waiting.pop_back()
		if next == null or seen.has(next):
			continue
		seen[next] = true
		if next is Script:
			if everything:
				_look_in_constants(next as Script, kinds, found, waiting)
		elif next is PackedScene:
			_look_in_scene(next as PackedScene, kinds, found, waiting)
		elif next is Node:
			for child: Node in (next as Node).get_children():
				waiting.append(child)
			_look_in_scripted(next, kinds, found, waiting)
		elif next is Resource:
			_look_in_scripted(next, kinds, found, waiting)
	return PackedStringArray(found.keys())


## Starts reading [param files] on other threads. Any that aren't there are passed over.
func start(files: PackedStringArray) -> void:
	for file: String in files:
		if ResourceLoader.exists(file) and ResourceLoader.load_threaded_request(file) == OK:
			_reading.append(file)
	_asked = _reading.size()


## Takes in what has been read, and says whether that's everything.
func is_done() -> bool:
	for index: int in range(_reading.size() - 1, -1, -1):
		var file: String = _reading[index]
		if ResourceLoader.load_threaded_get_status(file) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_take(file)
			_reading.remove_at(index)
	return _reading.is_empty()


## How much has been read, from 0 to 1.
func progress() -> float:
	return 1.0 - float(_reading.size()) / maxi(_asked, 1)


## Waits for whatever is still being read: a quit mid-load must let it finish.
func finish() -> void:
	for file: String in _reading:
		_take(file)
	_reading.clear()


func _take(file: String) -> void:
	# One that couldn't be read is left for its node, which shows its stand-in.
	var resource: Resource = ResourceLoader.load_threaded_get(file)
	if resource != null:
		_held.append(resource)


static func _look_in_scene(scene: PackedScene, kinds: PackedStringArray,
		found: Dictionary[String, bool],
		waiting: Array[Object]) -> void:
	var state: SceneState = scene.get_state()
	for node: int in state.get_node_count():
		waiting.append(state.get_node_instance(node))
		for property: int in state.get_node_property_count(node):
			_look_at(state.get_node_property_value(node, property), kinds, found, waiting)


# Not the classes a script names: from any one of them you can get to all the others.
static func _look_in_constants(script: Script, kinds: PackedStringArray,
		found: Dictionary[String, bool], waiting: Array[Object]) -> void:
	waiting.append(script.get_base_script())
	var constants: Dictionary = script.get_script_constant_map()
	for name: StringName in constants:
		if not constants[name] is Script:
			_look_at(constants[name], kinds, found, waiting)


static func _look_in_scripted(thing: Object, kinds: PackedStringArray, found: Dictionary[String, bool],
		waiting: Array[Object]) -> void:
	# The engine's own kinds (meshes, textures) can't name a pack file, and
	# reading a mesh's properties copies all of it.
	if thing.get_script() == null:
		return
	waiting.append(thing.get_script())
	for property: Dictionary in thing.get_property_list():
		var usage: int = property["usage"]
		if usage & PROPERTY_USAGE_STORAGE:
			var name: StringName = property["name"]
			_look_at(thing.get(name), kinds, found, waiting)


static func _look_at(value: Variant, kinds: PackedStringArray, found: Dictionary[String, bool],
		waiting: Array[Object]) -> void:
	match typeof(value):
		TYPE_STRING:
			var text: String = value
			if text.begins_with(THIRD_PARTY if kinds.size() == KINDS.size() else ANY_ART):
				# CrewAnimator names one clip in a file after a "#".
				var file: String = text.get_slice("#", 0)
				if kinds.has(file.get_extension()):
					found[file] = true
		TYPE_OBJECT:
			if value is Resource:
				waiting.append(value)
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY:
			for item: Variant in value:
				_look_at(item, kinds, found, waiting)
		TYPE_DICTIONARY:
			var pairs: Dictionary = value
			for key: Variant in pairs:
				_look_at(pairs[key], kinds, found, waiting)
