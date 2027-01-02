extends Node3D
## Sea kale growing wild (#1239). One bunch a day: cut it, and it is back the next morning.

const Finds = preload("res://scripts/first_voyage/home_shelf/island_finds.gd")
const PaintedProp = preload("res://scripts/art/painted_prop.gd")
const CLUMP: PackedScene = preload("res://assets/placeholder/wild/kale_clump.glb")
const CUT: PackedScene = preload("res://assets/placeholder/wild/kale_cut.glb")
const ID: String = "headland_kale"


## Is one of the island's [param finds] from now on, which keeps when it was last cut.
func join(finds: Finds) -> void:
	global_position.y = Footing.under(self, global_position)
	add_child(PaintedProp.make(CUT))
	var source: Finds.Source = Finds.Source.new(ID, &"sea_kale", global_position,
			"Cut the sea kale", "Sea kale. It squeaks.", true)
	source.mornings = 1
	source.shown = PaintedProp.make(CLUMP)
	add_child(source.shown)
	finds.add_source(source)
	finds.refresh()
