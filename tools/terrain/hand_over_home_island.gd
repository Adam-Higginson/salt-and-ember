extends SceneTree
## Hands the home island over to hand-editing (#317). Run once, after the
## last build of its terrain (tools/terrain/build_home_island.gd):
##   godot_console.exe --headless --path . --script tools/terrain/hand_over_home_island.gd
## It needs the art (assets/third_party), to measure the models.
##
## What it does:
## - Makes one small scene for each tree, rock and cliff model under
##   scenes/props/home/nature/ (an [IslandPiece] with its model's path).
## - Puts every tree, sapling, landmark tree, loose rock, boulder, cliff piece
##   and prop of the plan ([IslandPlan]) into scenes/props/home/home_island.tscn
##   as real nodes, where [IslandPlants] drew it, under Objects/Trees, Rocks,
##   Cliffs (one group for each formation; lone pieces loose) and Props. Each of those is a
##   Terrain3DObjects node, so its children follow the ground.
## - Moves the buildings (cottages, jetty, mooring, lamps, bells, the boat's
##   wall) out of home waters into the island's scene, so they show while it
##   is edited. Home waters' own file is changed to match by hand, not here.
## - Notes in the plan how far over the ground each spot stood, for the
##   scatter still drawn from it.
## - Turns on the terrain's collision in the editor, for snap-to-floor.
##
## It refuses to run twice: the island scene would get everything again.

const ISLAND: String = "res://scenes/props/home/home_island.tscn"
const HOME_WATERS: String = "res://scenes/prototype/intro/home_waters.tscn"
const PIECES: String = "res://scenes/props/home/nature"
const OBJECTS: Script = preload("res://addons/terrain_3d/utils/terrain_3d_objects.gd")
const PIECE: Script = preload("res://scripts/terrain/island_piece.gd")
## Terrain3D's "Full / Editor" collision: the whole island, in the editor too.
const COLLISION_IN_EDITOR: int = 4
## Loose rocks aren't drawn beyond this (as [constant IslandPlants.SCRUB_RANGE]).
const ROCK_RANGE: float = 150.0

