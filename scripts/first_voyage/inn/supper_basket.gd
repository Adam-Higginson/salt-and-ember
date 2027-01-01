extends HeldProp
## The bowls for the evening at the Needle & Net. Nell carries them to the table by the fire each
## afternoon, sets a place for everybody who comes, and fetches them back in the morning. When the
## clock jumps nobody was there to do it, so it goes where that hour has it. Nothing about it is
## saved: the hour is enough.

## By when they're out, and by when they've been put away, in minutes since midnight.
const OUT_BY: int = 16 * 60 + 20
const IN_BY: int = 9 * 60
## How near its place on the table counts as being there.
const THERE: float = 0.05

@export var on_the_table: Marker3D
## The bowls at their places on the table, seen while the basket stands beside them.
@export var places: Node3D

@onready var _bowls: Node3D = $Bowls


func _ready() -> void:
	super()
	PaintedProp.dress(places)
	returned.connect(_lay_places)
	_lay_places()
	var village: VillageDay = owner as VillageDay
	if village != null:
		village.settled.connect(func() -> void: lay(village.clock.now()))


## Stands it where [param minute] has it, at once.
func lay(minute: float) -> void:
	start_again()
	if minute >= OUT_BY or minute < IN_BY:
		put_back(on_the_table)
		drop()


func take(model: CharacterModel, reaching: float = -1.0) -> bool:
	if not super(model, reaching):
		return false
	_lay_places()
	return true


# The bowls are either in the basket or on the table, never both.
func _lay_places() -> void:
	places.visible = not is_held() \
			and global_position.distance_to(on_the_table.global_position) < THERE
	_bowls.visible = not places.visible
