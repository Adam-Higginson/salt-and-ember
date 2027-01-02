extends Node3D
## Something the island puts out again after you take it (#1239): wild kale, an egg in a basket.
## One at a time. It keeps its place among the island's finds, so a voyage put away remembers.

const Finds = preload("res://scripts/first_voyage/home_shelf/island_finds.gd")
const PaintedProp = preload("res://scripts/art/painted_prop.gd")

## What the voyage remembers it by. Don't change one that has been played with.
@export var id: String = ""
@export var item: Item
## What Interact says, and what you think as you take it.
@export var action: String = ""
@export var words: String = ""
## What is there to be taken, and what is left behind (nothing, if empty).
@export var model: PackedScene
@export var left_behind: PackedScene
## Where [member model] stands, from here.
@export var place: Vector3 = Vector3.ZERO
## How many mornings until the next.
@export_range(1, 7) var mornings: int = 1
## Whether it stands on the ground, rather than where it was put.
@export var on_the_ground: bool = true


## Is one of the island's [param finds] from now on, which keeps when it was last taken.
func join(finds: Finds) -> void:
	if on_the_ground:
		global_position.y = Footing.under(self, global_position)
	if left_behind != null:
		add_child(PaintedProp.make(left_behind))
	var source: Finds.Source = Finds.Source.new(id, item.id, global_position, action, words, true)
	source.mornings = mornings
	source.shown = PaintedProp.make(model)
	source.shown.position = place
	add_child(source.shown)
	finds.add_source(source)
	finds.refresh()
