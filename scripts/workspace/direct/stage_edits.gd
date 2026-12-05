@tool
class_name StageEdits
extends RefCounted
## The changes the Direct area makes to the open scene: a new shot or mark, a
## shot set to your view, someone put at a mark, a new move. Each gives a
## [SceneChange] to perform (and undo), and changes nothing itself. Names come
## from a typed title; the title is kept on the node.

const SHOTS_PARENT: StringName = &"Shots"
const MARKS_PARENT: StringName = &"Marks"
## The AnimationPlayer made for the moves of a location with none of its own.
const OWN_MOVES: StringName = &"Moves"
## The story's clips library: new moves never go in it.
const SHARED_LIBRARY: String = "::AnimationLibrary_clips"
## Words a script reads as something else.
const RESERVED_SHOT_NAMES: PackedStringArray = ["free", "cut"]
const RESERVED_MARK_NAMES: PackedStringArray = ["home", "player", "lantern"]
## How long a new move takes, and how far a push-in comes, in seconds and metres.
const MOVE_SECONDS: float = 3.0
const PUSH_METRES: float = 1.0
## Where "Go there" looks from: this far in front of the mark, this high, at
## this height.
const VIEW_DISTANCE: float = 3.0
const VIEW_HEIGHT: float = 1.6
const VIEW_AIM: float = 1.0
## How far ahead a mark is put when the view meets nothing.
const MARK_AHEAD: float = 4.0


## The node name for a typed title: "Low and wide!" is [code]LowAndWide[/code],
## which a script calls [code]low_and_wide[/code]. "" if there's nothing in it.
static func node_name(title: String) -> String:
	var words: RegEx = RegEx.create_from_string("[\\p{L}\\p{N}]+")
	var joined: String = ""
	for found: RegExMatch in words.search_all(title):
		var word: String = found.get_string()
		joined += word.substr(0, 1).to_upper() + word.substr(1)
	return joined


## Why [param title] can't name a new shot or mark of [param root] (group
## [param group]), or "".
static func title_problem(root: Node, title: String, group: StringName) -> String:
	var made: String = node_name(title)
	var kind: String = "shot" if group == WorkspaceThing.SHOTS_GROUP else "mark"
	if made.is_empty() or made.left(1).is_valid_int():
		return "Give the %s a name that starts with a letter." % kind
	var script_name: String = made.to_snake_case()
	var reserved: PackedStringArray = RESERVED_SHOT_NAMES \
			if group == WorkspaceThing.SHOTS_GROUP else RESERVED_MARK_NAMES
	if reserved.has(script_name):
		return "A script already uses “%s” for something else. Pick another name." % script_name
	var parent: Node = root.get_node_or_null(NodePath(_parent_for(group)))
	if parent != null and parent.has_node(NodePath(made)):
		return "There's already something called “%s” here. Pick another name." \
				% WorkspaceNames.words(made)
	for node: Node in _tree_of(root):
		if node.is_in_group(group) and String(node.name).to_snake_case() == script_name:
			return "There's already a %s called “%s”. Pick another name." \
					% [kind, WorkspaceNames.words(made)]
	return ""


## A new [Camera3D] shot at [param view] (the world transform of the view), as
## wide as [param fov] degrees, up and down. Check [method title_problem] first.
static func new_shot(root: Node3D, title: String, view: Transform3D, fov: float) -> SceneChange:
	var camera: Camera3D = Camera3D.new()
	camera.fov = fov
	return _new_spot(root, camera, title, view, WorkspaceThing.SHOTS_GROUP)


## A new mark at [param at], a world transform (see [method mark_placement]).
static func new_mark(root: Node3D, title: String, at: Transform3D) -> SceneChange:
	return _new_spot(root, Marker3D.new(), title, at, WorkspaceThing.MARKS_GROUP)


## Moves [param shot] to see from [param view]. A Camera3D also takes
## [param fov], how wide up and down in degrees (0 keeps its own); a marker
## has no lens of its own to set.
static func set_to_view(shot: Node3D, view: Transform3D, title: String,
		fov: float = 0.0) -> SceneChange:
	var change: SceneChange = SceneChange.new("Set to my view: %s" % title)
	change.set_property(shot, &"transform", _local(shot, view), shot.transform)
	var lens: Camera3D = shot as Camera3D
	if lens != null and fov > 0.0:
		if lens.keep_aspect != Camera3D.KEEP_HEIGHT:
			change.set_property(lens, &"keep_aspect", Camera3D.KEEP_HEIGHT, lens.keep_aspect)
		change.set_property(lens, &"fov", fov, lens.fov)
	return change