var _scenes: Dictionary[String, PackedScene] = {}
var _counts: Dictionary[String, int] = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not IslandModelStore.has_art:
		_fail("the art isn't here (assets/third_party)")
		return
	var island: Node3D = (load(ISLAND) as PackedScene).instantiate(
			PackedScene.GEN_EDIT_STATE_MAIN) as Node3D
	if island.has_node(^"Objects"):
		_fail("%s already has its Objects: the handover has been done" % ISLAND)
		return
	var plan: IslandPlan = IslandPlan.load_baked()
	if plan == null:
		_fail("there is no plan (%s): build the island first" % IslandPlan.PATH)
		return
	var spots: Array[IslandPlanner.Spot] = plan.spots()
	# A terrain of its own to read heights from; the island being written
	# never enters the tree, so nothing in it runs or changes itself.
	var ground: Terrain3D = Terrain3D.new()
	ground.vertex_spacing = (island.get_node(^"Terrain") as Terrain3D).vertex_spacing
	ground.data_directory = (island.get_node(^"Terrain") as Terrain3D).data_directory
	root.add_child(ground)
	await process_frame

	DirAccess.make_dir_recursive_absolute(PIECES)
	var objects: Node3D = _folder(island, island, "Objects", false)
	var trees: Node3D = _folder(objects, island, "Trees", true)
	var rocks: Node3D = _folder(objects, island, "Rocks", true)
	var cliffs: Node3D = _folder(objects, island, "Cliffs", true)
	var props: Node3D = _folder(objects, island, "Props", true)
	var formations: Dictionary[int, Node3D] = {}
	var members: Dictionary[int, Array] = {}
	var made: Dictionary[int, int] = {}
	for spot: IslandPlanner.Spot in spots:
		var parent: Node3D = null
		match spot.kind:
			IslandPlanner.Kind.TREE, IslandPlanner.Kind.SAPLING, IslandPlanner.Kind.LANDMARK:
				parent = trees
			IslandPlanner.Kind.ROCK, IslandPlanner.Kind.BOULDER:
				parent = rocks
			IslandPlanner.Kind.CLIFF when spot.formation < 0:
				# A piece on its own (rock in a path's bank): no group.
				parent = cliffs
			IslandPlanner.Kind.CLIFF:
				if not formations.has(spot.formation):
					formations[spot.formation] = _folder(cliffs, island,
							"Formation%02d" % spot.formation, false)
					var fresh: Array[Node3D] = []
					members[spot.formation] = fresh
				parent = formations[spot.formation]
			IslandPlanner.Kind.PROP:
				_prop(spot, props, island, ground)
				made[spot.kind] = _plus(made, spot.kind)
				continue
			_:
				continue
		var info: IslandModelStore.Info = IslandModelStore.info(spot.model)
		if info == null:
			_fail("no model at %s" % spot.model)
			return
		var piece: IslandPiece = _piece_scene(spot, info).instantiate(
				PackedScene.GEN_EDIT_STATE_INSTANCE) as IslandPiece
		piece.name = _numbered(piece.name)
		parent.add_child(piece)
		piece.owner = island
		piece.transform = IslandPlants.transform_for(spot, info)
		if info.fit != Vector3.ZERO:
			piece.foot_offset = spot.ground - piece.transform.origin.y
			piece.on_the_ground = not spot.ledge
		if spot.kind == IslandPlanner.Kind.CLIFF and spot.formation >= 0:
			(members[spot.formation] as Array[Node3D]).append(piece)
		made[spot.kind] = _plus(made, spot.kind)
	# Each formation's group sits in the middle of its pieces, so it is found
	# where its rock is and follows the ground there.
	for formation: int in formations:
		var pieces: Array[Node3D] = members[formation]
		var middle: Vector3 = Vector3.ZERO
		for piece: Node3D in pieces:
			middle += piece.position / pieces.size()
		formations[formation].position = middle
		for piece: Node3D in pieces:
			piece.position -= middle

	_move_the_buildings(island)
	(island.get_node(^"Terrain") as Terrain3D).set(&"collision_mode", COLLISION_IN_EDITOR)

	plan.lifts.resize(spots.size())
	for i: int in spots.size():
		var at: Vector3 = spots[i].position
		plan.lifts[i] = at.y - GroundSnap.height_at(ground, at.x, at.z)
	var saved_plan: Error = ResourceSaver.save(plan, IslandPlan.PATH)

	var packed: PackedScene = PackedScene.new()
	var packed_ok: Error = packed.pack(island)
	var saved: Error = ResourceSaver.save(packed, ISLAND)
	var kinds: PackedStringArray = IslandPlanner.Kind.keys()
	for kind: int in made:
		print("HAND_OVER %s: %d" % [kinds[kind], made[kind]])
	print("HAND_OVER formations %d, piece scenes %d, pack %s, save %s, plan %s" % [
			formations.size(), _scenes.size(), error_string(packed_ok), error_string(saved),
			error_string(saved_plan)])
	island.free()
	quit(0 if packed_ok == OK and saved == OK and saved_plan == OK else 1)


func _fail(why: String) -> void:
	printerr("HAND_OVER ERROR: " + why)
	quit(1)


func _plus(counts: Dictionary[int, int], kind: int) -> int:
	return (counts[kind] if counts.has(kind) else 0) + 1


## A plain node to hold others; with [param follows] it is a Terrain3DObjects,
## whose children keep their height over the ground.
func _folder(parent: Node, owner: Node, name: String, follows: bool) -> Node3D:
	var folder: Node3D = Node3D.new()
	folder.name = name
	if follows:
		folder.set_script(OBJECTS)
	parent.add_child(folder)
	folder.owner = owner
	return folder


