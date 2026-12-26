class_name FarShip
extends Node3D
## A sailing ship far out on the sea: a small, warm silhouette on its own
## journey. It makes the home waters feel part of a bigger, inhabited world
## (the opening shot's horizon).
##
## The Blender hull and rig share a one-metre reference length. The canvas
## moves with the island's wind, held at the yards. See tools/ship/make_far_fleet.py.
## No collision geometry is needed this far offshore.
##
## Every look and movement setting is an export: select the node and change
## it in the Inspector. The ship stands where you put the node; its bow
## points along the heading.

const CUTTER: PackedScene = preload("res://assets/placeholder/fleet/voyager_1.glb")
const BRIG: PackedScene = preload("res://assets/placeholder/fleet/voyager_2.glb")
const BARQUE: PackedScene = preload("res://assets/placeholder/fleet/voyager_3.glb")
const CANVAS: Shader = preload("res://shaders/far_canvas.gdshader")
const CANVAS_CLEAR: Shader = preload("res://shaders/far_canvas_clear.gdshader")

## The group of scenery that moves on a little every frame. Each has
## [code]note_film_start()[/code], and [code]seek_film(seconds)[/code] to be put
## where it would be that far into the film (#602).
const DRIFTING: StringName = &"drifting_scenery"

## The way it sails, as a compass bearing: 0 is north (-Z), 90 is east (+X).
@export_range(0.0, 360.0) var heading_degrees: float = 90.0:
	set(value):
		heading_degrees = value
		if is_node_ready():
			_face_heading()
## How fast it sails, in metres a second.
@export var speed: float = 0.3
## How long the hull is, in metres.
@export var hull_length: float = 22.0:
	set(value):
		hull_length = value
		if is_node_ready():
			build()
## How many masts it has, one to three.
@export_range(1, 3) var masts: int = 3:
	set(value):
		masts = value
		if is_node_ready():
			build()
## The hull, before the haze.
@export var hull_color: Color = Color(0.22, 0.13, 0.17):
	set(value):
		hull_color = value
		if is_node_ready():
			build()
## The sails' cloth.
@export var sail_color: Color = Color(0.93, 0.78, 0.62):
	set(value):
		sail_color = value
		if is_node_ready():
			build()
## How much the sails glow with the sunset, 0 to 1: the light they catch.
@export_range(0.0, 1.0) var sail_glow: float = 0.35:
	set(value):
		sail_glow = value
		if is_node_ready():
			build()
## The pennant at the top of the tallest mast.
@export var flag_color: Color = Color(0.72, 0.2, 0.18):
	set(value):
		flag_color = value
		if is_node_ready():
			build()
## Stands out of the scene's fog, so its painted shape and colours show. For
## scenes whose [PaintedLook] hazes far things itself.
@export var through_fog: bool = false:
	set(value):
		through_fog = value
		if is_node_ready():
			build()
@export_group("Rocking")
## How far it rolls and pitches on the swell, in degrees.
@export var rock_degrees: float = 1.6
## How long one roll takes, in seconds.
@export var rock_seconds: float = 7.0
## How far it rises and falls, in metres.
@export var bob_metres: float = 0.12

var _time: float = 0.0
var _film_from: Vector3 = Vector3.ZERO
## The part that rocks: the hull, masts and sails. The ship's node itself
## only sails.
var _body: Node3D = null
var _pennant: Node3D = null


func _ready() -> void:
	note_film_start()
	# One that stays put (a clip moves it, if anything does) doesn't drift.
	if speed != 0.0:
		add_to_group(DRIFTING)
	# Placed afresh every drawn frame: nothing for physics to smooth.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	build()
	_face_heading()
	# Each ship rocks to its own time, so two never sway together.
	_time = fposmod(global_position.x * 0.37 + global_position.z * 0.23, rock_seconds)


func note_film_start() -> void:
	_film_from = position


func seek_film(seconds: float) -> void:
	position = _film_from + heading_vector() * speed * seconds


func _process(delta: float) -> void:
	advance(delta)


