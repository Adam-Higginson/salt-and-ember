class_name WaterButt
extends Node3D
## The open water butt on deck, brimming with rain. Holding a pot (or any
## vessel with room), Use (left click) dips it in: the hero stoops, water
## splashes, and the pot comes up holding one lot of rainwater, for boiling
## below. A pot only ever holds one lot (#207). Use with a pot of nothing but
## water (cold or boiling) pours it back. The storm keeps it full.
##
## Nothing says the soup's water comes from here (the first quest's quiet
## puzzle, #158): filling something sets the flag [constant FETCHED_FLAG], so
## the captain stops hinting.

## The story flag set the first time water is fetched from here.
const FETCHED_FLAG: StringName = &"ship_fetched_water"

## How far over a pan is turned to pour it out: the share of the way through, and degrees.
const POURS: PackedVector2Array = [Vector2(0.29, 0), Vector2(0.41, 92), Vector2(0.54, 100),
		Vector2(0.67, 0)]
## The share of a clip at either end over which the pan comes to go with the fist, and hang again.
const TAKES_HOLD: float = 0.07
## How long poured water takes to reach the water below, in seconds.
const FALLS_FOR: float = 0.26
## How far beyond the middle of the pan it leaves it, in metres.
const POURS_BEYOND: float = 0.1

## What it gives.
@export var water: Item
## The water already boiled: like the cold, a pot can't take a second lot,
## and it can be poured back.
@export var boiled: Item = preload("res://data/items/boiling_water.tres")
## How long the hero stoops to dip or pour, in seconds. They stand still.
@export var dip_seconds: float = 0.9
## The clip of someone dipping a pot in, for a tub it was made for, and the share of the
## way through it that the pot meets the water. Without one they stoop.
@export var dip_clip: StringName = &""
@export_range(0.0, 1.0) var dip_meets: float = 0.38
## The clip of someone pouring a pot out into it, and the share of the way through it that the
## water leaves the pot. Without one they stoop.
@export var pour_clip: StringName = &""
@export_range(0.0, 1.0) var pour_meets: float = 0.38
@export var pour_seconds: float = 2.25
## How far from its middle they stand to dip, in metres.
@export var dip_stands: float = 0.62
## The splash of dipping a pot in, and the optional sound of pouring it back.
@export_file("*.ogg", "*.wav") var dip_sound_path: String = \
		"res://assets/audio/water/pot_dip.wav"
@export_file("*.ogg", "*.wav") var pour_sound_path: String = \
		"res://assets/third_party/audio/water_pour.ogg"
## A loop of rain drumming into it, heard only close by: the one tell, for
## anyone listening, of where the ship's water comes from. Third-party and
## gitignored; without it the butt is silent.
@export_file("*.ogg", "*.wav") var drumming_path: String = \
		"res://assets/third_party/audio/rain_window.ogg"
## How loud the drumming is in a full storm, in decibels. The recording is
## loud, and it should only be noticed standing by the butt.
@export var drumming_db: float = -12.0

## How high the water stands in it, in metres, for a tub that isn't the usual size.
@export var water_height: float = 1.11

var _drumming: AudioStreamPlayer3D = null
var _weather: Weather = null

@onready var _reach: Interactable3D = $Reach


func _ready() -> void:
	_reach.used.connect(_on_used)
	_reach.describe_use = func(player: Player3D) -> String: return prompt(player.arms)
	var surface: Node3D = get_node_or_null("Surface") as Node3D
	if surface != null:
		surface.position.y = water_height
	_start_drumming()


func _process(_delta: float) -> void:
	if _drumming == null:
		return
	if not is_instance_valid(_weather):
		_weather = get_tree().get_first_node_in_group(Weather.GROUP) as Weather
	var intensity: float = _weather.intensity if is_instance_valid(_weather) else 1.0
	_drumming.volume_db = drumming_db + linear_to_db(maxf(intensity, 0.001))


## Whether [param arms] hold something it could pour water into: a vessel
## with room that holds no water yet. A flat one (a chopping board) would
## only get wet.
func can_fill(arms: Arms) -> bool:
	var held: ItemInstance = arms.top()
	return water != null and held != null and held.is_vessel() \
			and held.item.vessel_shape != Item.VesselShape.FLAT \
			and not held.item.carried_whole and held.contents.room() > 0 \
			and _water_in(held).is_empty()


