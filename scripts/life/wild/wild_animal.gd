class_name WildAnimal
extends Node3D
## Any animal of the islands (#1238): its clips, how near it lets you come, when it is about,
## and how it rests when nobody can see it. What it does with its time is up to each kind.
##
## [b]Every new animal extends this[/b] and has a scene of its own in
## [code]scenes/wildlife/[/code], to drag in and set up in the Inspector. Put its model under it
## as a [ThirdPartyModel] named [code]Body[/code]. Without the art it has no body to show, but
## it still lives, so a fresh clone plays the same.
##
## Two things go on while it is about. [method _think] is its mind: cheap, and it runs however
## far off you are, so that an owl across the island still calls. [method _live] is its body,
## and runs only while you could see or hear it up close.
##
## It knows nothing of which island it is on. What it remembers is a story flag, never [Kept].

## The layer animals are drawn on, the 8th. The moss, dirt and wear laid on the ground paint only
## the 1st, and would colour any animal that stood in them.
const DRAWN_ON: int = 1 << 7
const RUNNING: float = 5.0
## Beyond this many metres from you its body holds still, to save work.
const ASLEEP: float = 62.0
## How far in from its outline a bright [member edge] reaches.
const EDGE_WIDE: float = 0.4
## How often its mind gets a turn while its body holds still, in seconds.
const DOZING: float = 0.1
## How often an animal with nothing going on gets a turn, in full view, in seconds. Its clip and
## its head still move every frame: this is only how soon it notices something.
const IDLING: float = 1.0 / 15.0
## The name of its model in the scene.
const BODY: NodePath = ^"Body"

## How near you can come at a run before it minds, in metres. Walking, you get nearer, and
## standing still nearer yet.
@export var nerve: float = 5.0
## The hours it is up, 0 to 24. Past midnight is fine: 19.5 to 6. The same hour twice is always.
@export_range(0.0, 24.0, 0.05) var awake_from: float = 0.0
@export_range(0.0, 24.0, 0.05) var awake_to: float = 24.0
## Whether it ever sets foot on the ground. Only what lives in the air says no.
@export var walks: bool = true
## The clips that go round and round. The rest play once.
@export var round_clips: Array[StringName] = []
## Its colours are painted on the points of the model, which the importer leaves switched off.
@export var is_vertex_painted: bool = false
## Its pictures have see-through edges to cut round, as the bay's painted creatures do.
@export var is_cut_out: bool = false
## Whether its head follows you about ([method look_at_this]). It needs a bone named Head.
@export var turns_head: bool = false

@export_group("Feet")
## What a foot leaves in soft ground, how far apart, and how tall it stands, in metres.
@export var foot: GroundPrints.Shape = GroundPrints.Shape.PAW
@export var stride: float = 0.2
@export var tall: float = 0.3

## Multiplies its colours: takes the glare off painted ones in the low sun, or the red out of
## one the painted style makes too bright.
@export var shade: Color = Color.WHITE
## How brightly its edge catches the light, for something small that has to be found against the
## ground. 0 leaves it as everybody's is.
@export_range(0.0, 1.5, 0.05) var edge: float = 0.0

## Whether these are its hours. Until somebody says what time it is, they are.
var is_up: bool = true

var _clips: AnimationPlayer
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _asleep: bool = false
var _unlived: float = 0.0
var _gaze: WildGaze = null


## Whether it takes fright: a walk can come nearer than a run, and standing still nearer yet.
static func minds(distance: float, speed: float, nerve_at: float) -> bool:
	return distance < nerve_at * lerpf(0.45, 1.0, clampf(speed / RUNNING, 0.0, 1.0))


## Where something thrown or leaping is, [param along] (0 to 1) from [param from] to
## [param to], rising [param high] metres on the way.
static func arc(from: Vector3, to: Vector3, high: float, along: float) -> Vector3:
	return from.lerp(to, along) + Vector3.UP * high * 4.0 * along * (1.0 - along)


## A smooth way through [param points], for something that flies.
static func smooth(points: Array[Vector3]) -> Curve3D:
	var curve: Curve3D = Curve3D.new()
	for i: int in points.size():
		var along: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -along, along)
	return curve


func _ready() -> void:
	Seeding.apply(_random, self, &"wild_animal")
	add_to_group(Hours.GROUP)
	add_to_group(Commotion.WILD)
	var body: ThirdPartyModel = get_node_or_null(BODY) as ThirdPartyModel
	set_physics_process(body != null)
	if body == null:
		return
	if body.model != null:
		_take(body.model)
	if walks:
		Traces.give(self, foot, stride, tall)


func _physics_process(delta: float) -> void:
	_unlived += delta
	if _unlived < (DOZING if _asleep else IDLING if _idles() else 0.0):
		return
	var player: Player3D = get_tree().get_first_node_in_group(Player3D.GROUP) as Player3D
	if player != null:
		step(_unlived, player.global_position, player.get_real_velocity().length())
	_unlived = 0.0


## Moves on by [param delta] seconds with the player at [param at], going [param speed].
func step(delta: float, at: Vector3, speed: float) -> void:
	var still: bool = _rests(at.distance_to(global_position))
	if still != _asleep:
		_asleep = still
		if _clips != null:
			_clips.active = not still
	_think(delta, at, speed)
	if not still:
		_live(delta, at, speed)


