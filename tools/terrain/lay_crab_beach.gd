extends SceneTree
## Lays the crab's beach (#906) on the west coast: a pocket of sand in a ring of dark
## rock, open to the evening sun through a notch in its seaward spur, with one way down
## that you can walk back up. Always works from the ground as it was, so it can be run
## again after changing a number.
##
## Usage (Git Bash, from the project folder):
##   git checkout <commit before the beach> -- data/terrain/home_island/*.res
##   C:/Godot/godot_console.exe --headless --path . -s res://tools/terrain/lay_crab_beach.gd

const FOLDER: String = "res://data/terrain/home_island"
const BAND: Rect2 = Rect2(-63.0, 21.0, 23.0, 17.0)
const SAND: int = 8
const EARTH: int = 5
const WET_ROCK: int = 2
const ROCK: int = 1
## The middle of the shingle, and how far it reaches each way.
const MIDDLE: Vector2 = Vector2(-50.6, 29.4)
const REACH: Vector2 = Vector2(5.6, 4.7)
## How far the shingle takes to meet the rock, as a share of its reach.
const MEET: float = 0.22
## Its height at the back, under the ledge, and at the sea's edge.
const BACK: float = 1.15
const FRONT: float = 0.32
## Where the sand turns down to the water, how steeply, and how far it runs on under it.
const TURN: float = -54.2
const SLIP: float = 0.26
const RUN_OUT: float = 6.0
## Sand lower than this is dark and shiny from the last wave, and its colour there.
const WET_SAND: float = 0.27
const WET_TINT: Color = Color(0.4, 0.36, 0.42)
## Rock lower than this is dark with spray.
const WET_BELOW: float = 0.9
## The notch in the spur the sun comes through: its middle, how round it is, and how
## high the rock is left standing in it.
const NOTCH: Vector2 = Vector2(-54.2, 26.8)
const NOTCH_ROUND: Vector2 = Vector2(1.9, 3.6)
const NOTCH_HEIGHT: float = 1.75
## The way down off the bank: the middle of the tread, with its height.
const WAY: PackedVector3Array = [Vector3(-41.6, 3.75, 25.2), Vector3(-43.6, 3.1, 24.7),
		Vector3(-45.4, 2.25, 24.9), Vector3(-46.9, 1.45, 26.0), Vector3(-48.0, 1.0, 27.4)]
const TREAD: float = 0.7
const SHOULDER: float = 1.1
const SLIT: float = 0.8


func _initialize() -> void:
	_lay()


func _lay() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var folder: String = args[0] if not args.is_empty() else FOLDER
	var ground: Terrain3D = Terrain3D.new()
	ground.vertex_spacing = 0.5
	root.add_child(ground)
	ground.data_directory = folder
	await process_frame
	var changed: int = 0
	for at: Vector2 in IslandCurve.vertices_in(ground, BAND):
		var spot: Vector3 = Vector3(at.x, 0.0, at.y)
		var here: float = ground.data.get_height(spot)
		var laid: float = here
		var notch: float = 1.0 - smoothstep(NOTCH_ROUND.x, NOTCH_ROUND.y, at.distance_to(NOTCH))
		laid = lerpf(laid, minf(laid, NOTCH_HEIGHT), notch)
		var beach: float = 1.0 - smoothstep(1.0 - MEET, 1.0 + MEET, _out(at))
		var shingle: float = _shingle(at)
		laid = lerpf(laid, shingle, beach)
		var tread: Vector2 = _way(at)
		laid = lerpf(laid, tread.y, 1.0 - smoothstep(TREAD, TREAD + SHOULDER, tread.x))
		if absf(laid - here) > 0.01:
			ground.data.set_height(spot, laid)
			changed += 1
		if beach > 0.03:
			# The sand thins out up the rock, so there's no hard line round it.
			var thin: float = 1.0 - smoothstep(0.05, 0.75, beach)
			IslandCurve.paint(ground.data, at.x, at.y, SAND)
			var wet: float = 1.0 - smoothstep(WET_SAND - 0.1, WET_SAND + 0.05,
					laid + 0.05 * sin(at.y * 1.9) + 0.03 * sin(at.y * 4.3))
			ground.data.set_color(spot, Color.WHITE.lerp(WET_TINT, wet * beach))
			ground.data.set_roughness(spot, lerpf(0.5, 0.2, wet * beach))
			if thin > 0.0:
				ground.data.set_control_overlay_id(spot, WET_ROCK if laid < WET_BELOW else ROCK)
				ground.data.set_control_blend(spot, thin)
		elif tread.x < 0.6:
			IslandCurve.paint(ground.data, at.x, at.y, EARTH)
		elif notch > 0.5 and laid < WET_BELOW:
			IslandCurve.paint(ground.data, at.x, at.y, WET_ROCK)
	changed += _close_slits(ground)
	ground.data.update_maps()
	ground.data.save_directory(folder)
	print("BEACH laid: %d points" % changed)
	quit()


