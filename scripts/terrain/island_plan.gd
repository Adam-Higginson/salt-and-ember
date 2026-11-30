class_name IslandPlan
extends Resource
## [IslandPlanner]'s plan for the home island, baked into a file by the
## terrain's build tool (#270) so the island doesn't have to work it out
## every time it loads (about two seconds on the grown island).
## [IslandDressing] draws from it when it's there and plans afresh when it
## isn't; a test checks the bake still matches a fresh plan, so a changed
## planner or terrain can't leave a stale one behind.
##
## One entry per [IslandPlanner.Spot], in the plan's order, kept as packed
## arrays (one per field) so the file is small and loads fast.

## Where the build tool saves it.
const PATH: String = "res://data/terrain/home_island/plan.res"

## Each model's path, once; [member model_ids] point into it.
@export var model_paths: PackedStringArray = PackedStringArray()
@export var kinds: PackedInt32Array = PackedInt32Array()
@export var model_ids: PackedInt32Array = PackedInt32Array()
@export var positions: PackedVector3Array = PackedVector3Array()
@export var yaws: PackedFloat64Array = PackedFloat64Array()
@export var sizes: PackedFloat64Array = PackedFloat64Array()
@export var leans: PackedVector2Array = PackedVector2Array()
@export var scales: PackedVector3Array = PackedVector3Array()
@export var rolls: PackedFloat64Array = PackedFloat64Array()
@export var dips: PackedFloat64Array = PackedFloat64Array()
@export var formations: PackedInt32Array = PackedInt32Array()
@export var grounds: PackedFloat64Array = PackedFloat64Array()
## Bit 0: a ledge; bit 1: stands on a cliff piece's top; bit 2: rock in a
## path's bank (#306).
@export var flags: PackedInt32Array = PackedInt32Array()
## How far above the ground each spot stood when the island was handed over
## to hand-editing (#317), in metres: the scatter that is still drawn from
## this plan is stood this far over the ground as it is now, so it follows
## sculpting. Empty in a plan that hasn't been through the handover.
@export var lifts: PackedFloat64Array = PackedFloat64Array()


## A plan holding [param spots].
static func from_spots(spots: Array[IslandPlanner.Spot]) -> IslandPlan:
	var plan: IslandPlan = IslandPlan.new()
	for spot: IslandPlanner.Spot in spots:
		var model: int = plan.model_paths.find(spot.model)
		if model < 0:
			model = plan.model_paths.size()
			plan.model_paths.append(spot.model)
		plan.kinds.append(spot.kind)
		plan.model_ids.append(model)
		plan.positions.append(spot.position)
		plan.yaws.append(spot.yaw)
		plan.sizes.append(spot.size)
		plan.leans.append(spot.lean)
		plan.scales.append(spot.scale3)
		plan.rolls.append(spot.roll)
		plan.dips.append(spot.dip)
		plan.formations.append(spot.formation)
		plan.grounds.append(spot.ground)
		plan.flags.append((1 if spot.ledge else 0) | (2 if spot.on_cliff else 0)
				| (4 if spot.bank else 0))
	return plan


## The spots, as the planner made them.
func spots() -> Array[IslandPlanner.Spot]:
	var made: Array[IslandPlanner.Spot] = []
	for i: int in kinds.size():
		var spot: IslandPlanner.Spot = IslandPlanner.Spot.new()
		spot.kind = kinds[i]
		spot.model = model_paths[model_ids[i]]
		spot.position = positions[i]
		spot.yaw = yaws[i]
		spot.size = sizes[i]
		spot.lean = leans[i]
		spot.scale3 = scales[i]
		spot.roll = rolls[i]
		spot.dip = dips[i]
		spot.formation = formations[i]
		spot.ground = grounds[i]
		spot.ledge = flags[i] & 1 != 0
		spot.on_cliff = flags[i] & 2 != 0
		spot.bank = flags[i] & 4 != 0
		made.append(spot)
	return made


## The baked plan, or null if there isn't one.
static func load_baked() -> IslandPlan:
	if not ResourceLoader.exists(PATH):
		return null
	return load(PATH) as IslandPlan
