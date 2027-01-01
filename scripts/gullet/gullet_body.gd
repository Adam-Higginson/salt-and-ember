class_name GulletBody
extends Node3D
## What you see of the Gullet, and the places on it that matter (#1180). The mouth is over its
## own origin and looks along +Z, at the dais. The encounter tells it what to do by name; this
## decides how that looks, so the grey shape and the real creature are the same fight.

const CHEEK: Vector3 = Vector3(8.0, 3.45, 0.55)
const IRON: Vector3 = Vector3(0.0, 2.5, 0.6)
const ASLEEP: float = -1.9
const UNDER: float = -27.0
const STONE: Color = Color("3c4a57")
const PALE: Color = Color("c9d8d8")
const MODEL: String = "res://assets/third_party/tripo/gullet/gullet.glb"
const PLATE: String = "res://assets/third_party/tripo/gullet/plate.glb"
const WHEEL: String = "res://assets/third_party/tripo/gullet/iron.glb"
## The real creature stands with its chin this far under and behind this node's origin.
const SEATED: Vector3 = Vector3(0, -2.75, -7.55)
const PLATE_SCALE: float = 0.86
## What the lantern doesn't light: an arm going by beside somebody hanging there would glare white.
const HIDE: int = 1 << 13
const LOOPS: Array[StringName] = [&"asleep", &"idle", &"drink", &"gasp", &"stuck", &"wrench_l", &"wrench_r", &"fight"]
## How many sheets of white water there are down each side of it.
const SURF: int = 26
const GoldRing = preload("res://scripts/great_mooring/spaces/gold_ring.gd")

## Left and right as you face it, and then the iron in its throat.
var plates: Array[GulletPlate] = []
var iron: GulletPlate
## Where each eye is, in the order they open.
var eyes: Array[Node3D] = []
var throat_light: OmniLight3D
var breath: float = 0.0
var _holder: Node3D
var _jaw: Node3D
var _glow: MeshInstance3D
var _mark: Array[OmniLight3D] = []
var _moving: Tween
var _open: float = 0.0
## Whoever its eyes follow.
var watches: Node3D
var _moves: AnimationPlayer
var _lids: AnimationPlayer
var _skeleton: Skeleton3D
var _bone: int = -1
var _stone: ShaderMaterial
var _deep: ShaderMaterial
var _pouring: ShaderMaterial
var _pearls: Array[ShaderMaterial] = []
var _spray: Array[GPUParticles3D] = []
var _haze: GPUParticles3D
var _foams: Array[ShaderMaterial] = []
var _foaming: float = 0.0
var _slaps: Array[GPUParticles3D] = []
## Each great arm and the white water round it, by its side: -1 left, 1 right.
var _reaches: Dictionary[int, Array] = {-1: [], 0: [], 1: []}
var _hinges: Array[Node3D] = []
var _hoops: Array[MeshInstance3D] = []
var _metals: Array[Material] = []
var _swings: Array[float] = [0.0, 0.0, 0.0]
var _swing_speed: Array[float] = [0.0, 0.0, 0.0]
var _wounds: Array[MeshInstance3D] = []
## Two far points of light in the dark of the arch, while it sleeps.
var _sparks: Array[MeshInstance3D] = []
var _flow: float = 0.0
var _flow_to: float = 0.0
var _rests: StringName = &"asleep"
var _blinks_in: float = 4.0
var _rims: Array[MeshInstance3D] = []
var _surf: ShaderMaterial
var _is_awake: bool = false


func _ready() -> void:
	_holder = Node3D.new()
	_holder.name = "Holder"
	add_child(_holder)
	_build()
	for side: int in 2:
		plates.append(_plate(Vector3(CHEEK.x * (-1.0 if side == 0 else 1.0), CHEEK.y, CHEEK.z),
				Vector3(4.6, 5.2, 0.9), 2, 1.9))
	iron = _plate(IRON, Vector3(3.0, 3.0, 0.5), 4, 6.4)
	iron.name = "Iron"
	iron.hide()
	sleep()