## Whether [param arms] hold a vessel of water and nothing else, to pour back.
func can_pour(arms: Arms) -> bool:
	var held: ItemInstance = arms.top()
	if held == null or not held.is_vessel():
		return false
	var water_here: Array[ItemInstance] = _water_in(held)
	return not water_here.is_empty() \
			and water_here.size() == held.contents.get_contents().size()


## Pours rainwater into the held vessel. Returns whether it did.
func fill(arms: Arms) -> bool:
	if not can_fill(arms):
		return false
	if not arms.top().contents.add_item(ItemInstance.new(water)):
		return false
	Game.dialogue.set_flag(FETCHED_FLAG)
	return true


## Pours the held vessel's water back into the butt. Returns whether it did.
func pour(arms: Arms) -> bool:
	if not can_pour(arms):
		return false
	var contents: VesselContents = arms.top().contents
	for item: ItemInstance in _water_in(arms.top()):
		contents.remove_item(item)
	return true


## What Use would do, for the HUD: "Fill Saucepan with rainwater", "Pour out
## the water", or "".
func prompt(arms: Arms) -> String:
	if can_fill(arms):
		return "Fill %s with rainwater" % arms.top().item.display_name
	if can_pour(arms):
		return "Pour out the water"
	return ""


## Whether the rain can be heard drumming into it.
func is_drumming() -> bool:
	return _drumming != null and _drumming.playing


func _start_drumming() -> void:
	if not Ambience.has_sound(drumming_path):
		return
	var stream: AudioStream = load(drumming_path) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_drumming = AudioStreamPlayer3D.new()
	_drumming.name = "Drumming"
	_drumming.stream = stream
	_drumming.bus = Ambience.BUS
	_drumming.unit_size = 1.0
	_drumming.max_distance = 6.0
	_drumming.volume_db = drumming_db
	add_child(_drumming)
	_drumming.play()


# The water in [param vessel]: rainwater or boiling water.
func _water_in(vessel: ItemInstance) -> Array[ItemInstance]:
	var found: Array[ItemInstance] = []
	for item: ItemInstance in vessel.contents.get_contents():
		if item.item == water or item.item == boiled:
			found.append(item)
	return found


# Use: dip the pot in, or pour it back, and show it: the hero faces the butt
# and stoops, standing still while they do, and the water splashes.
func _on_used(player: Player3D) -> void:
	var dipping: bool = can_fill(player.arms)
	if not player.controls_enabled or (not dipping and not can_pour(player.arms)):
		return
	var vessel: ItemInstance = player.arms.top()
	player.face_towards(global_position)
	var model: CharacterModel = player.get_node_or_null("Model/Character") as CharacterModel
	player.controls_enabled = false
	var stoops: StringName = &"Farm_Harvest" if dipping else &"Farm_Watering"
	var seconds: float = dip_seconds
	var meets: float = 0.0
	# When it's in the pot, or out of it: at the end of a stoop.
	var done: float = 1.0
	var made_for_it: StringName = dip_clip if dipping else pour_clip
	if made_for_it != &"" and model != null and model.clip_length(made_for_it) > 0.0:
		stoops = made_for_it
		seconds = dip_seconds if dipping else pour_seconds
		meets = dip_meets if dipping else pour_meets
		done = meets + 0.1
		await _step_up(player)
		if not is_instance_valid(player):
			return
	if model != null:
		model.act(stoops, 0.0, 0.0, seconds, CharacterModel.Pose.IDLE)
	var stack: CarriedStack3D = player.get_node_or_null("CarriedStack") as CarriedStack3D
	_meet_the_water(dipping, meets * seconds, stack if meets > 0.0 else null)
	var elapsed: float = 0.0
	var is_done: bool = false
	while is_instance_valid(player) and elapsed < seconds \
			and player.arms.top() == vessel:
		if dipping and not is_done:
			player.fill_progress = elapsed / (done * seconds)
		if stack != null and meets > 0.0:
			_turn_pan(stack, dipping, elapsed / seconds)
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		if not is_done and elapsed >= done * seconds and is_instance_valid(player) \
				and player.arms.top() == vessel:
			is_done = true
			player.fill_progress = -1.0
			if dipping:
				fill(player.arms)
			else:
				pour(player.arms)
	if not is_instance_valid(player):
		return
	if is_instance_valid(stack):
		stack.in_fist = 0.0
		stack.poured = 0.0
	player.fill_progress = -1.0
	player.controls_enabled = true


