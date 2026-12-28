extends HeldProp
## The bowls for the evening at the Needle & Net. Nell carries them to the table by the fire each
## afternoon and fetches them back in the morning. When the clock jumps nobody was there to do
## it, so it goes where that hour has it. Nothing about it is saved: the hour is enough.

## By when they're out, and by when they've been put away, in minutes since midnight.
const OUT_BY: int = 16 * 60 + 20
const IN_BY: int = 9 * 60

@export var on_the_table: Marker3D


func _ready() -> void:
	super()
	var village: VillageDay = owner as VillageDay
	if village != null:
		village.settled.connect(func() -> void: lay(village.clock.now()))


## Stands it where [param minute] has it, at once.
func lay(minute: float) -> void:
	start_again()
	if minute >= OUT_BY or minute < IN_BY:
		put_back(on_the_table)
		drop()