func _build() -> void:
	if ResourceLoader.exists(MODEL):
		_build_real()
	else:
		_build_grey()
	_build_lights()


func _build_real() -> void:
	var model: Node3D = (load(MODEL) as PackedScene).instantiate() as Node3D
	model.position = SEATED
	_holder.add_child(model)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_bone = _skeleton.find_bone("body")
	_deep = GulletLook.make(GulletLook.THROAT)
	_pouring = GulletLook.make(GulletLook.FALLS)
	var feeler: ShaderMaterial = GulletLook.make(GulletLook.FEELER)
	var raw: ShaderMaterial = GulletLook.make(GulletLook.FEELER)
	raw.set_shader_parameter(&"raw", 1.0)
	var lid: ShaderMaterial = GulletLook.stone(null, true)
	for node: Node in _skeleton.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		var what: String = part.name
		part.extra_cull_margin = 8.0
		if what.begins_with("Scales_"):
			_reaches[-1 if what.ends_with("_l") else 1].append(part)
		if what == "Body" or what.begins_with("Scales_") or what.begins_with("Feel"):
			part.layers = HIDE
		if what == "Body":
			_stone = GulletLook.stone(part.mesh.surface_get_material(0) as BaseMaterial3D, true)
			part.material_override = _stone
		elif what == "Throat":
			part.material_override = _deep
		elif what == "Backing":
			var pitch: StandardMaterial3D = _coat(Color("04070a"))
			pitch.cull_mode = BaseMaterial3D.CULL_DISABLED
			part.material_override = pitch
		elif what == "Falls":
			part.material_override = _pouring
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif what.begins_with("Eye_"):
			var pearl: ShaderMaterial = GulletLook.make(GulletLook.EYE)
			part.material_override = pearl
			_pearls.append(pearl)
		elif what.begins_with("Lid_") or what.begins_with("Scales_") or what == "Arch" or what == "Temple":
			part.material_override = lid
		elif what.begins_with("Wound_"):
			part.material_override = raw
			part.hide()
			_wounds.append(part)
		elif what.begins_with("Rim_"):
			part.material_override = lid
			part.hide()
			_rims.append(part)
		else:
			part.material_override = feeler
	for i: int in 4:
		var held: BoneAttachment3D = BoneAttachment3D.new()
		held.bone_name = "eye_%d" % i
		_skeleton.add_child(held)
		eyes.append(held)
	_moves = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_lids = AnimationPlayer.new()
	model.add_child(_lids)
	_lids.root_node = _lids.get_path_to(_moves.get_node(_moves.root_node))
	_share_out_clips()
	_moves.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_moves.playback_default_blend_time = 0.18
	_lids.playback_default_blend_time = 0.04


# The file keys every bone in every clip. The lids have their own player, so that it can blink
# whatever else it is doing.
func _share_out_clips() -> void:
	var body_clips: AnimationLibrary = AnimationLibrary.new()
	var lid_clips: AnimationLibrary = AnimationLibrary.new()
	for title: StringName in _moves.get_animation_list():
		var clip: Animation = _moves.get_animation(title).duplicate() as Animation
		var is_lids: bool = String(title).begins_with("lid")
		var only: String = String(title).trim_prefix("lid_opens_") if String(title).begins_with("lid_opens_") else ""
		for track: int in range(clip.get_track_count() - 1, -1, -1):
			var bone: String = clip.track_get_path(track).get_concatenated_subnames()
			var mine: bool = bone.begins_with("lid_") == is_lids and (only.is_empty() or bone.ends_with("_" + only))
			if not mine or clip.track_get_type(track) == Animation.TYPE_SCALE_3D:
				clip.remove_track(track)
		if LOOPS.has(title):
			clip.loop_mode = Animation.LOOP_LINEAR
		(lid_clips if is_lids else body_clips).add_animation(title, clip)
	for library: StringName in _moves.get_animation_library_list():
		_moves.remove_animation_library(library)
	_moves.add_animation_library(&"", body_clips)
	_lids.add_animation_library(&"", lid_clips)