## Says it is [param hour], 0 to 24 (see [Hours]).
func show_hour(hour: float) -> void:
	is_up = Hours.is_between(hour, awake_from, awake_to)


## Whether it is here to be met, so that its voice has a body to come from.
func is_present() -> bool:
	return is_inside_tree() and is_visible_in_tree()


## Something sudden at [param at] that carries [param metres]: see [constant Commotion.WILD]. It
## bolts from everything but the bell, which it hears three times a day.
func alarmed(kind: Commotion.Kind, at: Vector3, metres: float) -> void:
	if kind != Commotion.Kind.TOLLED and at.distance_to(global_position) <= metres:
		startle(at)


## Something at [param _from] has frightened it.
func startle(_from: Vector3) -> void:
	pass


## Whether its body is holding still to save work.
func is_resting() -> bool:
	return _asleep


## Whether its body may hold still with the player [param away] metres off.
func _rests(away: float) -> bool:
	return away > ASLEEP or InSight.share(self, global_position, maxf(tall, 0.1) * 3.0) <= 0.0


## Whether nothing is going on that needs a turn on every step.
func _idles() -> bool:
	return false


## What goes on in its head, seen or not. Keep it cheap.
func _think(_delta: float, _at: Vector3, _speed: float) -> void:
	pass


## What it does with its body. Only while it could be seen or heard up close.
func _live(_delta: float, _at: Vector3, _speed: float) -> void:
	pass


## Turns its head to [param what], in the world, or lets it go back to what its clip does.
func look_at_this(what: Vector3, wants: bool = true) -> void:
	if _gaze != null:
		_gaze.wants = 1.0 if wants else 0.0
		if wants:
			_gaze.target = what


# Takes the clips of [param model], and switches on its painted colours.
func _take(model: Node3D) -> void:
	_clips = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _clips != null:
		for clip: StringName in _clips.get_animation_list():
			if clip in round_clips:
				_clips.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var skeletons: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	if turns_head and not skeletons.is_empty():
		_gaze = WildGaze.new()
		_gaze.name = "Gaze"
		skeletons[0].add_child(_gaze)
	_thin_coat(model, skeletons)
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		var drawn: MeshInstance3D = part as MeshInstance3D
		drawn.visibility_range_end = ASLEEP + 20.0
		drawn.layers = DRAWN_ON
		if not is_vertex_painted and shade == Color.WHITE and edge <= 0.0:
			continue
		for surface: int in drawn.mesh.get_surface_count():
			var paint: StandardMaterial3D = \
					drawn.mesh.surface_get_material(surface) as StandardMaterial3D
			if is_vertex_painted and paint != null and (
					is_cut_out or paint.albedo_texture == null):
				_paint(paint, shade)
			# In the painted style the wings keep the colours on their points too.
			var styled: ShaderMaterial = drawn.get_active_material(surface) as ShaderMaterial
			if styled != null and shade != Color.WHITE:
				styled.set_shader_parameter(&"base_tint", shade)
			if styled != null and edge > 0.0:
				styled.set_shader_parameter(&"rim_strength", edge)
				styled.set_shader_parameter(&"rim_width", EDGE_WIDE)
			if is_vertex_painted and styled != null and paint != null \
					and paint.albedo_texture == null:
				styled.set_shader_parameter(&"point_painted", true)


# A coat of fur is grown in fewer layers from further off.
func _thin_coat(model: Node3D, skeletons: Array[Node]) -> void:
	if skeletons.is_empty():
		return
	var detail: CreatureDetail = null
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		var drawn: MeshInstance3D = part as MeshInstance3D
		for surface: int in drawn.mesh.get_surface_count():
			var coat: Material = drawn.get_active_material(surface)
			if not FurredStyle.is_fur(coat):
				continue
			if detail == null:
				detail = CreatureDetail.new()
				detail.name = "Coat"
				skeletons[0].add_child(detail)
			var skin: ShaderMaterial = coat as ShaderMaterial
			detail.look_after(skin)
			if edge > 0.0:
				# Fur has its own name for it.
				for layer: ShaderMaterial in [skin] + FurredStyle.layers_of(skin):
					layer.set_shader_parameter(&"edge_glow", edge)


func _play(clip: StringName, blend: float = 0.16, pace: float = 1.0) -> void:
	if _clips != null and (_clips.current_animation != clip or not _clips.is_playing()):
		_clips.play(clip, blend, pace)


func _say(sound: OptionalSound3D) -> void:
	if sound != null and sound.stream != null and sound.is_inside_tree():
		sound.pitch_scale = _random.randf_range(0.93, 1.08)
		sound.play()


# Turns to look along [param way], as fast as [param quick] allows.
func _face(way: Vector3, delta: float, quick: float = 9.0) -> void:
	if Vector2(way.x, way.z).length() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), 1.0 - exp(-quick * delta))


static func _paint(paint: StandardMaterial3D, shade_by: Color) -> void:
	if paint == null or paint.vertex_color_use_as_albedo:
		return
	if paint.albedo_texture == null:
		paint.vertex_color_use_as_albedo = true
		paint.albedo_color = shade_by
	else:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		paint.alpha_scissor_threshold = 0.4
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