## Why the person at [param node] can't be put somewhere in the scene owned by
## [param root], or "".
static func move_problem(node: Node, root: Node) -> String:
	if not node is Node3D:
		return "That isn't something that can stand anywhere."
	if _runs(node, ScenePeople.LANTERN_SCRIPT):
		return "The lantern follows you. A script sends him somewhere with @go."
	if node != root and node.owner != root:
		return "They're part of another scene here, so they can't be moved on their own."
	return ""


## Whether [param node] is you, the player.
static func is_player(node: Node) -> bool:
	return _runs(node, ScenePeople.PLAYER_SCRIPT)


## Stands [param person] on [param mark], facing the way it points, as
## [code]@place[/code] does in the game. You are only moved: your body never
## turns, just the model inside the player's own scene, which a location can't
## keep.
static func put_at_mark(person: Node3D, mark: Node3D, person_title: String,
		mark_title: String) -> SceneChange:
	var change: SceneChange = SceneChange.new(
			"Put %s at %s" % [person_title.to_lower(), mark_title.to_lower()])
	var stood: Transform3D = _local(person, mark.global_transform)
	if is_player(person):
		stood.basis = person.transform.basis
	change.set_property(person, &"transform", stood, person.transform)
	return change


## Where a new mark goes: where the view's middle meets something
## ([param hit], a point or null) or the floor, facing back towards you.
static func mark_placement(view: Transform3D, hit: Variant) -> Transform3D:
	var forward: Vector3 = -view.basis.z.normalized()
	var at: Vector3
	if hit is Vector3:
		at = hit
	elif forward.y < -0.01 and view.origin.y > 0.0:
		at = view.origin + forward * minf(view.origin.y / -forward.y, 50.0)
	else:
		at = view.origin + forward * MARK_AHEAD
		at.y = 0.0
	var back: Vector3 = _flat(view.origin - at, _flat(view.basis.z, Vector3.BACK))
	return Transform3D(Basis.looking_at(back, Vector3.UP), at)


## The view that looks at [param mark] from in front of it: "Go there".
static func mark_view(mark: Transform3D) -> Transform3D:
	var forward: Vector3 = _flat(-mark.basis.z, Vector3.FORWARD)
	var eye: Vector3 = mark.origin + forward * VIEW_DISTANCE + Vector3.UP * VIEW_HEIGHT
	var aim: Vector3 = mark.origin + Vector3.UP * VIEW_AIM
	return Transform3D(Basis.looking_at(aim - eye, Vector3.UP), eye)


## Where new moves go in [param root]: a clips AnimationPlayer of the scene's
## own whose library is its own, or null if one has to be made.
static func own_clip_player(root: Node) -> AnimationPlayer:
	for node: Node in _tree_of(root):
		var player: AnimationPlayer = node as AnimationPlayer
		if player == null or not player.is_in_group(WorkspaceThing.CLIPS_GROUP):
			continue
		if player != root and player.owner != root:
			continue
		if not player.has_animation_library(&""):
			return player
		if _is_own(player.get_animation_library(&""), root):
			return player
	return null


## Why [param title] can't name a new move, or "".
static func move_title_problem(root: Node, title: String) -> String:
	var id: String = node_name(title).to_snake_case()
	if id.is_empty() or id.left(1).is_valid_int():
		return "Give the move a name that starts with a letter."
	for node: Node in _tree_of(root):
		var player: AnimationPlayer = node as AnimationPlayer
		if player == null or not player.is_in_group(WorkspaceThing.CLIPS_GROUP):
			continue
		for animation: String in player.get_animation_list():
			if animation.get_file() == id or id == "reset":
				return "There's already a move called “%s”. Pick another name." \
						% WorkspaceNames.words(id)
	return ""


## The script name a move gets from [param title].
static func move_id(title: String) -> StringName:
	return StringName(node_name(title).to_snake_case())


