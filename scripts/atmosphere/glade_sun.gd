class_name GladeSun
extends SpotLight3D
## The sun let into a clearing the trees round it would shade. It is only ever as bright, and as
## warm, as the real one: it goes down with it and is out all night.

## The render layer for things this light is too strong for.
const SOFTER: int = 1 << 12

@export var sun: DirectionalLight3D
## How bright the real sun is when this one is as bright as it was set.
@export var full_sun: float = 4.2
## How much of it falls on what stands in [constant SOFTER]: enough to be in the sun, not so much
## that its paint burns out.
@export_range(0.0, 1.0) var softer: float = 0.38

var _full: float
var _soft: SpotLight3D


func _ready() -> void:
	_full = light_energy
	if sun == null:
		sun = get_node_or_null(^"../../../Sun") as DirectionalLight3D
	set_process(sun != null)
	_soft = SpotLight3D.new()
	_soft.light_projector = light_projector
	_soft.spot_range = spot_range
	_soft.spot_angle = spot_angle
	_soft.spot_attenuation = spot_attenuation
	_soft.spot_angle_attenuation = spot_angle_attenuation
	_soft.light_volumetric_fog_energy = 0.0
	_soft.light_cull_mask = SOFTER
	light_cull_mask &= ~SOFTER
	add_child(_soft)


func _process(_delta: float) -> void:
	light_energy = _full * minf(1.0, sun.light_energy / full_sun) if sun.is_visible_in_tree() else 0.0
	light_color = sun.light_color
	_soft.light_energy = light_energy * softer
	_soft.light_color = light_color
	visible = light_energy > 0.02
