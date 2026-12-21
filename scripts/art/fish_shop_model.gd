@tool
extends ThirdPartyModel
## Swap the cottage and its timber frontage as one. Tom, the stock, the
## counter interaction and all solid bodies stay in place with either shell.

@export var fallback: Array[Node3D] = []


func _ready() -> void:
	dressed.connect(_show_cottage)
	super()


func _show_cottage(shown: bool) -> void:
	for part: Node3D in fallback:
		if is_instance_valid(part):
			part.visible = not shown
