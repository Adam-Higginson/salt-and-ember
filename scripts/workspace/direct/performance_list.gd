@tool
class_name PerformanceList
extends RefCounted
## The names of the performances (animations) someone can do, as
## [code]@anim[/code] plays them. It asks [PerformancePreview] itself, so the
## list never offers one that can't be previewed. A person with no art to move
## (a fresh clone, CI) has none.


## The performances of the person at [param person], a node in the tree: their
## [CharacterModel] or [ThirdPartyModel], with a CrewAnimator's borrowed clips.
## Takes 10 to 150 ms the first time: it builds a double of them and removes it.
static func of(person: Node) -> PackedStringArray:
	var figure: Node3D = PerformancePreview.figure_in(person)
	if figure == null or not figure.is_inside_tree():
		return PackedStringArray()
	var preview: PerformancePreview = PerformancePreview.new()
	var names: PackedStringArray = PackedStringArray()
	if preview.show_on(figure, person.get_node_or_null(^"Animator")):
		names = preview.clips()
	preview.stop()
	preview.free()
	return names


## The same for the person whose scene is the file [param path], loaded for a
## moment out of sight and thrown away.
static func of_scene(path: String) -> PackedStringArray:
	if not ResourceLoader.exists(path):
		return PackedStringArray()
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return PackedStringArray()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var holder: Node3D = Node3D.new()
	holder.process_mode = Node.PROCESS_MODE_DISABLED
	holder.visible = false
	tree.root.add_child(holder)
	var person: Node = packed.instantiate()
	holder.add_child(person)
	var names: PackedStringArray = of(person)
	tree.root.remove_child(holder)
	holder.free()
	return names
