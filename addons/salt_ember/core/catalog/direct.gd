@tool
class_name SeCatalogDirect
extends SeCatalogDomain
## What a location holds for directing it: marks, shots and moves. The open
## location is read from its live tree (so an unsaved shot shows); any other
## from its file's text (see [SeCatalogPlaces]).


## An animation on a clips AnimationPlayer: "motion over time", such as a
## push-in.
class Move extends RefCounted:
	## The name a script uses, as in [code]@play workshop_look[/code].
	var id: StringName
	var title: String
	## The AnimationPlayer's node path from the location's root.
	var player_path: String


static func of(catalog: SeCatalog) -> SeCatalogDirect:
	return catalog.domain(&"direct") as SeCatalogDirect


func marks(location: String) -> Array[WorkspaceThing]:
	return _things(location, WorkspaceThing.MARKS_GROUP)


func shots(location: String) -> Array[WorkspaceThing]:
	return _things(location, WorkspaceThing.SHOTS_GROUP)


func moves(location: String) -> Array[Move]:
	var found: Array[Move] = []
	var root: Node = _live_root(location)
	if root != null:
		for node: Node in _nodes_in(root, WorkspaceThing.CLIPS_GROUP):
			var player: AnimationPlayer = node as AnimationPlayer
			if player == null:
				continue
			for animation: String in player.get_animation_list():
				if animation != "RESET":
					found.append(_move(animation, String(root.get_path_to(player))))
	else:
		var index: WorkspaceSceneIndex = SeCatalogPlaces.of(owner()).index_of(location)
		if index != null:
			for animation: String in index.moves:
				found.append(_move(animation, index.moves[animation]))
	return found


func _move(animation: String, player_path: String) -> Move:
	var move: Move = Move.new()
	move.id = StringName(animation)
	move.title = WorkspaceNames.words(animation)
	move.player_path = player_path
	return move


func _things(location: String, group: StringName) -> Array[WorkspaceThing]:
	var found: Array[WorkspaceThing] = []
	var root: Node = _live_root(location)
	if root != null:
		for node: Node in _nodes_in(root, group):
			found.append(WorkspaceThing.from_node(node, root))
		return found
	var index: WorkspaceSceneIndex = SeCatalogPlaces.of(owner()).index_of(location)
	if index != null:
		found.assign(index.shots if group == WorkspaceThing.SHOTS_GROUP else index.marks)
	return found


# The edited scene's root, if it is [param location].
func _live_root(location: String) -> Node:
	var root: Node = owner().editor.edited_root()
	return root if root != null and root.scene_file_path == location else null


# Every node below [param root] (itself included) that's in [param group].
func _nodes_in(root: Node, group: StringName) -> Array[Node]:
	var found: Array[Node] = []
	var waiting: Array[Node] = [root]
	while not waiting.is_empty():
		var node: Node = waiting.pop_front()
		if node.is_in_group(group):
			found.append(node)
		waiting.append_array(node.get_children())
	return found
