class_name StateTrace
extends Node
## Writes down what the game is doing on every physics tick (#599): where
## everyone and everything that moves is, how fast, what they're bumping into,
## what's being said and carried, and what the story remembers. One line of
## JSON a tick, so two runs can be compared without looking at a picture (see
## [TraceCompare]).
##
## Give it a scene that's in the tree, add it to the tree, and it records until
## freed. It records after everything else has had its turn in the tick. If the
## game changes scenes, it follows the new one; a tick with no scene has no
## nodes.

## Runs after every other node's [method Node._physics_process].
const LAST: int = 1 << 20

## The scene to record.
var subject: Node = null
## Stops writing after this many ticks; 0 records until freed.
var limit: int = 0

var _file: FileAccess = null
var _tick: int = 0
var _watched: Array[Node] = []
var _stale: bool = true


func _init() -> void:
	process_physics_priority = LAST
	process_mode = Node.PROCESS_MODE_ALWAYS


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_tree_changed)
	get_tree().node_removed.connect(_on_tree_changed)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_tree_changed)
	get_tree().node_removed.disconnect(_on_tree_changed)
	close()


func _physics_process(_delta: float) -> void:
	if _file == null or (limit > 0 and _tick >= limit):
		return
	if not is_instance_valid(subject) or not subject.is_inside_tree():
		subject = get_tree().current_scene
		_stale = true
	if _stale:
		_stale = false
		_watched.clear()
		if subject != null:
			_gather(subject)
	var nodes: Dictionary = {}
	for node: Node in _watched:
		if is_instance_valid(node) and node.is_inside_tree():
			nodes[_path_of(node)] = state_of(node)
	_file.store_line(to_line({"tick": _tick,
			"scene": "" if subject == null else subject.scene_file_path,
			"nodes": nodes, "story": Game.dialogue.to_dict()}))
	_tick += 1


## Starts writing [param of] to [param path], with [param header] as the first
## line. Returns false if the file can't be made.
func open(of: Node, path: String, header: Dictionary = {}) -> bool:
	subject = of
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		return false
	_file.store_line(to_line(header))
	return true


## How many ticks have been written.
func ticks_written() -> int:
	return _tick


## Finishes the file.
func close() -> void:
	if _file != null:
		_file.close()
		_file = null


## One line of the file: keys in order and numbers in full, so equal states
## make equal lines.
static func to_line(data: Dictionary) -> String:
	return JSON.stringify(data, "", true, true)


## What's worth knowing about [param node] now, or nothing if it's of no
## interest.
static func state_of(node: Node) -> Dictionary:
	var state: Dictionary = {}
	if node is Node3D and _moves(node):
		var spatial: Node3D = node as Node3D
		state["position"] = _list(spatial.global_position)
		state["rotation"] = _list(spatial.global_rotation)
	if node is CharacterBody3D:
		var body: CharacterBody3D = node as CharacterBody3D
		state["velocity"] = _list(body.velocity)
		state["on_floor"] = body.is_on_floor()
		state["on_wall"] = body.is_on_wall()
		var hit: PackedStringArray = PackedStringArray()
		for i: int in body.get_slide_collision_count():
			var other: Node = body.get_slide_collision(i).get_collider() as Node
			if other != null:
				hit.append(String(other.name))
		state["hits"] = hit
	elif node is RigidBody3D:
		var rigid: RigidBody3D = node as RigidBody3D
		state["velocity"] = _list(rigid.linear_velocity)
		state["spin"] = _list(rigid.angular_velocity)
	if node is Player3D:
		var player: Player3D = node as Player3D
		state["controls"] = player.controls_enabled
		state.merge(carried_by(player.toolbar))
	if node is Islander:
		var islander: Islander = node as Islander
		state["place"] = islander.place
		state["wait_left"] = islander.wait_left
	elif node is PersonWalker:
		var walker: PersonWalker = node as PersonWalker
		state["walking"] = walker.is_walking
		state["waiting"] = walker.is_waiting
	elif node is InteractionDetector3D:
		var detector: InteractionDetector3D = node as InteractionDetector3D
		var focus: Node = detector.focused if is_instance_valid(detector.focused) else null
		state["focused"] = "" if focus == null else String(focus.get_parent().name)
		state["prompt"] = detector.interact_prompt()
	elif node is Conversation:
		var talk: Conversation = node as Conversation
		state["active"] = talk.is_active()
		state["cutscene"] = talk.is_cutscene()
		state["section"] = String(talk.section())
		state["line"] = talk.line_number()
		state["text"] = talk.shown_text()
	elif node is Speaker:
		state["saying"] = (node as Speaker).saying
	elif node is LeapingFish:
		var fish: Array = []
		for at: Vector3 in (node as LeapingFish).fish_positions():
			fish.append(_list(at))
		state["fish"] = fish
	elif node is Flicker:
		state["energy"] = (node as Flicker).light_energy
	return state


## What [param toolbar] holds, slot by slot, which slot is selected and what is
## slung on the back.
static func carried_by(toolbar: Toolbar) -> Dictionary:
	var slots: PackedStringArray = PackedStringArray()
	for index: int in Toolbar.SLOT_COUNT:
		var item: ItemInstance = toolbar.get_item(index)
		var tool: HandTool = toolbar.get_tool(index)
		if item != null:
			slots.append(String(item.item.id))
		else:
			slots.append("" if tool == null else String(tool.id))
	var pan: ItemInstance = toolbar.off_hand
	return {"carried": slots, "selected": toolbar.selected_index,
			"on_back": "" if pan == null else String(pan.item.id)}


# Whether [param node]'s place is part of what's going on: bodies that move,
# the camera in use, and whoever a walker walks.
static func _moves(node: Node) -> bool:
	if node is CharacterBody3D or node is RigidBody3D or node is AnimatableBody3D:
		return true
	if node is Camera3D:
		return (node as Camera3D).current
	for child: Node in node.get_children():
		if child is PersonWalker:
			return true
	return false


# Everything that might have something to say, whether or not it has yet.
func _gather(node: Node) -> void:
	if node is CharacterBody3D or node is RigidBody3D or node is AnimatableBody3D \
			or node is Camera3D or node is PersonWalker or node is Islander \
			or node is InteractionDetector3D or node is Conversation or node is Speaker \
			or node is LeapingFish or node is Flicker or _moves(node):
		_watched.append(node)
	for child: Node in node.get_children():
		_gather(child)


func _path_of(node: Node) -> String:
	return Seeding.key_of(node, &"").trim_prefix(":")


func _on_tree_changed(_node: Node) -> void:
	_stale = true


static func _list(of: Vector3) -> Array:
	return [of.x, of.y, of.z]
