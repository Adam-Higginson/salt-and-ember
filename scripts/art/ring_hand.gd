class_name RingHand
extends RefCounted
## A left hand closed round a lamp's ring, the lamp hanging from it (#989).
## The arm goes where the animation takes it: only the fingers are closed.

## The ring's wire, in metres.
const WIRE: float = 0.008
## How far below a lantern's origin the top of its ring is, at its full size
## (lantern.tscn).
const RING_TOP: float = 0.29

var _hand: BoneAttachment3D
var _clasp: HandClasp
var _mark: Marker3D
# Where the ring lies, in the hand bone's own space.
var _lies: Transform3D


## Closes [param figure]'s left hand on a ring. [param under] keeps the mark the
## hand is closed about. [param thumb] is where the thumb presses
## ([member HandClasp.thumb_on]). Null for a figure without fingers (the greybox).
static func take(figure: CharacterModel, under: Node, thumb: float = -1.0) -> RingHand:
	if figure == null or figure.skeleton == null:
		return null
	var mark: Marker3D = Marker3D.new()
	under.add_child(mark)
	var clasp: HandClasp = HandClasp.close_on(figure, true, mark, WIRE, thumb)
	if clasp == null:
		mark.queue_free()
		return null
	var ring: RingHand = RingHand.new()
	ring._mark = mark
	ring._clasp = clasp
	ring._lies = clasp.handle_place()
	ring._hand = BoneAttachment3D.new()
	ring._hand.bone_name = figure.bone_name("hand_l")
	ring._hand.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	figure.skeleton.add_child(ring._hand)
	return ring


## Where the ring's wire is in the fingers, in the world, as the hand is drawn.
func grip() -> Vector3:
	return _hand.global_transform.orthonormalized() * _lies.origin


## How to turn a lantern, so its ring goes through the hand: square to the knuckles.
func turn() -> Basis:
	var along: Vector3 = (_hand.global_basis.orthonormalized() * _lies.basis.y) \
			.slide(Vector3.UP)
	if along.length() < 0.05:
		return Basis.IDENTITY
	# The ring lies in the lantern's own XY, so the fingers go through it along Z.
	return Basis(Vector3.UP, atan2(along.x, along.z))


func let_go() -> void:
	# Variant: a typed list of freed nodes kills a release build (#1063).
	for thing: Variant in [_clasp, _hand, _mark]:
		if is_instance_valid(thing):
			var made: Node = thing
			made.queue_free()
