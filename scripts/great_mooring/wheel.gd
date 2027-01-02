@tool
extends "res://scripts/great_mooring/blockout.gd"

const PIER: String = "res://assets/third_party/tripo/great_mooring/bearingpier.glb"

@export var hall_assembly: bool = false
@export var restored_preview: bool = false

## How much of its pace it has: it takes a while to get going.
var pace: float = 1.0

var _spray: Array[CPUParticles3D] = []
var _last_angle: float = 0.0
var _stuck_at: float = NAN

@onready var _rotor: Node3D = $Rotor


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if restored_preview and (hall_assembly or OS.is_debug_build()):
		_rotor.rotate_z(-delta * 0.19 * pace)
	var turning: bool = not is_equal_approx(_last_angle, _rotor.rotation.z)
	_last_angle = _rotor.rotation.z
	if turning and _spray.is_empty() and DisplayServer.get_name() != "headless":
		_wet_rim()
	for jet: CPUParticles3D in _spray:
		if jet.emitting != turning:
			jet.emitting = turning


## The current heaves at it and it can't go round. [param age] is the time since the last heave.
func shudder(age: float) -> void:
	if is_nan(_stuck_at):
		_stuck_at = _rotor.rotation.z
	_rotor.rotation.z = _stuck_at - 0.022 * exp(-4.0 * age) * sin(age * 19.0)


## It can go round again, and starts from a standstill.
func let_go() -> void:
	_stuck_at = NAN
	pace = 0.0
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_IN).tween_property(self, "pace", 1.0, 3.2)


func build() -> void:
	for side: float in [-1.0, 1.0]:
		var facing: Basis = Basis(Vector3.UP, PI if side < 0 else 0.0)
		var foot: Vector3 = facing.z * 6.62
		if hall_assembly and prop(PIER, foot + Vector3.DOWN * 2.38,
				Vector3.ONE * 7.7, facing.get_euler().y - PI / 2.0):
			continue
		for course: int in 12:
			_course(foot, course)
		_bearing(foot, facing)


func _course(foot: Vector3, course: int) -> void:
	# Stagger the masonry joints. The courses step out just under each ledge.
	var width: float = 3.13 + minf(course * 0.16, 1.35)
	var depth: float = 1.86 + minf(course * 0.10, 0.74)
	var y: float = -1.43 - course * 0.94
	var count: int = 2 + course % 2
	var span_x: float = width / count
	for j: int in count:
		var x: float = (j + 0.5) * span_x - width * 0.5
		var offset: float = sin(course * 3.1 + j * 1.7) * 0.028
		var at: Vector3 = foot + Vector3(x, y, offset)
		var stone: Vector3 = Vector3(span_x - 0.016, 0.918, depth)
		if not fit(MODEL_SLAB, at, stone):
			block(at, stone, STONE)
	block(foot + Vector3.UP * y, Vector3(width - 0.16, 0.96, depth - 0.16), DARK)


func _bearing(foot: Vector3, facing: Basis) -> void:
	# The iron bearing carries the axle through the gap between the two cheeks.
	for edge: float in [-1.0, 1.0]:
		var pier: Vector3 = foot + facing.x * edge * 1.21
		if not fit(MODEL_WALL, pier, Vector3(1.78, 2.0, 0.62),
				facing * Basis(Vector3.UP, PI / 2.0)):
			block(pier, Vector3(0.58, 1.94, 1.75), STONE, facing)
		block(pier + facing.z * 0.88, Vector3(0.22, 1.04, 0.1), IRON, facing)
		for h: float in [-0.36, 0.36]:
			block(pier + facing.z * 0.955 + Vector3.UP * h, Vector3.ONE * 0.11, END)
	if not fit(MODEL_SLAB, foot + Vector3.UP * 1.19, Vector3(3.01, 0.52, 1.92)):
		block(foot + Vector3.UP * 1.14, Vector3(2.95, 0.38, 1.84), STONE)
		block(foot + Vector3.UP * 1.38, Vector3(2.76, 0.12, 1.77), STONE)
	for i: int in [0, 2, 3, 6]:
		var h: float = -0.97 - i * 0.94
		var edge: float = 0.93 + i * 0.05
		var at: Vector3 = foot + facing * Vector3(1.07 if i % 2 else -0.84, h, edge)
		moss(at, 1.28, 0.46 + i * 0.06, facing)
		if i == 0 or i == 2:
			var flank: Vector3 = foot + facing * Vector3(1.57 + i * 0.08, h, 0.1)
			moss(flank, 1.52, 0.63, facing * Basis(Vector3.UP, PI / 2.0))
	moss(foot + facing * Vector3(0.62, 1.32, 0.93), 1.36, 0.34, facing)



func _wet_rim() -> void:
	# Every fourth bucket sheds a few bright beads. Once released they fall
	# independently of the wheel, even when the mechanism stops.
	var water: StandardMaterial3D = StandardMaterial3D.new()
	water.albedo_color = Color("c0d9e8")
	water.emission_enabled = true
	water.emission = Color("acd2ee")
	water.emission_energy_multiplier = 0.6
	# One falling past the lens would fill the screen.
	water.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	water.distance_fade_min_distance = 0.8
	water.distance_fade_max_distance = 2.2
	var bead: SphereMesh = SphereMesh.new()
	bead.radius = 0.022
	bead.height = 0.10
	bead.radial_segments = 6
	bead.rings = 3
	bead.material = water
	for i: int in 8:
		var axes: Basis = Basis(Vector3.BACK, TAU * i / 8.0)
		var jet: CPUParticles3D = CPUParticles3D.new()
		jet.mesh = bead
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jet.local_coords = false
		jet.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		jet.emission_box_extents = Vector3(0.03, 0.02, 1.75)
		jet.position = axes * Vector3(0.16, 10.46, 0)
		jet.direction = axes.x
		jet.gravity = Vector3.DOWN * 10.0
		jet.initial_velocity_min = 1.1
		jet.initial_velocity_max = 1.95
		jet.spread = 14.0
		jet.amount = 12
		jet.lifetime = 0.8
		jet.particle_flag_align_y = true
		_rotor.add_child(jet)
		_spray.append(jet)
