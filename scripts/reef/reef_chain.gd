@tool
class_name ReefChain
extends HangingChain
## The great chain under the reef (#1143): [HangingChain] with links bigger than a cottage, in the
## reef's own iron. Drag its ends in the Inspector.


func _ready() -> void:
	link_mesh = ReefKit.mesh("chain_giant")
	material_override = ReefKit.paint("chain_giant")
	super._ready()
	# The island's bells, gulls and clawshot look for the chain they know, not this one.
	remove_from_group(GROUP)


# Both come from the kit: a save must not write them into the scene.
func _validate_property(property: Dictionary) -> void:
	super._validate_property(property)
	Unsaved.not_stored(property, [&"link_mesh", &"material_override"])
