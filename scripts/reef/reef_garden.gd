class_name ReefGarden
extends Node3D
## Everything set out on the reef (#1143), and the few things in it that do something. The pieces
## are laid out by tools/reef/compose_reef.py, which says how and why.

signal lantern_woke(at: Vector3)
signal vent_gathered
signal vent_threw

var swimmer: ReefSwimmer
var optics: ReefOptics

var _lamp_at: Vector3 = Vector3.ZERO
var _lamp: float = 0.0


func _ready() -> void:
	for node: Node in find_children("*", "Node3D", true, false):
		if node is ReefLantern:
			(node as ReefLantern).woke.connect(func(at: Vector3) -> void: lantern_woke.emit(at))


## Joins it to the water, the swimmer and the spray.
func wake(with: ReefSwimmer, light: ReefOptics, spray: ReefSpray) -> void:
	swimmer = with
	optics = light
	for node: Node in find_children("*", "Node3D", true, false):
		if node is ReefVent:
			var vent: ReefVent = node as ReefVent
			vent.swimmer = with
			vent.optics = light
			vent.spray = spray
			vent.gathered.connect(vent_gathered.emit)
			vent.thrown.connect(func(_speed: Vector3) -> void: vent_threw.emit())


## The lantern in the part of the garden called [param part].
func lantern_in(part: NodePath) -> ReefLantern:
	for node: Node in get_node(part).get_children():
		if node is ReefLantern:
			return node as ReefLantern
	return null


## Everything fish must go round, as a middle and a radius.
func rocks() -> Array[Vector4]:
	var all: Array[Vector4] = []
	for node: Node in find_children("*", "Node3D", true, false):
		if node is ReefPiece and (node as ReefPiece).solid and (node as ReefPiece).in_the_way:
			all.append((node as ReefPiece).bulk())
	return all


func _process(delta: float) -> void:
	if swimmer == null:
		return
	# The lens has light for one lamp: the nearest that's burning, faded over as it changes.
	var here: Vector3 = swimmer.middle() if swimmer.is_swimming() else Vector3.UP * 100.0
	var best: ReefLantern = null
	var top: ReefLantern = null
	for node: Node in get_tree().get_nodes_in_group(ReefLantern.GROUP_LIT):
		var lantern: ReefLantern = node as ReefLantern
		lantern.tick(delta, here)
		if top == null or lantern.light_at().y > top.light_at().y:
			top = lantern
		if lantern.lit > 0.02 and (best == null or lantern.light_at().distance_to(here)
				< best.light_at().distance_to(here)):
			best = lantern
	var same: bool = best != null and best.light_at().is_equal_approx(_lamp_at)
	_lamp = move_toward(_lamp, best.power * best.lit if same else 0.0, delta * 7.0)
	if best != null and _lamp <= 0.01:
		_lamp_at = best.light_at()
	if top != null:
		optics.set_glow_below(top.light_at(), top.lit * 1.4)
	optics.set_lamp(_lamp_at, ReefLantern.COLOUR, _lamp)
