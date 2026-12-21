extends MeshInstance3D
## A brief sighting with a fixed place in the world. The last part of its
## movement continues behind the mist even when the camera turns away.

enum Shape { WATCHER, PASSAGE, CURL, SHOAL }

const Spine = preload("res://scripts/weather/mist_spine.gd")
const INK: Shader = preload("res://shaders/mist_shadow.gdshader")

var _ink: ShaderMaterial = ShaderMaterial.new()
var _travel: Vector3
var _start: Vector3
var _seconds: float
var _age: float = 0.


func appear(kind: Shape, at: Vector3, travel: Vector3, seconds: float) -> void:
	_ink.shader = INK
	_ink.render_priority = 2
	_ink.set_shader_parameter(&"bend", .55 if kind == Shape.CURL else .27)
	_ink.set_shader_parameter(&"haze", .48 if kind == Shape.CURL else 1.)
	material_override = _ink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 2.0
	_start = at
	global_position = at
	_travel = travel
	_seconds = seconds
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		Shape.WATCHER:
			Spine.tube(tool, [Vector3(0, -3, 0), Vector3(.18, 3, 0), Vector3(0, 6, 0),
					Vector3(-.32, 7, .12), Vector3(-.44, 7.45, 0)], [.18, .36, .64, .29, .04])
			for side: float in [-1., 1.]:
				Spine.tube(tool, [Vector3(0, 6, 0), Vector3(side * 1.05, 5.74, 0),
						Vector3(side * .79, 3, .28), Vector3(side * 1.4, .4, .18)],
						[.34, .27, .09, .01])
		Shape.PASSAGE:
			Spine.tube(tool, [Vector3(-12, -3, 1), Vector3(-5, -.2, 0),
					Vector3(1, .8, 0), Vector3(5, .3, 0), Vector3(10, -3, -1)],
					[.4, 2.6, 3.1, 1.6, .16])
			for i: int in 7:
				var x: float = float(i) * .76 - 2.6
				Spine.tube(tool, [Vector3(x, 2, 0), Vector3(x - .38, 3.7, 0),
						Vector3(x - 2., 4.2 + sin(x * 2.) * .7, .37)], [.46, .32, .01])
		Shape.CURL:
			Spine.tube(tool, [Vector3(-4, -4, 0), Vector3(-2, .5, 0), Vector3(.3, 3.7, .24),
					Vector3(.76, 6.7, -.18), Vector3(-1.34, 8.4, -.26),
					Vector3(-2.92, 7.82, 0), Vector3(-2.86, 6.72, .2)],
					[1.8, 1.18, .76, .57, .3, .11, .01])
		Shape.SHOAL:
			for i: int in 17:
				var offset: Vector3 = Vector3(sin(i * 2.2) * 2.3, cos(i * 4.) * 1.4,
						sin(i * 3.) * .83)
				Spine.tube(tool, [offset - Vector3(.75, .24, 0),
						offset - Vector3(.38, .04, .03), offset,
						offset + Vector3(.21, .06, 0)], [.01, .044, .108, .01])
	tool.generate_normals()
	mesh = tool.commit()


## Offshore a flash shows the edge of a limb through the nearest fold.
func backlight(curl: bool) -> void:
	_ink.render_priority = 5
	_ink.set_shader_parameter(&"offshore", 1. if curl else .4)


func _process(delta: float) -> void:
	_age += delta
	var t: float = clampf(_age / _seconds, 0.0, 1.0)
	global_position = _start + t * _travel
	var strength: float = smoothstep(0., .33, t) * (1. - smoothstep(.54, 1., t))
	_ink.set_shader_parameter(&"age", _age)
	_ink.set_shader_parameter(&"visibility", strength)
	if t >= 1.0:
		queue_free()