func _build_grey() -> void:
	_jaw = Node3D.new()
	_holder.add_child(_jaw)
	for i: int in 15:
		var turn: float = PI * i / 14.0
		var block: MeshInstance3D = _lump(_jaw, Vector3(-cos(turn) * 7.2, sin(turn) * 7.2 + 0.4, 0),
				Vector3(1.9, 2.2, 2.4), STONE)
		block.rotation.z = PI / 2 - turn
		var outer: MeshInstance3D = _lump(_jaw, Vector3(-cos(turn) * 9.6, sin(turn) * 8.6 + 0.6, -1.2),
				Vector3(2.6, 3.0, 3.4), STONE.darkened(0.2))
		outer.rotation.z = PI / 2 - turn
	for i: int in 6:
		_lump(_holder, Vector3(0, 4.0 + i * 2.1, -9.0 - i * 1.6), Vector3(30 - i * 4.2, 2.1, 17 - i * 1.5),
				STONE.darkened(0.35 - i * 0.03))
	for i: int in 9:
		var hoop: MeshInstance3D = MeshInstance3D.new()
		var ring: TorusMesh = TorusMesh.new()
		ring.inner_radius = 5.6 - i * 0.45
		ring.outer_radius = 6.9 - i * 0.45
		hoop.mesh = ring
		hoop.material_override = _coat(Color("16222c").darkened(i * 0.07))
		hoop.rotation.x = PI / 2
		hoop.position = Vector3(0, 1.6, -1.5 - i * 1.7)
		_holder.add_child(hoop)
	for spot: Vector4 in [Vector4(-3.3, 9.9, 1.0, 1.0), Vector4(4.3, 9.4, 0.75, 1.0),
			Vector4(-6.3, 8.0, 0.7, 1.0), Vector4(6.0, 7.6, 0.55, 1.0)]:
		var eye: MeshInstance3D = MeshInstance3D.new()
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = spot.z
		ball.height = spot.z * 1.3
		eye.mesh = ball
		var shine: StandardMaterial3D = _coat(PALE)
		shine.emission_enabled = true
		shine.emission = PALE
		shine.emission_energy_multiplier = 0.8
		eye.material_override = shine
		eye.position = Vector3(spot.x, spot.y, 0.9)
		_holder.add_child(eye)
		eyes.append(eye)