# How the pan goes in their hand, [param share] of the way through a clip made for it.
func _turn_pan(stack: CarriedStack3D, dipping: bool, share: float) -> void:
	stack.in_fist = smoothstep(0.0, TAKES_HOLD, minf(share, 1.0 - share))
	stack.poured = 0.0
	for i: int in POURS.size() - 1:
		if not dipping and share >= POURS[i].x and share < POURS[i + 1].x:
			stack.poured = lerpf(POURS[i].y, POURS[i + 1].y,
					smoothstep(POURS[i].x, POURS[i + 1].x, share))


# Close enough to reach over the rim, and square to it.
func _step_up(player: Player3D) -> void:
	var away: Vector3 = player.global_position - global_position
	away.y = 0.0
	var there: Vector3 = global_position + away.normalized() * dip_stands
	there.y = player.global_position.y
	if there.distance_to(player.global_position) < 0.04:
		return
	var go: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	go.tween_property(player, ^"global_position", there, 0.22)
	await go.finished


# The splash comes under [param pan] where there's one held over the water, or in the middle.
func _meet_the_water(dipping: bool, after: float, pan: Node3D) -> void:
	if after > 0.0:
		await get_tree().create_timer(after, false).timeout
	var surface: Node3D = get_node_or_null("Surface") as Node3D
	var at: Vector3 = surface.position if surface != null else Vector3.UP
	if is_instance_valid(pan):
		var under: Vector3 = to_local(pan.global_position) - at
		if not dipping:
			# Off the lip that's lowest and furthest from them.
			under -= Vector3(under.x, 0.0, under.z).limit_length(POURS_BEYOND) + Vector3(0.0, 0.05, 0.0)
			_let_fall(at + under)
			await get_tree().create_timer(FALLS_FOR, false).timeout
		under.y = 0.0
		at += under.limit_length(0.2)
	_splash(at)
	_play_once(dip_sound_path if dipping else pour_sound_path)


# What's poured, on its way down from the pan.
func _let_fall(from: Vector3) -> void:
	var drops: CPUParticles3D = _drops(from)
	drops.explosiveness = 0.0
	drops.amount = 40
	drops.lifetime = FALLS_FOR * 1.3
	drops.direction = Vector3.DOWN
	drops.spread = 6.0
	drops.initial_velocity_min = 0.2
	drops.initial_velocity_max = 0.6
	drops.emission_sphere_radius = 0.045
	drops.emitting = true


# A burst of droplets off the water's surface.
func _splash(at: Vector3) -> void:
	var drops: CPUParticles3D = _drops(at)
	drops.name = "Splash"
	drops.explosiveness = 0.9
	drops.amount = 24
	drops.lifetime = 0.45
	drops.direction = Vector3.UP
	drops.spread = 24.0
	drops.initial_velocity_min = 0.9
	drops.initial_velocity_max = 1.9
	drops.emission_sphere_radius = 0.12
	drops.emitting = true


func _drops(at: Vector3) -> CPUParticles3D:
	var drops: CPUParticles3D = CPUParticles3D.new()
	drops.one_shot = true
	drops.emitting = false
	drops.gravity = Vector3(0.0, -9.0, 0.0)
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.012
	mesh.height = 0.024
	mesh.radial_segments = 8
	mesh.rings = 4
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.75, 0.88, 1.0, 0.8)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.1
	mesh.material = material
	drops.mesh = mesh
	drops.position = at
	add_child(drops)
	drops.finished.connect(drops.queue_free)
	return drops


func _play_once(path: String) -> void:
	if not Ambience.has_sound(path):
		return
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	sound.stream = load(path) as AudioStream
	sound.unit_size = 2.0
	add_child(sound)
	sound.play()
	sound.finished.connect(sound.queue_free)
