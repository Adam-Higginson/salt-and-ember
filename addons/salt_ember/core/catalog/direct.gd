@tool
class_name SeCatalogDirect
extends SeCatalogDomain
## What a location holds for directing it: shots, marks, the people in it, what
## each of them can perform, and its timelines (clips AnimationPlayers) with
## their moves. The open location is read from its live tree (so an unsaved
## shot shows); any other from its file's text (see [SeCatalogPlaces]).


## An animation on a clips AnimationPlayer: "motion over time", such as a
## push-in.
class Move extends RefCounted:
	## The name a script uses, as in [code]@play workshop_look[/code].
	var id: StringName
	var title: String
	## The AnimationPlayer's node path from the location's root.
	var player_path: String
	## How long it takes, in seconds.
	var length: float = 1.0
	var loops: bool = false


## An AnimationPlayer whose moves a script can play (group [code]clips[/code]).
class ClipPlayer extends RefCounted:
	## Its node path from the location's root.
	var path: String
	var title: String
	var moves: Array[Move] = []


## An animation a person can do, such as sitting down.
class PersonPerformance extends RefCounted:
	## The name [code]@anim[/code] plays it by.
	var id: StringName
	var title: String


static func of(catalog: SeCatalog) -> SeCatalogDirect:
	return catalog.domain(&"direct") as SeCatalogDirect


## The performances kept for a person depend on which location is open.
func location_changed(_path: String) -> void:
	clear()


func marks(location: String) -> Array[WorkspaceThing]:
	return _things(location, WorkspaceThing.MARKS_GROUP)


func shots(location: String) -> Array[WorkspaceThing]:
	return _things(location, WorkspaceThing.SHOTS_GROUP)


## Who is in [param location]: each thing's [member WorkspaceThing.id] is the
## speaker id a script uses, and its title what the player calls them.
func people(location: String) -> Array[WorkspaceThing]:
	var found: Array[WorkspaceThing] = []
	var story: SeCatalogStory = SeCatalogStory.of(owner())
	var root: Node = _live_root(location)
	if root != null:
		for node: Node in _all_nodes(root):
			if node.get_script() == null:
				continue
			var thing: WorkspaceThing = WorkspaceThing.from_node(node, root)
			if thing.kind == WorkspaceThing.PERSON:
				thing.title = story.person_name(StringName(thing.id))
				found.append(thing)
		return found
	for each: ScenePeople.Found in _people_in_file(location):
		found.append(WorkspaceThing.make(WorkspaceThing.PERSON, String(each.id),
				story.person_name(each.id), each.path))
	return found


## What the person [param person_id] in [param location] can do, by title. The
## first asking takes up to a few hundred milliseconds; the answer is kept.
## Empty where their art isn't (a fresh clone).
func performances(location: String, person_id: StringName) -> Array[PersonPerformance]:
	var key: StringName = StringName("performances:%s:%s" % [location, person_id])
	var kept: Array = cached(key, _read_performances.bind(location, person_id))
	var found: Array[PersonPerformance] = []
	found.assign(kept)
	return found


## Each clips AnimationPlayer of [param location], with its moves.
func clip_players(location: String) -> Array[ClipPlayer]:
	var found: Dictionary[String, ClipPlayer] = {}
	var root: Node = _live_root(location)
	if root != null:
		for node: Node in _nodes_in(root, WorkspaceThing.CLIPS_GROUP):
			var player: AnimationPlayer = node as AnimationPlayer
			if player == null:
				continue
			var path: String = String(root.get_path_to(player))
			var entry: ClipPlayer = _clip_player(found, path, String(player.name))
			for animation: String in player.get_animation_list():
				if animation.get_file() == "RESET":
					continue
				var clip: Animation = player.get_animation(animation)
				entry.moves.append(_move(animation, path, clip.length,
						clip.loop_mode != Animation.LOOP_NONE))
	else:
		var index: WorkspaceSceneIndex = SeCatalogPlaces.of(owner()).index_of(location)
		if index != null:
			for animation: String in index.moves:
				var path: String = index.moves[animation]
				var length: float = index.move_lengths.get(animation, 1.0)
				var loops: bool = index.move_loops.get(animation, false)
				var entry: ClipPlayer = _clip_player(found, path, path.get_file())
				entry.moves.append(_move(animation, path, length, loops))
	var players: Array[ClipPlayer] = []
	players.assign(found.values())
	return players


## Every move of every clips AnimationPlayer in [param location].
func moves(location: String) -> Array[Move]:
	var found: Array[Move] = []
	for player: ClipPlayer in clip_players(location):
		found.append_array(player.moves)
	return found