func _build_lights() -> void:
	_glow = MeshInstance3D.new()
	var star: SphereMesh = SphereMesh.new()
	star.radius = 0.3
	star.height = 0.6
	_glow.mesh = star
	var cold: StandardMaterial3D = _coat(Color("bff8ff"))
	cold.emission_enabled = true
	cold.emission = Color("7fe9f5")
	cold.emission_energy_multiplier = 6.0
	_glow.material_override = cold
	var deep: Node3D = _holder
	if _skeleton != null:
		var held: BoneAttachment3D = BoneAttachment3D.new()
		held.bone_name = "body"
		_skeleton.add_child(held)
		deep = Node3D.new()
		deep.transform = _skeleton.get_bone_global_rest(_bone).affine_inverse() * Transform3D(Basis.IDENTITY, -SEATED)
		held.add_child(deep)
	_glow.position = Vector3(0, 1.35, -18.9) if _moves != null else Vector3(0, 1.8, -16)
	deep.add_child(_glow)
	for x: float in [-2.6, 2.9]:
		var spark: MeshInstance3D = _glow.duplicate() as MeshInstance3D
		spark.scale = Vector3.ONE * 0.16
		spark.position = Vector3(x, 3.45, -1.4)
		_holder.add_child(spark)
		_sparks.append(spark)
	throat_light = OmniLight3D.new()
	throat_light.light_color = Color("62d8ea")
	throat_light.omni_range = 13.0
	throat_light.light_energy = 0.0
	throat_light.position = Vector3(0, 2.2, -7)
	deep.add_child(throat_light)
	# What hangs in the air behind it once it has come up.
	_haze = GulletLook.spume(34, 7.0, Vector3(26, 7, 2), Vector2(0.1, 0.4), 0.0, Vector2(11, 20),
			Color(0.3, 0.52, 0.62, 0.6), 0.0)
	_haze.position = Vector3(0, 8, -15)
	_haze.emitting = false
	add_child(_haze)
	# Water thrown up all along its front, wherever it breaks the surface.
	for spot: Vector4 in [Vector4(-9.5, 0.5, 3.0, 1.0), Vector4(9.5, 0.5, 3.0, 1.0), Vector4(0, 2.6, 6.0, 0.6),
			Vector4(-15.0, 2.5, 4.0, 1.45), Vector4(15.0, 2.5, 4.0, 1.45)]:
		var burst: GPUParticles3D = GulletLook.spume(36, 1.4, Vector3(spot.z, 0.2, 1.2),
				Vector2(1.8, 5.4) * spot.w, 5.5, Vector2(0.9, 2.5), Color(0.66, 0.82, 0.88, 0.6), 0.6)
		burst.position = Vector3(spot.x, GulletArena.WATER, spot.y)
		burst.emitting = false
		add_child(burst)
		_spray.append(burst)
	# It never lies quite still: water slaps up where its arms and its chin go in.
	for spot: Vector4 in [Vector4(-14.5, 5.5, 3.6, 1.0), Vector4(14.5, 5.5, 3.6, 1.0), Vector4(-8.5, 1.8, 2.0, 0.8), Vector4(8.5, 1.8, 2.0, 0.8)]:
		var slap: GPUParticles3D = GulletLook.spume(30, 1.3, Vector3(spot.z, 0.1, 1.0),
				Vector2(1.6, 4.2) * spot.w, 6.0, Vector2(0.5, 1.9), Color(0.72, 0.86, 0.92, 0.5), 0.7)
		slap.position = Vector3(spot.x, GulletArena.WATER, spot.y)
		slap.emitting = false
		add_child(slap)
		_slaps.append(slap)
		_reaches[int(signf(slap.position.x))].append(slap)
	_build_surf()
	# And foam lying round it and round each of its arms.
	for lies: Vector4 in [Vector4(0, -6.5, 46, 24), Vector4(-15.0, 2.5, 12, 11), Vector4(15.0, 2.5, 12, 11)]:
		var foam: MeshInstance3D = GulletLook.foam(Vector2(lies.z, lies.w), 0.6)
		foam.position = Vector3(lies.x, GulletArena.WATER + 0.06, lies.y)
		add_child(foam)
		_foams.append(foam.material_override as ShaderMaterial)


# The white water it stands in: a ragged wall of it along its front and round each arm, thinner
# before the mouth.
func _build_surf() -> void:
	var line: Curve3D = Curve3D.new()
	for spot: Vector2 in [Vector2(6.0, 2.0), Vector2(8.0, 3.2), Vector2(9.5, 6.0), Vector2(12.0, 5.6), Vector2(14.0, 3.8),
			Vector2(17.0, 2.4), Vector2(20.0, 1.4), Vector2(24.0, 0.4)]:
		line.add_point(Vector3(spot.x, 0, spot.y))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1181
	var card: QuadMesh = QuadMesh.new()
	card.center_offset = Vector3(0, 0.5, 0)
	_surf = GulletLook.make(GulletLook.SURF)
	for side: float in [-1.0, 1.0]:
		var sheets: MultiMesh = MultiMesh.new()
		sheets.transform_format = MultiMesh.TRANSFORM_3D
		sheets.mesh = card
		sheets.instance_count = SURF
		for i: int in SURF:
			var at: Vector3 = line.sample_baked(line.get_baked_length() * (i + rng.randf()) / SURF)
			at.z += rng.randf_range(-1.1, 0.6)
			var tall: float = rng.randf_range(1.6, 3.4) * (0.6 if at.x < 8.0 else 1.1)
			sheets.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(tall * rng.randf_range(1.3, 2.0), tall, 1)),
					Vector3(at.x * side, GulletArena.WATER - 0.15, at.z)))
		var wall: MultiMeshInstance3D = MultiMeshInstance3D.new()
		wall.multimesh = sheets
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.material_override = _surf
		add_child(wall)
		_reaches[int(side)].append(wall)


