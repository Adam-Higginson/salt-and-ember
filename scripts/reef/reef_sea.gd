class_name ReefSea
extends Sea
## The home island's sea over the reef (#1143): the same waves, lying down as the water
## shoals, and clear enough to see the bed through. [method height_at] is the surface the
## swimmer floats on, so it must agree with what reef_sea.gdshader draws.


func height_at(spot: Vector2) -> float:
	return super.height_at(spot) * ReefBed.waves_left(spot)


func apply_waves_to(material: ShaderMaterial) -> void:
	super.apply_waves_to(material)
	material.set_shader_parameter(&"calm_pools", _calm_pools())
	material.set_shader_parameter(&"bed_map", ReefBed.texture())
