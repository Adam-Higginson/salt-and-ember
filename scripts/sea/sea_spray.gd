class_name SeaSpray
extends GPUParticles3D
## Spray blown off the bigger wave crests near [member follow] (the rowboat),
## and thrown up round the posts standing in the water (the jetty's piles):
## little painted droplets that catch the low sun.
##
## The graphics card does the work (shaders/sea_spray.gdshader): it works
## out the same waves as the water and only lets droplets fly where a crest
## is pointed enough, or where the water rises round a post. This script just
## keeps it over the boat and hands it the sea's waves every frame.
##
## Since #259 the particles are only the fine spray: the shaped splashes (a
## sheet or a curl off a crest, a crown round a pile), their mist and the big
## drops are its [SeaSplashes] child, which it hands its posts and wind.

## The process shader has room for this many posts.
const MAX_POSTS: int = 8

## The sea whose waves throw the spray. Empty finds the scene's [Sea].
@export var sea: Sea
## What the spray gathers round (the rowboat). Empty: round this node.
@export var follow: Node3D
## How far from [member follow] spray comes off the crests, in metres.
@export var radius: float = 10.0
## Posts standing in the water, as world x and z, and how thick they are
## (their radius, in metres). Up to eight.
@export var posts: PackedVector2Array = PackedVector2Array()
@export var post_radius: float = 0.3
## Whether [member wind] is set each frame from the shared wind
## ([member WindModel.shared], #257). Turn off to set [member wind] by hand.
@export var follow_shared_wind: bool = true
## The wind, in metres a second: the spray, the mist and the splashes drift
## with it. A gentle breeze until the shared wind sets it every frame.
@export var wind: Vector3 = SeaSplashes.DEFAULT_WIND

var _process_material: ShaderMaterial = null

@onready var _splashes: SeaSplashes = get_node_or_null(^"Splashes") as SeaSplashes


func _ready() -> void:
	# Moved every drawn frame, so there's nothing to smooth between ticks.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_process_material = process_material as ShaderMaterial
	_send_posts()
	if _splashes != null:
		_splashes.follow = follow
		_splashes.posts = posts
		_splashes.post_radius = post_radius


func _process(_delta: float) -> void:
	if follow_shared_wind:
		var flow: Vector2 = WindModel.shared.velocity()
		wind = Vector3(flow.x, 0.0, flow.y)
	if not is_instance_valid(sea):
		sea = get_tree().get_first_node_in_group(&"sea") as Sea
	if is_instance_valid(follow):
		global_position = Vector3(follow.global_position.x, global_position.y,
				follow.global_position.z)
	if _splashes != null:
		_splashes.sea = sea
		_splashes.wind = wind
	if _process_material != null:
		_process_material.set_shader_parameter(&"wind", wind)
	if _process_material == null or sea == null:
		return
	sea.apply_waves_to(_process_material)
	global_position.y = sea.global_position.y
	_process_material.set_shader_parameter(&"sea_level", sea.global_position.y)
	_process_material.set_shader_parameter(&"centre",
			Vector2(global_position.x, global_position.z))
	_process_material.set_shader_parameter(&"radius", radius)


func _send_posts() -> void:
	if _process_material == null:
		return
	var packed: PackedVector3Array = PackedVector3Array()
	for post: Vector2 in posts.slice(0, MAX_POSTS):
		packed.append(Vector3(post.x, post.y, post_radius))
	var count: int = packed.size()
	while packed.size() < MAX_POSTS:
		packed.append(Vector3.ZERO)
	_process_material.set_shader_parameter(&"posts", packed)
	_process_material.set_shader_parameter(&"post_count", count)