func _plate(at: Vector3, size: Vector3, times: int, holds: float) -> GulletPlate:
	var plate: GulletPlate = GulletPlate.new()
	plate.cracks = times
	plate.holds = holds
	plate.help = 5.0
	plate.rings = [Transform3D(Basis.IDENTITY, Vector3(0, 0, size.z / 2 + 0.35))]
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	plate.add_child(shape)
	_holder.add_child(plate)
	plate.position = at
	var art: String = WHEEL if times > 3 else PLATE
	if ResourceLoader.exists(art):
		_dress_plate(plate, art, signf(at.x))
	else:
		_grey_plate(plate, size)
	var mark: OmniLight3D = OmniLight3D.new()
	mark.light_color = GoldRing.COMES_GLOW
	mark.omni_range = 7.0
	mark.light_energy = 0.0
	mark.position.z = 2.2
	plate.add_child(mark)
	_mark.append(mark)
	return plate


func _dress_plate(plate: GulletPlate, art: String, side: float) -> void:
	var model: Node3D = (load(art) as PackedScene).instantiate() as Node3D
	var big: float = PLATE_SCALE if art == PLATE else 0.82
	# Each leans its point in over the brow.
	model.scale = Vector3(-big if side > 0.0 else big, big, big)
	plate.add_child(model)
	var shell: MeshInstance3D = model.get_node(^"Plate") as MeshInstance3D
	if art == PLATE:
		shell.set_surface_override_material(0, GulletLook.stone(shell.mesh.surface_get_material(0) as BaseMaterial3D))
		shell.set_surface_override_material(1, GulletLook.stone())
	var ring: MeshInstance3D = model.get_node(^"Ring") as MeshInstance3D
	# Mirrored with its plate it would be lit from inside out.
	if side > 0.0 and art == PLATE:
		ring.scale.x = -1.0
	_hinges.append(ring)
	_hoops.append(ring)
	# Brass that the dark doesn't swallow: you have to be able to find it.
	var brass: BaseMaterial3D = ring.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
	brass.emission_enabled = true
	brass.emission = Color("b0803a")
	brass.emission_energy_multiplier = 0.16
	_metals.append(brass)
	ring.material_override = brass


func _grey_plate(plate: GulletPlate, size: Vector3) -> void:
	_lump(plate, Vector3.ZERO, size, STONE.lightened(0.08))
	var hoop: MeshInstance3D = MeshInstance3D.new()
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.62
	ring.outer_radius = 0.9
	hoop.mesh = ring
	hoop.rotation.x = PI / 2
	hoop.position.z = size.z / 2 + 0.3
	hoop.material_override = _coat(GoldRing.GOLD)
	hoop.name = "Ring"
	plate.add_child(hoop)
	_hinges.append(hoop)
	_hoops.append(hoop)
	_metals.append(hoop.material_override)


func all_plates() -> Array[GulletPlate]:
	return [plates[0], plates[1], iron]


## Green where a hook will hold, as everywhere in the mooring.
func show_rings() -> void:
	var all: Array[GulletPlate] = all_plates()
	for i: int in all.size():
		var lit: bool = all[i].is_exposed
		_hoops[i].material_override = _coat(GoldRing.COMES, 0.55) if lit else _metals[i]
		_mark[i].light_energy = 2.2 if lit else 0.0


func mouth() -> Vector3:
	return _holder.to_global(Vector3(0, 3.4, 0.5))


## Keeps whichever of its great arms would lie across [param way], in the arena, under the water.
func keep_off(way: Vector2) -> void:
	for side: int in [-1, 1] as Array[int]:
		var at: Vector3 = position + basis * Vector3(12.5 * side, 0, 3.0)
		for part: Node3D in _reaches[side]:
			part.visible = Vector2(at.x, at.z).distance_to(way) > 8.0


