extends Node3D
## The twins' route past the western bluff. Everything below the oars is
## scenery. Neither the course nor progress depends on noticing it.
const REEF := Vector3(-97, 0, 44)
const DROP := Vector3(-94, 0, 34)


func setup(rowing: DayRowing) -> void:
	var bank := preload("res://scripts/first_voyage/rowing/sunken_arch.gd").new()
	bank.position = REEF
	add_child(bank)
	var visitors := preload("res://scripts/first_voyage/rowing/sea_visitors.gd").new()
	add_child(visitors)
	visitors.build(rowing.boat, DROP)
	var sea := get_parent().get_node(^"SeaSurface") as Sea
	sea.set_instance_shader_parameter(&"outer_bank", Vector3(DROP.x, DROP.z, 1))
	# Leave the orbit to the player. Give them time to watch a whole stroke
	# before the regular chase camera starts to settle behind them again.
	var camera := rowing.get_node(^"Camera") as FollowCamera
	camera.fov = 49.0
	camera.look_height = 1.03
	camera.return_delay = 4.0
