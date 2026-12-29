class_name ReefLife
extends Node
## Puts the reef's fish in the water (#1143) and shows them the swimmer: a [ReefSchool] for
## each [ReefSchoolPlan], and a [ReefWatcher] they all share with every [ReefShy].

## A shoal has taken you in, or let you go.
signal joined(at: Vector3)
signal parted(at: Vector3)
signal beckoned(at: Vector3)

const FISH: String = "res://assets/placeholder/reef/fish_%s.glb"
## Food stays worth coming to this long after it was last seen on the water, in seconds.
const CRUMBS: float = 20.0
## How near the edge of the sea somebody is when the fish turn back without them, 0 to 1.
const LEAVES_THEM: float = 0.3

@export var swimmer: ReefSwimmer
@export var optics: ReefOptics
## Nothing that lives on the reef goes out there with anybody.
@export var edge: ReefEdge
## Left empty, [method plans].
@export var shoals: Array[Resource] = []

var watcher: ReefWatcher = ReefWatcher.new()
var schools: Array[ReefSchool] = []

var _thrown: Array[ThrownFood] = []
# Where food was seen on the water, and how much longer it counts.
var _crumbs: PackedVector3Array = PackedVector3Array()
var _crumbs_left: PackedFloat32Array = PackedFloat32Array()
var _nibble: float = 4.0


func _ready() -> void:
	if shoals.is_empty():
		shoals.assign(plans())
	for entry: Resource in shoals:
		var school: ReefSchool = ReefSchool.new()
		school.plan = entry as ReefSchoolPlan
		school.watcher = watcher
		school.name = school.plan.name
		add_child(school)
		schools.append(school)
		school.joined.connect(func() -> void: joined.emit(school.centre))
		school.parted.connect(func() -> void: parted.emit(school.centre))
		school.beckoned.connect(func() -> void: beckoned.emit(school.centre))
		school.arrived.connect(func() -> void: beckoned.emit(school.centre))
	if swimmer != null:
		swimmer.entered.connect(_splashed)
		swimmer.dived.connect(func(at: Vector3) -> void: _startle(at, 2.2))
		swimmer.pushed_off.connect(func(at: Vector3) -> void: _startle(at, 3.0))
		swimmer.leapt.connect(func(at: Vector3, _speed: float) -> void: _startle(at, 2.5))
	get_tree().node_added.connect(_notice)


func _physics_process(delta: float) -> void:
	if swimmer != null and swimmer.player != null:
		var swims: bool = swimmer.is_swimming()
		var with_them: bool = swims and (edge == null or edge.close < LEAVES_THEM)
		watcher.see(delta, swimmer.middle(), swimmer.flow if swims else swimmer.player.velocity,
				with_them, swimmer.is_under())
	_follow_food(delta)
	_kiss_the_surface(delta)
	for node: Node in get_tree().get_nodes_in_group(ReefShy.GROUP):
		(node as ReefShy).watcher = watcher