# How far out of the shingle [param at] is: 1 at its edge, which wanders.
func _out(at: Vector2) -> float:
	var reach: Vector2 = REACH
	if at.x < MIDDLE.x:
		reach.x += RUN_OUT
	var from: Vector2 = (at - MIDDLE) / reach
	var round_it: float = from.angle()
	# Square to the sea, so the sand meets the water along its whole width.
	var long: float = from.length()
	if from.x < 0.0:
		long = pow(pow(absf(from.x), 4.0) + pow(absf(from.y), 4.0), 0.25)
	return long * (1.0 + 0.07 * sin(round_it * 3.0 + 0.8) + 0.04 * sin(round_it * 7.0))


func _shingle(at: Vector2) -> float:
	var back: float = MIDDLE.x + REACH.x
	# The waterline wanders in and out, bowed like a bay.
	var turn: float = TURN + 0.55 * sin(at.y * 0.9 + 0.6) + 0.25 * sin(at.y * 2.1) \
			- 0.03 * (at.y - MIDDLE.y) * (at.y - MIDDLE.y)
	var along: float = clampf((at.x - turn) / (back - turn), 0.0, 1.0)
	if at.x < turn:
		# Then it slips away under the sea.
		return FRONT - (turn - at.x) * SLIP
	# Two low banks the tide has thrown up, and small ripples.
	return lerpf(FRONT, BACK, along) + 0.05 * sin(at.x * 2.6 + sin(at.y * 0.8)) \
			+ 0.03 * sin(at.x * 1.7 + at.y * 2.1)


# How far [param at] is from the middle of the way down, and its height there.
func _way(at: Vector2) -> Vector2:
	var best: Vector2 = Vector2(INF, 0.0)
	for i: int in WAY.size() - 1:
		var a: Vector2 = Vector2(WAY[i].x, WAY[i].z)
		var b: Vector2 = Vector2(WAY[i + 1].x, WAY[i + 1].z)
		var part: float = clampf((at - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var away: float = at.distance_to(a.lerp(b, part))
		if away < best.x:
			best = Vector2(away, lerpf(WAY[i].y, WAY[i + 1].y, part))
	return best


# A single low point with rock standing over it on both sides shows as a dark gash with
# straight edges, so it's brought up to the lower side.
func _close_slits(ground: Terrain3D) -> int:
	var raise: Dictionary[Vector3, float] = {}
	for at: Vector2 in IslandCurve.vertices_in(ground, BAND):
		var spot: Vector3 = Vector3(at.x, 0.0, at.y)
		var sides: float = minf(ground.data.get_height(spot + Vector3.LEFT * 0.5),
				ground.data.get_height(spot + Vector3.RIGHT * 0.5))
		if sides - ground.data.get_height(spot) > SLIT and sides > -1.0:
			raise[spot] = sides
	for spot: Vector3 in raise:
		ground.data.set_height(spot, raise[spot])
	return raise.size()