## Half in the water, shut, and nothing but an old arch.
func sleep() -> void:
	_stop()
	_is_awake = false
	_holder.position.y = ASLEEP
	_holder.rotation = Vector3.ZERO
	throat_light.light_energy = 0.0
	_glow.hide()
	for spark: MeshInstance3D in _sparks:
		spark.show()
	_wake_stone(1.0, 0.0)
	_splash(false)
	_flow_to = 0.0
	if _moves != null:
		_rest_in(&"asleep", 0.0)
		_lids.play(&"lids_shut", 0.0)
		return
	for eye: Node3D in eyes:
		eye.scale = Vector3(1, 0.02, 1)
		eye.hide()


func open_eye(which: int) -> void:
	if _lids != null:
		# Each finishes opening before the next begins to matter.
		_lids.queue("lid_opens_%d" % which)
		return
	eyes[which].show()
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
			.tween_property(eyes[which], "scale:y", 1.0, 0.45)


## Up out of the water, and awake.
func rise(seconds: float) -> void:
	_is_awake = true
	_glow.show()
	for spark: MeshInstance3D in _sparks:
		spark.hide()
	_wake_stone(0.0, seconds * 0.6)
	_splash(true)
	_flow = 1.0
	_flow_to = 0.5
	if _moves != null:
		var clip: StringName = &"heave" if seconds > 3.0 else &"surface"
		_act(clip, _moves.get_animation(clip).length / (seconds + 0.9), &"idle")
		_lids.play(&"lids_open", 0.25)
	else:
		for eye: Node3D in eyes:
			eye.show()
			eye.scale.y = 1.0
	_move().tween_property(_holder, "position:y", 0.0, seconds).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(throat_light, "light_energy", 3.0, seconds)
	create_tween().tween_callback(_settle_spray).set_delay(seconds + 1.0)


func dive(seconds: float) -> void:
	_is_awake = false
	_splash(true)
	if _moves != null:
		_act(&"dying" if seconds > 3.5 else &"dive", 1.0, &"asleep")
		_lids.play(&"lids_narrow")
	_move().tween_property(_holder, "position:y", UNDER, seconds) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	create_tween().tween_property(throat_light, "light_energy", 0.0, seconds * 0.6)


func be_under() -> void:
	_stop()
	_holder.position.y = UNDER
	_splash(false)
	_flow = 0.0
	_flow_to = 0.0


## Draws back to spit, [param much] from 0 to 1.
func draw_breath(much: float) -> void:
	if _moves != null:
		if breath <= 0.0 and much > 0.0:
			_act(&"aim", 1.0, &"")
			_lids.play(&"lids_narrow")
	else:
		_holder.rotation.x = -0.1 * much
	breath = much
	throat_light.light_energy = lerpf(3.0, 9.0, much)


func spit() -> void:
	breath = 0.0
	throat_light.light_energy = 3.0
	if _moves != null:
		_act(&"spit", 1.0, &"idle", 0.03)
		_lids.play(&"lids_wide")
		return
	var flung: Tween = create_tween()
	flung.tween_property(_holder, "rotation:x", 0.08, 0.06)
	flung.tween_property(_holder, "rotation:x", 0.0, 0.5)


## Its armour stands open while it gets its breath.
func gape(open: bool) -> void:
	if _moves != null and open != (_open > 0.5):
		if not open and _is_hurt():
			# What was done to it is seen through first.
			_rests = &"idle"
			_moves.clear_queue()
			_moves.queue(&"gasp_out")
			_moves.queue(_rests)
		else:
			_act(&"gasp_in" if open else &"gasp_out", 1.0, &"gasp" if open else &"idle")
			_lids.play(&"lids_narrow" if open else &"lids_open", 0.3)
	_open = 1.0 if open else 0.0
	show_rings()


