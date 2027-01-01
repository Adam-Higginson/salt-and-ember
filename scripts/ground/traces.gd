class_name Traces
extends RefCounted
## What the world does back to everyone in it (#1210): prints where the ground is soft
## ([Treads]), and wet up to wherever the water came ([Soaking]).
##
## [b]Every new character or creature gets both.[/b] A person does by being a
## [CharacterModel]. A creature calls [method give] once, when its model is on, saying what
## its feet are like. One that truly can't (it only flies, or never leaves the sea) is listed
## with the reason in [code]data/ground/no_traces.txt[/code]. A test checks.

## Water, other than the sea, that says how high it stands: [code]level_at(Vector3)[/code],
## or -INF where it isn't.
const WATERS: StringName = &"inland_waters"
## Standing further than this over the land is being on something: a jetty, a boat, a rock.
const ABOARD: float = 0.3


## Gives a person's prints to [param model]. Their [Soaking] is the model's own.
static func give_person(model: CharacterModel) -> Treads:
	var treads: Treads = Treads.new()
	treads.name = "Treads"
	treads.body = model
	treads.person = model
	model.add_child(treads)
	return treads


## Gives a creature both. [param shape] is what a foot leaves (its size is measured off
## the model), [param stride] how far apart in metres, [param tall] how high it stands.
static func give(body: Node3D, shape: GroundPrints.Shape, stride: float, tall: float,
		weight: float = 0.9) -> Treads:
	var treads: Treads = Treads.new()
	treads.name = "Treads"
	treads.body = body
	treads.shape = shape
	treads.stride = stride
	treads.weight = weight
	body.add_child(treads)
	var soaking: Soaking = Soaking.new()
	soaking.name = "Soaking"
	soaking.body = body
	soaking.tall = tall
	body.add_child(soaking)
	return treads


## How deep the water is over [param body]'s feet, in metres: 0 out of it, indoors, or up on
## something that keeps them out of it.
static func water_over(body: Node3D) -> float:
	var tree: SceneTree = body.get_tree()
	var at: Vector3 = body.global_position
	var level: float = -INF
	for water: Node in tree.get_nodes_in_group(WATERS):
		var stands: float = water.call(&"level_at", at)
		level = maxf(level, stands)
	var sea: Sea = tree.get_first_node_in_group(&"sea") as Sea
	if sea != null and at.y < sea.global_position.y + 3.0:
		level = maxf(level, FloatOnSea.surface_height(sea, at))
	if level <= at.y or MapInterior.room_at(tree, at) != null:
		return 0.0
	# The sea is under every deck too. Only the land, or swimming, is being in it.
	var ground: Terrain3D = GroundSnap.terrain_in(tree)
	if ground == null or absf(GroundSnap.height_at(ground, at.x, at.z) - at.y) > ABOARD:
		return 0.0
	return level - at.y
