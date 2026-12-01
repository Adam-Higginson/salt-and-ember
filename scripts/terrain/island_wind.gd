@tool
class_name IslandWind
extends RefCounted
## How the home island's trees, shrubs and grass move in the shared wind
## (#270): the same sums as the vertex shader in
## [code]shaders/island_leaf.gdshader[/code], in GDScript, so tests can check
## the motion without drawing anything. Change one, change the other.
##
## Three movements add up:
## - a slow bend downwind: the whole plant leans along the wind, more the
##   higher up a point is (its height squared), so its foot never moves; it
##   grows with [code]wind_strength[/code] and is nothing in a calm;
## - a gust response: when [code]wind_gust[/code] rises it leans further and
##   sways harder, and springs back as the gust passes;
## - a leaf flutter: small and quick, across the wind, different for every
##   leaf and every plant.
## Each plant has its own beat ([method phase_for], from where it stands), so a
## hillside never sways in lockstep.

## How far a plant's top leans downwind, per metre of its height, in the
## breeze the scenes were tuned at (strength 1).
const BEND: float = 0.05
## How much further a full gust leans it, per metre.
const GUST_BEND: float = 0.06
## How far it sways back and forth about that lean, per metre.
const SWING: float = 0.03
## How fast it sways (radians a second).
const SWING_SPEED: float = 1.1
## How far a leaf flutters, in metres at the top of a 4 m plant.
const FLUTTER: float = 0.05
## How fast leaves flutter (radians a second).
const FLUTTER_SPEED: float = 7.0


## The beat a plant standing at [param origin] sways to, 0 to TAU: a steady
## random number from its position (the shader reads it from the instance's
## own transform, so each plant in a MultiMesh differs).
static func phase_for(origin: Vector3) -> float:
	var n: float = sin(origin.x * 12.9898 + origin.z * 78.233) * 43758.5453
	return (n - floorf(n)) * TAU


## How far a point of a plant moves, in world space (metres): [param frac]
## is how far up the plant it is (0 at the foot, 1 at the top),
## [param height] the plant's height in metres, [param phase] its beat,
## [param time] in seconds, [param leaf] the point in the model's own space
## (it varies the flutter from leaf to leaf), and the wind's
## [param direction] (a unit vector, x and z), [param strength] and
## [param gust] (0 to 1).
static func offset(frac: float, height: float, phase: float, time: float, leaf: Vector3,
		direction: Vector2, strength: float, gust: float,
		bend: float = BEND, gust_bend: float = GUST_BEND, swing: float = SWING) -> Vector3:
	var shape: float = frac * frac
	var wave: float = sin(time * SWING_SPEED + phase) * 0.65 \
			+ sin(time * SWING_SPEED * 0.47 + phase * 1.9) * 0.35
	var lean: float = strength * (bend + gust_bend * gust + swing * wave * (0.6 + gust))
	var push: Vector2 = direction * lean * height * shape
	# Bending, the top comes down a little rather than stretching.
	var drop: float = push.length_squared() / (2.0 * maxf(height, 0.5))
	var flick: float = sin(time * FLUTTER_SPEED + phase * 3.0
			+ (leaf.x * 1.7 + leaf.y * 1.1 + leaf.z * 1.3) * 2.3)
	var flutter: float = flick * FLUTTER * strength * smoothstep(0.25, 1.0, frac) \
			* minf(height, 4.0) * 0.25
	return Vector3(push.x - direction.y * flutter, -drop + flutter * 0.5, push.y + direction.x * flutter)
