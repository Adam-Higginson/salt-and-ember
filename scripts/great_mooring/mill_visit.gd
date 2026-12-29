extends "res://scripts/great_mooring/room.gd"

const Wheel = preload("res://scripts/great_mooring/wheel.gd")
const HALL: PackedScene = preload("res://scenes/prototype/great_mooring/rooms/02_mill_hall.tscn")
var _gates: Array[Vector3] = []


func build() -> void:
	var hall: Node3D = HALL.instantiate() as Node3D
	add_child(hall)
	for gate: String in ["From01", "To03", "To04", "LiftC"]:
		var marker: Node3D = hall.get_node("Connections/" + gate) as Node3D
		_gates.append(marker.position)
	if previous in [3, 4]:
		spawn = _gates[previous - 2].normalized() * 15.9
	elif done("restored"):
		spawn = _gates[3].normalized() * 16.4
	else:
		spawn = Vector3(0.04, 0, 17.6)
	spawn.y = 0.04
	var wheel: Wheel = hall.get_node("GreatWaterwheel") as Wheel
	wheel.restored_preview = done("restored") or (done("sluices") and done("balance"))
	if done("sluices"):
		var stream: Color = Color("128e96")
		block(Vector3(-10.4, 15, -1.5), Vector3(22, 0.28, 2.74), stream)
		for i: int in 9:
			var point: Vector3 = Vector3(0.68, 14, -2.7 + 0.3 * i)
			block(point, Vector3(0.28, 2.2, 0.3), stream)
			span(point + Vector3.DOWN, point + Vector3(6.6, -6, 4), 0.17, 0.23, stream)
	if done("restored"):
		lamp(Vector3(0, 3.5, 24), Color("ffe0a0"), 11, 6)


func arrived() -> void:
	if done("restored"):
		say("The wheel is turning. Follow the water back outside.", 6.0)
	elif done("sluices") and done("balance"):
		say("Both passages lead to the bridge.")
	elif previous == 3 and done("sluices"):
		say("The water is flowing. The weights still hold the wheel.")
	elif previous == 4 and done("balance"):
		say("The wheel is free. The channels are dry.")


func tick(_delta: float) -> void:
	if use(_gates[0], "Behind the waterfall", 3.0):
		go(1)
	if done("restored"):
		return
	if use(_gates[1], "Sluice gates", 3.7):
		go(3)
	if use(_gates[2], "Counterweights", 3.7):
		go(4)
	if use(_gates[3], "Inspect lift", 2.3):
		say("The lift is locked from below.")
