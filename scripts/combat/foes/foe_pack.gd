class_name FoePack
extends Node3D
## The last defeat commits the clear. Leaving midway gives the whole pack another go.

signal cleared

var remaining: int = 0
var engaged: bool = false


func place(foe: MooringFoe, player: Player3D, at: Vector3) -> void:
	foe.hero = player
	foe.position = to_local(at)
	foe.defeated.connect(_lost_one, CONNECT_ONE_SHOT)
	remaining += 1
	add_child(foe)
	foe.active = true


func engage(enabled: bool) -> void:
	engaged = enabled
	for child: Node in get_children():
		var foe: MooringFoe = child as MooringFoe
		if not foe or foe.dead:
			continue
		foe.active = enabled
		if not enabled:
			foe.end_warning()
		if not enabled and foe.is_in_group(LockOn.GROUP):
			foe.remove_from_group(LockOn.GROUP)
		elif enabled and not foe is Wickwing:
			foe.add_to_group(LockOn.GROUP)


func _lost_one() -> void:
	remaining -= 1
	if remaining == 0:
		cleared.emit()
