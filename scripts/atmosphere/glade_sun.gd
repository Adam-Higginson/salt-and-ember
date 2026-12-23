class_name GladeSun
extends SpotLight3D
## The sun let into a clearing the trees round it would shade. It is only ever as bright, and as
## warm, as the real one: it goes down with it and is out all night.

@export var sun: DirectionalLight3D
## How bright the real sun is when this one is as bright as it was set.
@export var full_sun: float = 4.2

var _full: float


func _ready() -> void:
	_full = light_energy
	if sun == null:
		sun = get_node_or_null(^"../../../Sun") as DirectionalLight3D
	set_process(sun != null)


func _process(_delta: float) -> void:
	light_energy = _full * minf(1.0, sun.light_energy / full_sun) if sun.is_visible_in_tree() else 0.0
	light_color = sun.light_color
	visible = light_energy > 0.02