## Moves time on by [param delta] seconds: the ship sails on and rocks.
func advance(delta: float) -> void:
	_time += delta
	position += heading_vector() * speed * delta
	_rock()


## Sails on through [param seconds] spent resting unseen.
func catch_up(seconds: float) -> void:
	advance(seconds)


## The unit vector the ship sails along, level with the sea.
func heading_vector() -> Vector3:
	var radians: float = deg_to_rad(heading_degrees)
	return Vector3(sin(radians), 0.0, -cos(radians))


## Builds the ship afresh, as children of this node.
func build() -> void:
	if _body != null:
		remove_child(_body)
		_body.free()
	var design: PackedScene = CUTTER if masts == 1 else BRIG if masts == 2 else BARQUE
	_body = design.instantiate() as Node3D
	_body.name = "Body"
	_body.scale = Vector3.ONE * hull_length
	add_child(_body)
	_pennant = _body.get_node(^"Pennant") as Node3D
	var canvas: ShaderMaterial = _cloth(sail_color, sail_glow, false)
	var timber: StandardMaterial3D = StandardMaterial3D.new()
	timber.albedo_color = hull_color
	timber.roughness = 1.0
	timber.disable_fog = through_fog
	var window: StandardMaterial3D = StandardMaterial3D.new()
	window.albedo_color = Color(0.88, 0.55, 0.18)
	window.emission_enabled = true
	window.emission = Color(1.0, 0.55, 0.13)
	window.disable_fog = through_fog
	for child: Node in _body.get_children():
		var piece: MeshInstance3D = child as MeshInstance3D
		if piece == null:
			continue
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if piece == _pennant:
			piece.material_override = _cloth(flag_color, 0.4, true)
		elif piece.name == &"Hull" or String(piece.name).begins_with("Mast"):
			# Leave the gunwale trim and the deck as painted in Blender.
			piece.set_surface_override_material(0, timber)
			if piece.name == &"Hull":
				piece.set_surface_override_material(3, window)
		else:
			piece.material_override = canvas
		if through_fog:
			_clear_of_fog(piece)
	_rock()


func _cloth(tint: Color, glow: float, streamer: bool) -> ShaderMaterial:
	var cloth: ShaderMaterial = ShaderMaterial.new()
	cloth.shader = CANVAS_CLEAR if through_fog else CANVAS
	cloth.set_shader_parameter(&"cloth_tint", tint)
	cloth.set_shader_parameter(&"sunlight", glow)
	cloth.set_shader_parameter(&"streamer", streamer)
	return cloth


# The surfaces still wearing the model's own paint (the trim and the deck) get
# a fog-free copy of it.
func _clear_of_fog(piece: MeshInstance3D) -> void:
	if piece.material_override != null:
		return
	for surface: int in piece.mesh.get_surface_count():
		var worn: BaseMaterial3D = piece.get_active_material(surface) as BaseMaterial3D
		if worn == null or worn.disable_fog:
			continue
		var clear: BaseMaterial3D = worn.duplicate() as BaseMaterial3D
		clear.disable_fog = true
		piece.set_surface_override_material(surface, clear)


# Turns the ship so its bow (-Z) points along the heading.
func _face_heading() -> void:
	rotation = Vector3(0.0, -deg_to_rad(heading_degrees), 0.0)


# Rocks the body on the swell: a slow roll, a slower pitch, a little rise and
# fall, and the pennant streaming a little to one side.
func _rock() -> void:
	if _body == null:
		return
	var phase: float = _time * TAU / maxf(rock_seconds, 0.1)
	var tilt: float = deg_to_rad(rock_degrees)
	_body.rotation = Vector3(sin(phase * 0.7 + 1.3) * tilt * 0.5, 0.0, sin(phase) * tilt)
	_body.position.y = sin(phase * 0.9 + 0.5) * bob_metres
	var breeze: Vector2 = WindModel.shared.direction()
	_pennant.rotation.y = atan2(breeze.x, breeze.y) - rotation.y
