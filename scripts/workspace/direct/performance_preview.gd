@tool
class_name PerformancePreview
extends Node
## Plays a character's performance (an animation such as Sitting_Idle) in the
## editor without touching the saved scene. A double of the character is built
## beside it, never owned by the scene (so it is never saved), the real one is
## hidden on the renderer only, and [method stop] removes the double and shows
## the real one again. Add this node outside the edited scene.
##
## A character is a [CharacterModel] (you and your twin), or a
## [ThirdPartyModel] with a [CrewAnimator] beside it (the crew), whose
## borrowed clips are added to the double as well.

## The library a crewmate's borrowed clips are added under on the double.
const BORROWED: StringName = &"borrowed"

var _double: Node3D = null
var _animator: AnimationPlayer = null
## What was hidden on the real character, to show again.
var _hidden: Array[VisualInstance3D] = []


## The character under [param person] that can be previewed: a CharacterModel
## or a ThirdPartyModel, whichever comes first, or [param person] itself. Null
## if there isn't one.
static func figure_in(person: Node) -> Node3D:
	if person is CharacterModel or person is ThirdPartyModel:
		return person as Node3D
	for child: Node in person.find_children("*", "Node3D", true, false):
		if child is CharacterModel:
			return child as Node3D
	for child: Node in person.find_children("*", "Node3D", true, false):
		if child is ThirdPartyModel:
			return child as Node3D
	return null


## Builds the double of [param figure] (see [method figure_in]) and hides the
## real one. Returns whether the double is showing (not without its art).
## [param animator] is the crewmate's CrewAnimator, for its borrowed clips.
func show_on(figure: Node3D, animator: Node = null) -> bool:
	stop()
	var parent: Node = figure.get_parent()
	if parent == null:
		return false
	if figure is CharacterModel:
		_double = _double_of_character(figure as CharacterModel)
	elif figure is ThirdPartyModel:
		_double = _double_of_model(figure as ThirdPartyModel)
	else:
		return false
	_double.name = "%sPreview" % figure.name
	parent.add_child(_double)
	# A CharacterModel's own _process walks or idles it, over whatever we play.
	# In the editor it is already off; this keeps it off anywhere.
	_double.set_process(false)
	# And it plays even where the real one's parent is frozen.
	_double.process_mode = Node.PROCESS_MODE_ALWAYS
	_double.transform = figure.transform
	_animator = _find_animator(_double)
	if _animator == null:
		stop()
		return false
	if animator != null:
		_borrow(animator)
	_hide(figure)
	return true


## The names of the performances the double can play, shortest form first.
func clips() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if _animator == null:
		return names
	for full: StringName in _animator.get_animation_list():
		var clip: String = String(full).get_slice("/", 1) if "/" in String(full) \
				else String(full)
		if clip != "RESET" and not names.has(clip):
			names.append(clip)
	names.sort()
	return names


## Plays [param clip] on the double, round and round if [param loop]. Call
## [method show_on] first. Returns whether it started.
func play(clip: StringName, loop: bool = true) -> bool:
	if _animator == null:
		return false
	var full: StringName = _full_name(clip)
	if full == &"":
		return false
	var animation: Animation = _animator.get_animation(full)
	# A copy, so the loop setting is never written onto a shared clip.
	var library_name: String = String(full).get_slice("/", 0) if "/" in String(full) else ""
	var own: Animation = animation.duplicate() as Animation
	own.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var preview: AnimationLibrary = _preview_library()
	var key: StringName = StringName("%s_%s" % [library_name, clip])
	if preview.has_animation(key):
		preview.remove_animation(key)
	preview.add_animation(key, own)
	_animator.play(StringName("preview/%s" % key))
	return true


## Whether a preview is showing.
func is_showing() -> bool:
	return is_instance_valid(_double)


## The double, or null.
func double_node() -> Node3D:
	return _double if is_instance_valid(_double) else null


## Removes the double and shows the real character again. Safe to call twice.
func stop() -> void:
	if is_instance_valid(_double):
		# The editor reports a null material if one goes before the mesh drawn
		# with it, so what the double draws with is held until it has gone.
		var held: Array[Resource] = _drawn_with(_double)
		_double.get_parent().remove_child(_double)
		_double.free()
		held.clear()
	_double = null
	_animator = null
	for mesh: VisualInstance3D in _hidden:
		if is_instance_valid(mesh):
			RenderingServer.instance_set_visible(mesh.get_instance(), mesh.is_visible_in_tree())
	_hidden.clear()


