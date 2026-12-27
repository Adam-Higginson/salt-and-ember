class_name ClawBells
extends Node
## Lets a claw ring the bells of a [BellTower] from below. The gulls go up by themselves;
## people within earshot look round to see who did it.

## How far off people look round, in metres.
@export var heard: float = 30.0

var tower: BellTower = null

var _next: PackedFloat32Array = []


static func on(which: BellTower) -> ClawBells:
	var bells: ClawBells = ClawBells.new()
	bells.tower = which
	which.add_child(bells)
	return bells


func _ready() -> void:
	_next.resize(tower.bell_count())
	for i: int in tower.bell_count():
		var bell: Node3D = tower.get_node(^"Bells").get_child(i) as Node3D
		var pull: ClawPull = ClawPull.on(bell, 0.3)
		# The mouth of the bell, not the pin it hangs from.
		pull.position = Vector3.DOWN * 0.35
		pull.help = 3.0
		pull.yanked.connect(func(_hand: Vector3) -> void: _ring(i))
		pull.hauled.connect(func(_hand: Vector3, _delta: float) -> void: _ring(i))


func _physics_process(delta: float) -> void:
	for i: int in _next.size():
		_next[i] = maxf(0.0, _next[i] - delta)


# Held on, it rings once each time it swings back. The sundown peal isn't to be spoilt.
func _ring(which: int) -> void:
	if _next[which] > 0.0 or tower.is_ringing():
		return
	_next[which] = tower.swing_seconds
	tower.strike(which)
	for node: Node in get_tree().get_nodes_in_group(Onlooker.GROUP):
		var onlooker: Onlooker = node as Onlooker
		if onlooker != null and onlooker.distance_to(tower.global_position) <= heard \
				and onlooker.crewmate.is_present() and not onlooker.is_reacting():
			onlooker.react(Commotion.Kind.FLY_PAST, null, false)
