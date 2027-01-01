class_name RopeBody
extends RefCounted
## How a body hangs from its hands on a swinging rope (#1204): the trunk hinged at the
## hands, the legs looser still, and arms that give. It is only for show: it follows the
## swing and nothing here is ever fed back into it, so a leap is the same however loose
## the body is.

## How quickly the trunk comes back into line, and how much of that it loses each swing.
const TRUNK: float = 13.0
const TRUNK_LOSS: float = 0.14
## The legs are slower, so the feet arrive last.
const LEGS: float = 9.0
const LEGS_LOSS: float = 0.5
const ARMS: float = 12.0
const ARMS_LOSS: float = 0.45
## How fast a catch swings the feet through, in radians a second for each metre a second.
const CATCH: float = 1.1
## How far the trunk leans the way you push, in radians for each metre per second squared.
const PUSH_LEAN: float = 0.05

## Radians the feet are ahead of the hands, x, and to the right of them, y.
var lean: Vector2 = Vector2.ZERO
## From 1, legs thrown forward, to -1, trailing behind.
var legs: float = 0.0
## How far the arms have stretched past their rest, in metres.
var give: float = 0.0

var _lean_speed: Vector2 = Vector2.ZERO
var _legs_speed: float = 0.0
var _give_speed: float = 0.0


## The rope takes your hands at [param speed] and the rest of you carries on.
func catch(speed: float, feel: RopeSwingFeel) -> void:
	lean = Vector2.ZERO
	legs = 0.0
	give = -feel.arm_give * 0.5
	_lean_speed = Vector2(speed * CATCH * feel.body_looseness, 0.0)
	_legs_speed = 0.0
	_give_speed = speed * feel.arm_give * 3.0


## Something stopped the swing short by [param change], given as the trunk sees it: x
## forward, y right.
func jolt(change: Vector2, feel: RopeSwingFeel) -> void:
	_lean_speed -= change * CATCH * feel.body_looseness


## [param push] is what the stick is adding (x forward, y right, in metres per second
## squared), [param stick] how far forward it is held, and [param load] how hard the
## rope is pulled, 1 hanging still.
func step(push: Vector2, stick: float, load: float, feel: RopeSwingFeel, delta: float) -> void:
	var rest: Vector2 = push * PUSH_LEAN * feel.body_looseness
	_lean_speed += ((rest - lean) * TRUNK * TRUNK - _lean_speed * 2.0 * TRUNK_LOSS * TRUNK) * delta
	lean = (lean + _lean_speed * delta).limit_length(0.35)
	# The feet are thrown where the stick says, and whip behind the trunk.
	var goal: float = clampf(stick * feel.leg_throw - _lean_speed.x * 0.12 * feel.body_looseness,
			-1.0, 1.0)
	_legs_speed += ((goal - legs) * LEGS * LEGS - _legs_speed * 2.0 * LEGS_LOSS * LEGS) * delta
	legs = clampf(legs + _legs_speed * delta, -1.0, 1.0)
	var pulled: float = clampf(load - 0.7, 0.0, 1.0) * feel.arm_give
	_give_speed += ((pulled - give) * ARMS * ARMS - _give_speed * 2.0 * ARMS_LOSS * ARMS) * delta
	give = clampf(give + _give_speed * delta, -feel.arm_give, feel.arm_give)