func _exit_tree() -> void:
	stop()


# A CharacterModel copying [param figure]'s settings, showing in the editor.
func _double_of_character(figure: CharacterModel) -> CharacterModel:
	var copy: CharacterModel = CharacterModel.new()
	_copy_settings(figure, copy)
	copy.editor_pose = &""
	copy.show_in_editor = true
	return copy


func _double_of_model(figure: ThirdPartyModel) -> ThirdPartyModel:
	var copy: ThirdPartyModel = ThirdPartyModel.new()
	_copy_settings(figure, copy)
	copy.stand_ins = []
	return copy


# Copies the exported settings that aren't pointers to other nodes, which
# belong to the real character.
func _copy_settings(from: Object, to: Object) -> void:
	for property: Dictionary in from.get_property_list():
		var usage: int = property["usage"]
		if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE):
			continue
		var key: StringName = property["name"]
		var value: Variant = from.get(key)
		if value is Node or key in [&"stand_ins", &"show_in_editor"]:
			continue
		to.set(key, value)


# The player that moves the double: a CharacterModel's, with its moves, or the
# model file's own.
func _find_animator(figure: Node3D) -> AnimationPlayer:
	var found: Array[Node] = figure.find_children("*", "AnimationPlayer", true, false)
	for node: Node in found:
		var player: AnimationPlayer = node as AnimationPlayer
		if player.has_animation_library(CharacterModel.LIBRARY):
			return player
	return found[0] as AnimationPlayer if not found.is_empty() else null


# Adds the crewmate's borrowed clips (walk and the others) to the double, under
# their own library so the model file's own is left alone.
func _borrow(animator: Node) -> void:
	# Read as properties: in the editor the CrewAnimator is a placeholder.
	var wanted: Dictionary = {}
	var walk: StringName = animator.get(&"walk_animation")
	var walk_from: String = animator.get(&"walk_animation_from")
	if walk != &"" and not walk_from.is_empty():
		wanted[walk] = walk_from
	var others: Dictionary = animator.get(&"borrowed")
	wanted.merge(others)
	var library: AnimationLibrary = AnimationLibrary.new()
	for clip: StringName in wanted:
		var spec: String = wanted[clip]
		var path: String = spec.get_slice("#", 0)
		if not ResourceLoader.exists(path):
			continue
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			continue
		var source: Node = scene.instantiate()
		var animation: Animation = CharacterModel.whole_clip(source, clip,
				spec.get_slice("#", 1) if "#" in spec else "")
		source.free()
		if animation != null:
			library.add_animation(clip, animation)
	_animator.add_animation_library(BORROWED, library)


# A library of our own on the double for the clips as we play them.
func _preview_library() -> AnimationLibrary:
	if not _animator.has_animation_library(&"preview"):
		_animator.add_animation_library(&"preview", AnimationLibrary.new())
	return _animator.get_animation_library(&"preview")


# [param clip] as the double's player names it, or &"".
func _full_name(clip: StringName) -> StringName:
	for library: StringName in [CharacterModel.LIBRARY, BORROWED, &""]:
		var full: StringName = StringName("%s/%s" % [library, clip]) if library != &"" else clip
		if _animator.has_animation(full):
			return full
	return &""


# The meshes and materials under [param figure].
func _drawn_with(figure: Node3D) -> Array[Resource]:
	var found: Array[Resource] = []
	for node: Node in figure.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		found.append_array([mesh.mesh, mesh.material_override, mesh.material_overlay])
		for surface: int in mesh.get_surface_override_material_count():
			found.append(mesh.get_surface_override_material(surface))
	return found


# Hides the real character on the renderer only, so the scene is untouched.
# Its stand-ins are only on screen while it hasn't its own model, and a
# ThirdPartyModel hides them on the renderer, so they must not be shown again.
func _hide(figure: Node3D) -> void:
	var meshes: Array[Node] = figure.find_children("*", "VisualInstance3D", true, false)
	var character: CharacterModel = figure as CharacterModel
	if character != null and character.character == null:
		meshes.append_array(character.stand_ins)
	var dressed: ThirdPartyModel = figure as ThirdPartyModel
	if dressed != null and dressed.model == null:
		meshes.append_array(dressed.stand_ins)
	for node: Node in meshes:
		var mesh: VisualInstance3D = node as VisualInstance3D
		if mesh != null:
			RenderingServer.instance_set_visible(mesh.get_instance(), false)
			_hidden.append(mesh)