## A new move called [param title] in the location's own library. With a
## [param shot] it starts as a push-in on it: forward over [constant
## MOVE_SECONDS]; without, it is empty, ready to key in the timeline.
static func new_move(root: Node3D, title: String, shot: Node3D = null) -> SceneChange:
	var id: StringName = move_id(title)
	var change: SceneChange = SceneChange.new("New move: %s" % title.strip_edges())
	var player: AnimationPlayer = own_clip_player(root)
	var made: bool = player == null
	if made:
		player = AnimationPlayer.new()
		player.name = _free_name(root, String(OWN_MOVES))
		player.add_to_group(WorkspaceThing.CLIPS_GROUP, true)
	# A new player's root node is its parent, which is the location's root.
	var base: Node = root if made else player.get_node_or_null(player.root_node)
	var animation: Animation = Animation.new()
	animation.resource_name = String(id)
	animation.length = MOVE_SECONDS
	if shot != null and base != null:
		_push_in(animation, base, shot)
	if made or not player.has_animation_library(&""):
		var library: AnimationLibrary = AnimationLibrary.new()
		library.add_animation(id, animation)
		if made:
			player.add_animation_library(&"", library)
			change.add_node(root, player, root)
		else:
			change.do_method(player, &"add_animation_library", [&"", library])
			change.undo_method(player, &"remove_animation_library", [&""])
	else:
		var own: AnimationLibrary = player.get_animation_library(&"")
		change.do_method(own, &"add_animation", [id, animation])
		change.undo_method(own, &"remove_animation", [id])
	return change


static func _new_spot(root: Node3D, spot: Node3D, title: String, at: Transform3D,
		group: StringName) -> SceneChange:
	var said: String = title.strip_edges()
	var kind: String = "shot" if group == WorkspaceThing.SHOTS_GROUP else "mark"
	var change: SceneChange = SceneChange.new("New %s: %s" % [kind, said])
	var parent_name: String = _parent_for(group)
	var parent: Node3D = root.get_node_or_null(NodePath(parent_name)) as Node3D
	var made_parent: bool = parent == null
	if made_parent:
		parent = Node3D.new()
		parent.name = _free_name(root, parent_name)
		change.add_node(root, parent, root)
	spot.name = node_name(title)
	spot.add_to_group(group, true)
	spot.set_meta(WorkspaceThing.TITLE_META, said)
	var above: Transform3D = root.global_transform if made_parent else parent.global_transform
	spot.transform = above.affine_inverse() * at
	change.add_node(parent, spot, root)
	change.added = spot
	return change


static func _parent_for(group: StringName) -> String:
	return String(SHOTS_PARENT if group == WorkspaceThing.SHOTS_GROUP else MARKS_PARENT)


static func _free_name(parent: Node, wanted: String) -> String:
	var tried: String = wanted
	var number: int = 2
	while parent.has_node(NodePath(tried)):
		tried = "%s%d" % [wanted, number]
		number += 1
	return tried


# Whether [param node] runs the script whose path ends in [param file].
static func _runs(node: Node, file: String) -> bool:
	var script: Script = node.get_script()
	return script != null and script.resource_path.ends_with(file)


# The local transform that puts [param node] where [param world] is, keeping its
# own scale.
static func _local(node: Node3D, world: Transform3D) -> Transform3D:
	var parent: Node3D = node.get_parent() as Node3D
	var above: Transform3D = parent.global_transform if parent != null else Transform3D.IDENTITY
	var scale: Vector3 = node.global_basis.get_scale()
	var target: Transform3D = Transform3D(
			world.basis.orthonormalized().scaled_local(scale), world.origin)
	return above.affine_inverse() * target


# [param direction] with no up or down in it, or [param fallback] if that's all
# it was.
static func _flat(direction: Vector3, fallback: Vector3) -> Vector3:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	return flat.normalized() if flat.length() > 0.001 else fallback


# Whether [param library] belongs to the scene [param root] alone: made in it,
# not saved as its own file, not another scene's and not the story's.
static func _is_own(library: AnimationLibrary, root: Node) -> bool:
	var path: String = library.resource_path
	if path.is_empty():
		return true
	if path.ends_with(SHARED_LIBRARY):
		return false
	return path.begins_with(root.scene_file_path + "::")


static func _push_in(animation: Animation, base: Node, shot: Node3D) -> void:
	var track: int = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath("%s:position" % base.get_path_to(shot)))
	animation.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
	var ahead: Vector3 = -shot.transform.basis.z.normalized()
	# The first key's transition eases both ends of the move.
	animation.track_insert_key(track, 0.0, shot.position, -1.6)
	animation.track_insert_key(track, animation.length, shot.position + ahead * PUSH_METRES)


# [param root] and every node below it.
static func _tree_of(root: Node) -> Array[Node]:
	var found: Array[Node] = []
	var waiting: Array[Node] = [root]
	while not waiting.is_empty():
		var node: Node = waiting.pop_front()
		found.append(node)
		waiting.append_array(node.get_children())
	return found