## "TwistedTree1" then "TwistedTree1_2", "TwistedTree1_3"...: every piece's
## name is its own on the whole island, so each is easy to find.
func _numbered(base: String) -> String:
	var count: int = (_counts[base] if _counts.has(base) else 0) + 1
	_counts[base] = count
	return "%s_%02d" % [base, count]


## The scene for [param spot]'s model, made and saved the first time.
func _piece_scene(spot: IslandPlanner.Spot, info: IslandModelStore.Info) -> PackedScene:
	if _scenes.has(spot.model):
		return _scenes[spot.model]
	var file: String = spot.model.get_file().get_basename()
	if file == "model":
		# A Meshy model: named by its folder.
		file = spot.model.get_base_dir().get_base_dir().get_file()
	var piece: IslandPiece = IslandPiece.new()
	piece.name = file.to_pascal_case()
	piece.model = spot.model
	piece.model_box = info.box
	# The editor's own "group": a click on its drawn meshes picks the piece.
	piece.set_meta(&"_edit_group_", true)
	match spot.kind:
		IslandPlanner.Kind.CLIFF:
			piece.stand_in = "standin_cliff"
		IslandPlanner.Kind.BOULDER:
			piece.stand_in = "standin_boulder"
		IslandPlanner.Kind.ROCK:
			piece.stand_in = "standin_rock"
			piece.far_range = ROCK_RANGE
			piece.casts_shadow = false
		_:
			piece.stand_in = "standin_tree"
	if info.fit != Vector3.ZERO:
		piece.add_to_group(IslandPiece.ROCK_GROUP, true)
	var packed: PackedScene = PackedScene.new()
	packed.pack(piece)
	var path: String = PIECES.path_join(file.to_snake_case() + ".tscn")
	ResourceSaver.save(packed, path)
	piece.free()
	_scenes[spot.model] = load(path) as PackedScene
	return _scenes[spot.model]


## A prop of the plan, where [IslandDressing] stood it: dropped onto the
## ground (leaning to the slope unless it is one that stands upright).
func _prop(spot: IslandPlanner.Spot, props: Node3D, island: Node3D, ground: Terrain3D) -> void:
	var scene: PackedScene = load(spot.model) as PackedScene
	# Measured on a copy in the tree, so its model is loaded and it has a
	# place in the world.
	var trial: Node3D = scene.instantiate() as Node3D
	trial.position = spot.position
	trial.rotation.y = spot.yaw
	trial.scale = Vector3.ONE * spot.size
	root.add_child(trial)
	GroundSnap.drop(trial, ground, IslandDressing.PROP_SINK,
			not spot.model in IslandModels.UPRIGHT_PROPS)
	var placed: Transform3D = trial.global_transform
	trial.free()
	var prop: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	prop.name = _numbered(prop.name)
	props.add_child(prop)
	prop.owner = island
	prop.transform = placed
	prop.add_to_group(GroundSnap.GROUNDED_GROUP, true)


## Everything under home waters' Island node but the terrain itself comes to
## the island's scene, as it is.
func _move_the_buildings(island: Node3D) -> void:
	var waters: Node = (load(HOME_WATERS) as PackedScene).instantiate(
			PackedScene.GEN_EDIT_STATE_MAIN)
	var old: Node = waters.get_node(^"Island")
	for child: Node in old.get_children():
		if child.name == &"Terrain":
			continue
		# Leaving home waters clears who owns its nodes: note which were its
		# own (not inside an instanced scene) to give them to the island.
		var own: Array[Node] = []
		_owned_by(child, waters, own)
		old.remove_child(child)
		island.add_child(child)
		for node: Node in own:
			node.owner = island
	waters.free()


func _owned_by(node: Node, owner: Node, found: Array[Node]) -> void:
	if node.owner == owner:
		found.append(node)
	for child: Node in node.get_children():
		_owned_by(child, owner, found)
