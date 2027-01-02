@tool
class_name HouseStop
extends IslanderStop
## A stop on somebody's round that is one of a house's own marks: "Telescope". Where it has been
## dragged doesn't matter, and it goes with the house if the house is moved.

## The mark, by its name in the house the plan is for ([member DayPlan.house]).
@export var mark: String = ""