## Drinks the cistern down, or stops.
func drink(on: bool) -> void:
	if _moves == null:
		return
	_act(&"drink_in" if on else &"drink_out", 1.0, &"drink" if on else &"idle")
	_lids.play(&"lids_wide" if on else &"lids_open", 0.2)


## Puts its weight behind an arm: &"slam", &"sweep", or &"stuck" while one is caught.
func heft(clip: StringName) -> void:
	if _moves == null:
		return
	if LOOPS.has(clip):
		_rest_in(clip, 0.25)
	else:
		_act(clip, 1.0, &"idle")


func roar() -> void:
	if _moves == null:
		return
	_act(&"roar", 1.0, &"idle")
	_lids.play(&"lids_wide", 0.1)


## Gives a little under the chain, and jolts when something cracks.
func flinch(plate: GulletPlate) -> void:
	var way: float = signf(plate.position.x)
	if _moves != null:
		var clip: String = "torn_" if plate.is_torn else "crack_"
		_act(&"lurch" if plate == iron else StringName(clip + ("r" if way > 0.0 else "l")), 1.0, &"", 0.02)
		_lids.play(&"lids_wince")
		_lids.queue(&"lids_open")
		return
	var jolt: Tween = create_tween()
	jolt.tween_property(_holder, "rotation:z", 0.05 * way, 0.07)
	jolt.tween_property(_holder, "rotation:z", 0.0, 0.6).set_trans(Tween.TRANS_ELASTIC) \
			.set_ease(Tween.EASE_OUT)


func _is_hurt() -> bool:
	var now: String = _moves.current_animation
	return now.begins_with("crack") or now.begins_with("torn") or now == "lurch"


func bare_iron(shown: bool) -> void:
	iron.visible = shown
	show_rings()


func _process(delta: float) -> void:
	var all: Array[GulletPlate] = all_plates()
	for i: int in all.size():
		var plate: GulletPlate = all[i]
		if plate.is_torn:
			continue
		var shiver: float = 0.05 * plate.strain if plate.is_pulled else 0.0
		var hangs: Transform3D = _hung(_rest_of(plate))
		# The edge lifts first, and then all of it.
		var away: float = plate.strain * 0.7 + _open * 0.25
		plate.transform = hangs * Transform3D(Basis(Vector3.RIGHT, -0.16 * plate.strain - 0.05 * _open),
				Vector3(0, 0, away) + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shiver)
		_swing(i, plate, delta)
	if _moves == null:
		return
	for i: int in 2:
		_wounds[i].visible = plates[i].is_torn
		_rims[i].visible = plates[i].is_torn
	_hold_strain()
	_flow = move_toward(_flow, _flow_to, delta * 0.16)
	# Most of it as it breaks the surface, and a collar that never quite settles while it is up.
	_foaming = move_toward(_foaming, maxf(_flow, 0.5) if _is_awake and position.y > ASLEEP - 4.0 else 0.0, delta * 0.7)
	for foam: ShaderMaterial in _foams:
		foam.set_shader_parameter(&"much", _foaming * 0.85)
	_surf.set_shader_parameter(&"much", smoothstep(0.0, 0.5, _foaming))
	for slap: GPUParticles3D in _slaps:
		slap.emitting = _foaming > 0.3
	_pouring.set_shader_parameter(&"flow", _flow)
	_deep.set_shader_parameter(&"lit", throat_light.light_energy / 3.0)
	_look_about(delta)


# A ring hangs straight down however the head is turned, and follows the chain when it is pulled.
func _swing(i: int, plate: GulletPlate, delta: float) -> void:
	var wants: float = -1.25 if plate.is_gripped else -plate.rotation.x
	_swing_speed[i] += ((wants - _swings[i]) * (160.0 if plate.is_gripped else 26.0) - _swing_speed[i] * 3.4) * delta
	_swings[i] = clampf(_swings[i] + _swing_speed[i] * delta, -1.45, 0.3)
	_hinges[i].rotation.x = _swings[i] if _moves != null else PI / 2


