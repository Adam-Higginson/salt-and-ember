extends Node3D
## Three glimpses on opposite legs of the walk. Each belongs to the land,
## so looking away, waiting, or doubling back never relocates a shadow.
const Shadow = preload("res://scripts/weather/mist_shadow.gd")

var _mill: bool = false
var _beans: bool = false
var _quay: bool = false


func uphill(foot: Vector3) -> void:
	if not _mill and foot.distance_to(Vector3(-12., 14.8, 32.)) < 4.5:
		_mill = true
		_glimpse(Shadow.Shape.PASSAGE, Vector3(1, 15.4, 20.), Vector3(0., -.7, 15.),
				4.6, -.5 * PI, .88)
	if not _beans and foot.distance_to(Vector3(-17., 26., 50.)) < 4.:
		_beans = true
		_glimpse(Shadow.Shape.WATCHER, Vector3(-25.8, 24.2, 61.), Vector3.ZERO, 4.8, .16, .84)


func downhill(foot: Vector3) -> void:
	if not _quay and foot.distance_to(Vector3(12., 14., 30.)) < 4.5:
		_quay = true
		_glimpse(Shadow.Shape.SHOAL, Vector3(3., 15.36, 33.9), Vector3(14., -.44, .3),
				3.2, -.32, .69)


func _glimpse(kind: Shadow.Shape, origin: Vector3, travel: Vector3, duration: float,
		angle: float, size: float) -> void:
	var body: Shadow = Shadow.new()
	add_child(body)
	body.rotation.y = angle
	body.scale = Vector3.ONE * size
	body.appear(kind, origin, travel, duration)