## The reef's shoals, zone by zone.
static func plans() -> Array[ReefSchoolPlan]:
	var all: Array[ReefSchoolPlan] = []
	# The shallows off the beach: embers, the friendly ones.
	all.append(_plan("Embers", "ember", 70, Vector3(24.0, -1.4, -6.0), 3.0, Vector2(-2.4, -0.5),
			{&"spread": 1.4, &"befriends": true, &"boldness": 0.65, &"seed_value": 3}))
	all.append(_plan("JettyEmbers", "ember", 30, Vector3(38.0, -1.6, 2.0), 1.8, Vector2(-3.0, -0.5),
			{&"spread": 1.0, &"boldness": 0.75, &"seed_value": 5}))
	# The great silver shoal over the reef.
	all.append(_plan("Silvers", "silver", 350, Vector3(12.0, -5.0, -28.0), 7.0, Vector2(-7.5, -1.5),
			{&"spread": 3.6, &"cruise": 0.85, &"dart": 4.2, &"boldness": 0.35, &"seed_value": 11}))
	all.append(_plan("Lanterns", "lantern", 80, Vector3(20.0, -8.0, -27.0), 2.0,
			Vector2(-9.0, -5.0), {&"spread": 1.3, &"cruise": 0.4, &"glow": 1.1, &"size": 1.4, &"leads": true,
			&"leads_to": Vector3(0.0, -11.0, -44.0), &"seed_value": 17}))
	all.append(_plan("DeepLanterns", "lantern", 70, Vector3(-34.0, -10.0, -22.0), 2.5,
			Vector2(-11.0, -7.0), {&"spread": 1.4, &"cruise": 0.4, &"glow": 1.3, &"seed_value": 19}))
	# A bright shoal that goes by the great chain and away towards the quiet pool, and comes
	# round again: somebody at the drop-off has something to follow that isn't up.
	all.append(_plan("Wayfarers", "silver", 90, Vector3(-18.0, -7.5, -58.0), 1.5,
			Vector2(-11.0, -5.0), {&"spread": 1.6, &"cruise": 1.3, &"dart": 4.2, &"boldness": 0.6,
			&"seed_value": 37, &"size": 1.25, &"route": PackedVector3Array([
			Vector3(-13.0, -7.5, -66.0), Vector3(-22.0, -7.0, -56.0), Vector3(-30.0, -8.0, -40.0),
			Vector3(-35.0, -9.5, -25.0), Vector3(-27.0, -6.0, -36.0), Vector3(-15.0, -6.5, -54.0)])}))
	# Two old wrasse, going their own slow ways.
	for pair: Array in [[Vector3(6.0, -5.0, -22.0), 23], [Vector3(-18.0, -6.0, -36.0), 29]]:
		var home: Vector3 = pair[0]
		var seeded: int = pair[1]
		all.append(_plan("Slate%d" % seeded, "slate", 1, home, 5.0,
				Vector2(home.y - 2.0, home.y + 1.5), {&"spread": 0.4, &"cruise": 0.35, &"dart": 1.8,
				&"boldness": 0.85, &"seed_value": seeded, &"wag": 0.06, &"beat": Vector2(0.5, 1.2)}))
	# Past the lip, over nothing.
	all.append(_plan("Ribbons", "ribbon", 3, Vector3(-15.0, -30.0, -80.0), 9.0,
			Vector2(-36.0, -24.0), {&"spread": 3.0, &"cruise": 0.55, &"dart": 2.2, &"glow": 0.8,
			&"boldness": 0.8, &"seed_value": 31, &"wag": 0.07, &"waves": 2.2,
			&"beat": Vector2(0.45, 0.6)}))
	return all


static func _plan(named: String, fish: String, count: int, home: Vector3, roam: float,
		band: Vector2, more: Dictionary) -> ReefSchoolPlan:
	var plan: ReefSchoolPlan = ReefSchoolPlan.new()
	plan.name = named
	plan.species = FISH % fish
	plan.count = count
	plan.home = home
	plan.roam = roam
	plan.band = band
	for key: StringName in more:
		plan.set(key, more[key])
	return plan


func _splashed(at: Vector3, speed: Vector3, _headfirst: bool) -> void:
	_startle(at, 2.0 + minf(speed.length() * 0.45, 4.0))


func _startle(at: Vector3, metres: float) -> void:
	for school: ReefSchool in schools:
		school.startle(at, metres)


func _notice(node: Node) -> void:
	if node is ThrownFood:
		_thrown.append(node as ThrownFood)


func _follow_food(delta: float) -> void:
	for i: int in range(_crumbs.size() - 1, -1, -1):
		_crumbs_left[i] -= delta
		if _crumbs_left[i] <= 0.0:
			_crumbs.remove_at(i)
			_crumbs_left.remove_at(i)
	for i: int in range(_thrown.size() - 1, -1, -1):
		if not is_instance_valid(_thrown[i]):
			_thrown.remove_at(i)
			continue
		var spot: Vector3 = _thrown[i].global_position if _thrown[i].is_inside_tree() \
				else Vector3.UP
		if spot.y < 0.2 and ReefBed.at(Vector2(spot.x, spot.z)).x < -0.6:
			# The sea has it: they come to where it went in.
			_crumbs.append(Vector3(spot.x, -0.2, spot.z))
			_crumbs_left.append(CRUMBS)
			_thrown.remove_at(i)
	for school: ReefSchool in schools:
		school.food = _crumbs


# Now and then a fish near the top rings the water.
func _kiss_the_surface(delta: float) -> void:
	_nibble -= delta
	if _nibble > 0.0 or optics == null or schools.is_empty():
		return
	_nibble = randf_range(1.5, 5.0)
	var school: ReefSchool = schools[randi() % schools.size()]
	var fish: PackedVector3Array = school.places()
	if school.visible and not fish.is_empty():
		var spot: Vector3 = fish[randi() % fish.size()]
		if spot.y > -0.8:
			optics.ring(spot, 0.25)