# Hauling on a plate drags the whole head that way, for as long as it is pulled.
func _hold_strain() -> void:
	var now: StringName = _moves.current_animation
	for i: int in 2:
		var clip: StringName = &"wrench_l" if i == 0 else &"wrench_r"
		if plates[i].is_pulled and now != clip and not _is_hurt():
			_rest_in(clip, 0.35)
		elif now == clip and not plates[i].is_pulled:
			_rest_in(&"gasp" if _open > 0.5 else &"idle", 0.4)
	# With the chain on its iron it is never still, whichever of them is winning.
	if iron.is_gripped and now in [&"idle", &"drink"]:
		_rest_in(&"fight", 0.4)
	elif now == &"fight" and not iron.is_gripped:
		_rest_in(&"drink" if iron.is_braced else &"idle", 0.4)


func _look_about(delta: float) -> void:
	if not _is_awake:
		return
	_blinks_in -= delta
	if _blinks_in <= 0.0:
		_blinks_in = randf_range(3.5, 8.0)
		if not _lids.is_playing():
			_lids.play(&"lids_blink")
	for i: int in _pearls.size():
		var gaze: Vector2 = Vector2.ZERO
		if watches != null:
			var way: Vector3 = (_skeleton.global_basis.inverse() * (watches.global_position + Vector3.UP
					- eyes[i].global_position)).normalized()
			gaze = Vector2(way.x, -way.y) * 0.55
		_pearls[i].set_shader_parameter(&"gaze", gaze.limit_length(0.42))


# Plays [param clip] once and then settles into [param then]. Empty: it holds the end.
func _act(clip: StringName, speed: float, then: StringName, blend: float = 0.18) -> void:
	_moves.play(clip, blend, speed)
	_moves.clear_queue()
	if not then.is_empty():
		_rests = then
	_moves.queue(_rests)


func _rest_in(clip: StringName, blend: float) -> void:
	_rests = clip
	_moves.clear_queue()
	_moves.play(clip, blend)


# Where something fixed to its skull is now, from where it sits at rest.
func _hung(at: Vector3) -> Transform3D:
	if _skeleton == null:
		return Transform3D(Basis.IDENTITY, at)
	var moved: Transform3D = _skeleton.get_bone_global_pose(_bone) * _skeleton.get_bone_global_rest(_bone).affine_inverse()
	var seat: Transform3D = Transform3D(Basis.IDENTITY, SEATED)
	return seat * moved * seat.affine_inverse() * Transform3D(Basis.IDENTITY, at)


func _wake_stone(to: float, seconds: float) -> void:
	if _stone == null:
		return
	if seconds <= 0.0:
		_stone.set_shader_parameter(&"asleep", to)
		return
	create_tween().tween_property(_stone, "shader_parameter/asleep", to, seconds)


func _splash(on: bool) -> void:
	_haze.emitting = on
	for burst: GPUParticles3D in _spray:
		burst.amount_ratio = 1.0
		burst.emitting = on


func _settle_spray() -> void:
	for burst: GPUParticles3D in _spray:
		burst.amount_ratio = 0.55


func _rest_of(plate: GulletPlate) -> Vector3:
	if plate == iron:
		return IRON
	return Vector3(CHEEK.x * (-1.0 if plate == plates[0] else 1.0), CHEEK.y, CHEEK.z)


func _move() -> Tween:
	_stop()
	_moving = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	return _moving


func _stop() -> void:
	if _moving != null:
		_moving.kill()
	_moving = null


func _lump(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var lump: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	lump.mesh = box
	lump.position = at
	lump.material_override = _coat(tint)
	parent.add_child(lump)
	return lump


func _coat(tint: Color, glows: float = 0.0) -> StandardMaterial3D:
	var coat: StandardMaterial3D = StandardMaterial3D.new()
	coat.albedo_color = tint
	coat.roughness = 0.8
	if glows > 0.0:
		coat.emission_enabled = true
		coat.emission = GoldRing.COMES_GLOW
		coat.emission_energy_multiplier = glows
	return coat
