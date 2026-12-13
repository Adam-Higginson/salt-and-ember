class_name Keepsake
extends Resource
## Something kept for good in your [Pockets], as the inventory screen shows it.
## One .tres file per keepsake under res://data/keepsakes/.

## The id [Pockets] keeps it under.
@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var lore: String = ""
## The thing itself, to be photographed for its frame.
@export var model: PackedScene = null