## Where the conversations that play in [param location] use [param name] with
## one of [param cues] (see [constant ScriptUses.SHOT_CUES] and the others).
func uses(location: String, cues: Dictionary[StringName, int], name: String) \
		-> Array[ScriptUses.Use]:
	var found: Array[ScriptUses.Use] = []
	var talks: Dictionary = cached(StringName("talks:" + location), _read_talks.bind(location))
	for id: StringName in talks:
		var text: String = talks[id]
		found.append_array(ScriptUses.in_text(id, text, cues, name))
	return found


# The text of each conversation that plays in [param location]: those one of its
# moments runs, and those whose every shot is one of its own.
func _read_talks(location: String) -> Dictionary:
	var run: PackedStringArray = PackedStringArray()
	var story: SeCatalogStory = SeCatalogStory.of(owner())
	for moment: SeCatalogStory.Moment in story.moments():
		if moment.scene == location and not moment.run.is_empty():
			run.append(moment.run.get_slice(".", 0))
	var here: PackedStringArray = PackedStringArray()
	for shot: WorkspaceThing in shots(location):
		here.append(shot.id)
	var found: Dictionary = {}
	for talk: SeCatalogStory.Talk in story.conversations():
		var text: String = FileAccess.get_file_as_string(talk.path)
		var wanted: PackedStringArray = ScriptUses.shot_names(text)
		var plays_here: bool = run.has(String(talk.id))
		if not plays_here and not wanted.is_empty():
			plays_here = Array(wanted).all(func(name: String) -> bool: return here.has(name))
		if plays_here:
			found[talk.id] = text
	return found


func _clip_player(found: Dictionary[String, ClipPlayer], path: String,
		node_name: String) -> ClipPlayer:
	if not found.has(path):
		var made: ClipPlayer = ClipPlayer.new()
		made.path = path
		made.title = WorkspaceNames.words(node_name)
		found[path] = made
	return found[path]


func _move(animation: String, player_path: String, length: float, loops: bool) -> Move:
	var move: Move = Move.new()
	move.id = StringName(animation)
	move.title = WorkspaceNames.words(animation.get_file())
	move.player_path = player_path
	move.length = length
	move.loops = loops
	return move


func _read_performances(location: String, person_id: StringName) -> Array:
	var names: PackedStringArray = PackedStringArray()
	var node: Node = _live_person(location, person_id)
	if node != null:
		names = PerformanceList.of(node)
	else:
		var changes: Array[ScenePeople.Change] = []
		for each: ScenePeople.Found in _people_in_file(location):
			if each.id == person_id:
				changes = ScenePeople.changes_to(each)
				break
		names = PerformanceList.of_scene(_scene_of(location, person_id), changes)
	var found: Array[PersonPerformance] = []
	for clip: String in names:
		var each: PersonPerformance = PersonPerformance.new()
		each.id = StringName(clip)
		each.title = WorkspaceNames.performance(StringName(clip))
		found.append(each)
	found.sort_custom(func(a: PersonPerformance, b: PersonPerformance) -> bool:
			return a.title.naturalnocasecmp_to(b.title) < 0)
	return found


func _live_person(location: String, person_id: StringName) -> Node:
	var root: Node = _live_root(location)
	if root == null:
		return null
	for thing: WorkspaceThing in people(location):
		if thing.id == String(person_id):
			return root.get_node_or_null(NodePath(thing.node_path))
	return null


# The scene file that is [param person_id], for someone whose location isn't
# open: the one the location puts in, else where such a person usually is.
func _scene_of(location: String, person_id: StringName) -> String:
	for each: ScenePeople.Found in _people_in_file(location):
		if each.id == person_id and not each.scene.is_empty():
			return each.scene
	if person_id == &"player":
		return "res://scenes/prototype/player.tscn"
	return "res://scenes/prototype/people/%s.tscn" % person_id


func _people_in_file(location: String) -> Array[ScenePeople.Found]:
	var kept: Array = cached(StringName("people:" + location), ScenePeople.of.bind(location))
	var found: Array[ScenePeople.Found] = []
	found.assign(kept)
	return found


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


# [param root] and every node below it, in tree order.
func _all_nodes(root: Node) -> Array[Node]:
	var found: Array[Node] = []
	var waiting: Array[Node] = [root]
	while not waiting.is_empty():
		var node: Node = waiting.pop_front()
		found.append(node)
		waiting.append_array(node.get_children())
	return found


# Every node below [param root] (itself included) that's in [param group].
func _nodes_in(root: Node, group: StringName) -> Array[Node]:
	var found: Array[Node] = []
	for node: Node in _all_nodes(root):
		if node.is_in_group(group):
			found.append(node)
	return found
