class_name ChestCues
extends CueHandler
## The treasure chest's big moment, as in Ocarina of Time (#152). A
## [TreasureChest] plays [code]data/dialogue/chest.dlg[/code] when it's
## opened, and these cues stage it:
##
## [codeblock]
## @open                you step up to the chest, the camera looks over your
##                      shoulder, you open it: the lid creaks up and the
##                      light pours out
## @hold_up             you turn round and hold the treasure up over your
##                      head, spinning slowly in the light, with a fanfare
## @hold_up frying_pan  you hold that up, no chest needed: a gift (the
##                      heron's pan), by its item or tool id
## @hold_up herring away  as a gift, but facing away from whoever you're
##                      talking to (with nobody there, turning round): for
##                      something handed over a counter, where the view from
##                      in front would be from inside the stall
## @hold_up frying_pan uneasy  as a gift, but nobody is glad of it: held in
##                      your hands, a worried face and a tune that doesn't
##                      come home
## @put_away            you lower it, and the camera's back as it was
## [/codeblock]
##
## The treasure stays held up while the lines are read, until
## [code]@put_away[/code] or the end of the script. The script gives it
## ([code]set has_frying_pan[/code]: see [member HandTool.owned_flag]).

## The soft glow behind a treasure held up: a round spot facing the camera.
const HALO_SHADER: Shader = preload("res://shaders/sparkle.gdshader")
## The colour of a treasure's light: the gold of an opened chest.
const TREASURE_GOLD: Color = Color(1.0, 0.76, 0.4)
## And the light on something you would rather not have found.
const UNEASY_GLOW: Color = Color(0.73, 0.79, 0.94)
## How far round the camera stands for that, and how far it is turned to and fro, in degrees.
const UNEASY_ANGLE: float = -28.0
const UNEASY_ROCK: float = 38.0
## How far a model is turned about its forward axis to stand it up, in
## degrees: our Meshy tools and pans lie along X, the knife's point and the
## pans' handles at +X or -X. The knife stands point up, a pan handle up.
const TOOL_TURN_DEGREES: float = -90.0
## How far above where the cheer has your wrists a treasure's bottom is, in
## metres: your palms press on its sides just over them.
const PALMS_UP: float = 0.03
## And your right fist round a handle, from your shoulder: out, up and forward.
const FIST: Vector3 = Vector3(0.15, 0.13, -0.2)
const HELD_RADIUS: float = 0.018
## Where your palms press on the sides of what you hold: this far up from its
## bottom, and this far in from its widest, so they touch it.
const HOLD_AT: float = 0.05
const GIVE: float = 0.012
## A hand that isn't closed on anything, or lies flat on a side of it.
const EASY: Vector3 = Vector3(14, 18, 12)

## The player who opens chests.
@export var player: Player3D
## How long after you start opening it the lid lifts, in seconds: when the
## hands reach it in the animation.
@export var lid_delay: float = 0.55
## The animation of opening a chest, and how long it plays.
@export var open_animation: StringName = &"Chest_Open"
@export var open_animation_seconds: float = 1.95
## How long your arms take to go up with the treasure, in seconds, and how
## long the treasure takes to pop in, in your hands.
@export var rise_seconds: float = 0.9
@export var pop_seconds: float = 0.3
## How far above where the hands meet the treasure floats, in metres, and how
## far it bobs up and down as it floats, and how fast (bobs a second).
@export var above_hands: float = 0.33
@export var bob_height: float = 0.03
@export var bob_rate: float = 0.6
## How fast the treasure spins while it's held up, in turns a second.
@export var spin_turns: float = 0.22
## How far your head turns to look at the camera while you hold the
## treasure up: 0 not at all, 1 straight at it.
@export_range(0.0, 1.0) var look_at_camera: float = 0.85
## Where the camera stands for a gift held up without a chest: how far in
## front of you, how high (above your head, looking down at you and what
## you hold up), and how far round to one side, in degrees.
@export var gift_shot_distance: float = 2.3
@export var gift_shot_height: float = 2.5
@export var gift_shot_angle: float = 40.0
## The lid creaking up, and the fanfare as the treasure is held up.
@export var creak: AudioStream
@export var fanfare: AudioStream
## Plays [member fanfare] just as it's given, not the private recording of a treasure:
## for something handed over where there's nothing to celebrate.
@export var quiet_gift: bool = false
## What is played instead when you would rather not have found it.
@export var uneasy: AudioStream = preload("res://assets/audio/combat/orchestra/uneasy.ogg")

## The chest being opened now, or null.
var _chest: TreasureChest = null
## The treasure being held up, or null.
var _treasure: Node3D = null
var _turn: Node3D
var _upright: Basis
var _show_time: float
var _lift: float = 1.0
var _rise: Tween
var _sound: AudioStreamPlayer = null
## The camera's mark for a gift held up without a chest, or null.
var _gift_shot: Node3D = null
## The shot the camera was holding before the scene began (the captain's
## conversation by the stove), to go back to after; null for the free camera.
var _shot_before: Node3D = null
## Whether a scene is under way (a chest opening or a gift held up), so the
## shot from before it is remembered once, not replaced by its own shots.
var _staging: bool = false
## What your head was watching before you looked at the camera, and how
## far it was turned, to put back.
var _watch_before: Node3D = null
var _turn_before: float = 0.0
var _looking: bool = false
var _troubled: bool = false
## The hands on the treasure, the left then the right (on a handle, the right
## is a fist and the left is free); and the marks that say where each goes.
var _hands: Array[HandHold] = []
var _marks: Array[Marker3D] = []
## See [member HandTool.hold_up_handle].
var _handle: float = 0.0
## See [member Item.hold_up_handle_off], in the model's own metres.
var _handle_off: float = 0.0


func _ready() -> void:
	super._ready()
	creak = FoleyPreview.recording("chest", creak)
	if not quiet_gift:
		fanfare = FoleyPreview.recording("treasure", fanfare)
	_sound = AudioStreamPlayer.new()
	_sound.name = "ChestSound"
	add_child(_sound)


func _process(delta: float) -> void:
	if not is_instance_valid(_treasure):
		return
	# Turn only the prize, keeping the halo behind it. Ease past the front
	# of each revolution so the face is clear when the pickup text appears.
	_show_time += delta
	var phase: float = TAU * spin_turns * _show_time
	phase -= 0.69 * sin(phase)
	if _troubled:
		# Turned over in the light, not shown off.
		phase = deg_to_rad(UNEASY_ROCK) * sin(_show_time * 1.1)
	_turn.basis = Basis(Vector3.UP, phase) * _upright
	_place_hands()
	if _lift < 1.0 and is_instance_valid(_chest):
		var start: Vector3 = _chest.item_spot().global_position
		var high: Vector3 = start + Vector3.UP * 0.86
		var over: Vector3 = player.global_position + Vector3.UP * 1.85
		_treasure.global_position = start.bezier_interpolate(high, over, hands_point(), _lift)
		return
	_treasure.global_position = hands_point()
	if _hands.is_empty():
		_treasure.global_position += Vector3.UP * bob_height \
				* sin(maxf(_show_time, 0.0) * TAU * bob_rate)


## Where the treasure's middle is: [member above_hands] over your hands, or over
## your head without a character. Something gripped rests on your palms, or has its
## handle in your right fist.
func hands_point() -> Vector3:
	var model: CharacterModel = _character()
	if model != null and not _hands.is_empty() and is_instance_valid(_treasure):
		var box: AABB = _bounds_of(_turn)
		# How far its middle is above its bottom, as it stands.
		var half: float = -(box.position.y + _turn.position.y)
		if _handle > 0.0:
			# Forward of your shoulder, so your forearm runs forward and the
			# handle stands square across it.
			var turned: Basis = model.global_basis.orthonormalized()
			var fist: Vector3 = _bone_at(model, "upperarm_r") + turned * FIST
			return fist - _to_handle()
		var between: Vector3 = (_wrist(model, true) + _wrist(model, false)) / 2.0
		return between + Vector3.UP * (PALMS_UP + half)
	if model != null:
		return model.held_point() + Vector3.UP * above_hands
	return player.global_position + Vector3.UP * 2.0 if is_instance_valid(player) \
			else Vector3.ZERO


# From the treasure's middle to where the fist takes its handle, as it stands now: it
# leans with the camera, and a pan's handle is set off its middle line.
func _to_handle() -> Vector3:
	var box: AABB = _bounds_of(_turn)
	var up_it: float = box.position.y + _turn.position.y + box.size.y * _handle
	return _treasure.global_basis * Vector3(0.0, up_it, 0.0) \
			+ _turn.global_basis * Vector3(0.0, _handle_off, 0.0)


## Your hands on what's held up, the left then the right: for tests.
func hands() -> Array[HandHold]:
	return _hands


func cues() -> Array[StringName]:
	return [&"open", &"hold_up", &"put_away"]


## The treasure held up, or null.
func treasure() -> Node3D:
	return _treasure if is_instance_valid(_treasure) else null


func _perform(cue: StringName, args: PackedStringArray) -> void:
	if not is_instance_valid(player):
		warn("@%s needs the player (ChestCues' Player)" % cue)
		return
	if cue == &"put_away":
		_put_away()
		return
	if cue == &"hold_up" and not args.is_empty():
		_troubled = args.has("uneasy")
		_hold_up_gift(StringName(args[0]), args.has("close"), args.has("away"))
		return
	var chest: TreasureChest = TreasureChest.opening_in(get_tree())
	if chest == null:
		warn("@%s: no chest is being opened" % cue)
		return
	_chest = chest
	match cue:
		&"open":
			_open(chest)
		&"hold_up":
			_hold_up(chest)


func _open(chest: TreasureChest) -> void:
	var held: int = hold()
	var stand: Marker3D = chest.stand_mark()
	player.global_position = stand.global_position
	player.velocity = Vector3.ZERO
	player.face_towards(chest.global_position)
	player.reset_physics_interpolation()
	_begin_staging()
	player.camera_rig.hold_shot(chest.open_shot(), true)
	if is_skipping():
		chest.swing_open(true)
		release(held)
		return
	var model: CharacterModel = _character()
	if model != null:
		model.act(open_animation, 0.0, 0.0, open_animation_seconds, CharacterModel.Pose.IDLE)
	await pause(lid_delay, held)
	if not is_holding(held):
		return
	_play(creak)
	chest.swing_open()
	await pause(chest.open_seconds + 0.3, held)
	release(held)


func _on_skip_started() -> void:
	_sound.stop()
	if is_instance_valid(_chest):
		_chest.swing_open(true)


func _hold_up(chest: TreasureChest) -> void:
	if chest.coins > 0:
		_raise(_souvenir(false), chest.hold_shot(), chest.get_parent())
		return
	if chest.contents == null and chest.item == null and chest.keepsake != null:
		var book: Node3D = _treasure_of("", Vector3(0.3, 0.21, 0.04), Color.SADDLE_BROWN, 0.0)
		var turn: Node3D = book.get_node(^"Turn") as Node3D
		if chest.keepsake.model != null:
			(turn.get_node(^"Greybox") as Node3D).hide()
			turn.add_child(chest.keepsake.model.instantiate())
		_raise(book, chest.hold_shot(), chest.get_parent())
		return
	var holds_item: bool = chest.contents == null and chest.item != null
	var prize: Node3D = make_item_treasure(chest.item) if holds_item \
			else make_treasure(chest.contents)
	_raise(prize, chest.hold_shot(), chest.get_parent())


# Holds up [param id] (an item's or a tool's), handed over rather than found
# in a chest, with the camera looking at you from in front, a little to one
# side. [param away] turns you round for it.
func _hold_up_gift(id: StringName, close_up: bool = false, away: bool = false) -> void:
	var catalog: Catalog = Catalog.load_default()
	var treasure_node: Node3D = null
	var tool: HandTool = catalog.find_tool(id)
	var item: Item = catalog.find_item(id)
	if id == &"island_map":
		treasure_node = _souvenir(true)
	elif tool != null:
		treasure_node = make_treasure(tool)
	elif item != null:
		treasure_node = make_item_treasure(item)
	else:
		warn("@hold_up: there's no item or tool called '%s'" % id)
		return
	_gift_shot = Camera3D.new() if close_up else Marker3D.new()
	_gift_shot.name = "GiftShot"
	player.add_child(_gift_shot)
	var front: Vector3 = _away_from_them() if away else player.facing
	var round_by: Vector3 = front.rotated(Vector3.UP, deg_to_rad(
			UNEASY_ANGLE if _troubled else gift_shot_angle))
	var head: Vector3 = player.global_position + Vector3.UP * (1.35 if close_up else 1.75)
	var distance: float = 1.65 if close_up else gift_shot_distance
	var height: float = 1.53 if close_up else gift_shot_height
	var at: Vector3 = clear_of_walls(head, player.global_position + round_by * distance
			+ Vector3.UP * height)
	if close_up:
		# Keep the raised treasure above the text even when the wall shortens the shot.
		(_gift_shot as Camera3D).fov = clampf(rad_to_deg(2.0 * atan2(.74, at.distance_to(head))), 1, 160)
	_gift_shot.global_transform = Transform3D(Basis.looking_at(head - at, Vector3.UP), at)
	if _troubled:
		var light: OmniLight3D = treasure_node.get_node(^"Light") as OmniLight3D
		light.light_color = UNEASY_GLOW
		light.position = Vector3(0.35, 0.25, 0.4)
		light.light_energy = 1.1
		(treasure_node.get_node(^"Halo") as MeshInstance3D).hide()
	_raise(treasure_node, _gift_shot, player.get_parent())


# Away from whoever you're talking to, so a second gift doesn't turn you back into their
# stall. With nobody there, away from what you're facing.
func _away_from_them() -> Vector3:
	var talk: Conversation = Conversation.find(player)
	if talk != null and talk.partner != null:
		var way: Vector3 = (player.global_position - talk.partner.global_position) \
				.slide(Vector3.UP)
		if way.length() > 0.1:
			return way.normalized()
	return -player.facing


## Where a camera wanting to stand at [param want] can, looking at
## [param from]: there, or pulled in short of the first wall between them,
## like a spring arm, so it never ends up outside the room.
func clear_of_walls(from: Vector3, want: Vector3) -> Vector3:
	if not is_inside_tree() or not is_instance_valid(player):
		return want
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, want)
	query.exclude = [player.get_rid()]
	query.collision_mask &= ~(IslandPiece.SOLID_LAYER | TreePlanter.LENS_LAYER)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return want
	var wall: Vector3 = hit["position"]
	return wall + (from - wall).normalized() * 0.25


# Holds [param treasure_node] up as your arms go up, with the fanfare and the
# camera at [param shot]. A chest treasure rises from the interior before the
# cut. A gift starts directly in the hands.
func _raise(treasure_node: Node3D, shot: Node3D, world: Node) -> void:
	var held: int = hold()
	_begin_staging()
	if is_instance_valid(_treasure):
		_treasure.queue_free()
	_treasure = treasure_node
	world.add_child(_treasure)
	_treasure.global_basis = shot.global_basis.orthonormalized()
	_turn = _treasure.get_node(^"Turn") as Node3D
	_handle = _treasure.get_meta(&"handle", 0.0)
	_let_go()
	if _troubled:
		# Only what nobody is glad of is gripped. A prize floats and spins clear of
		# your hands, or it would turn through your fingers.
		_take_hold()
	# Cookware uses its full kitchen size. Fit the displayed copy between
	# the raised hands and the top of the shot, including the handle.
	var extent: Vector3 = _bounds_of(_turn).size
	var span: float = maxf(extent.y, Vector2(extent.x, extent.z).length())
	var off_share: float = _treasure.get_meta(&"handle_off", 0.0)
	_handle_off = off_share * maxf(extent.x, maxf(extent.y, extent.z))
	var yaw: float = _treasure.get_meta(&"yaw", 0.0)
	_upright = Basis(Vector3.UP, deg_to_rad(yaw)) \
			* _turn.basis.scaled(Vector3.ONE * (0.46 / maxf(0.46, span)))
	_show_time = -rise_seconds - (0.65 if _chest != null else 0.0)
	_lift = 1.0
	if is_instance_valid(_chest) and not is_skipping():
		_lift = 0.0
		_treasure.global_position = _chest.item_spot().global_position
		_treasure.scale = Vector3.ONE * 0.12
		var lift: Tween = _treasure.create_tween().set_parallel()
		lift.tween_property(self, "_lift", 1.0, 0.65 + rise_seconds)
		lift.tween_property(_treasure, "scale", Vector3.ONE, 0.85)
		await pause(0.65, held)
		if not is_holding(held):
			return
	else:
		_treasure.global_position = hands_point()
	player.face_towards(shot.global_position)
	player.camera_rig.hold_shot(shot, true)
	var model: CharacterModel = _character()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if model != null and camera != null and not _looking:
		_looking = true
		_watch_before = model.watch
		_turn_before = model.head_turn
		model.watch = camera
	if is_skipping():
		if model != null:
			model.hold_up = 1.0
			if _looking:
				model.head_turn = look_at_camera
		release(held)
		return
	_play(uneasy if _troubled else fanfare)
	if _troubled:
		_wear(&"worried")
	var rise: Tween = create_tween().set_parallel()
	_rise = rise
	if _chest == null:
		_treasure.scale = Vector3.ONE * 0.01
		rise.tween_property(_treasure, "scale", Vector3.ONE, pop_seconds) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if model != null:
		rise.tween_property(model, "hold_up", 1.0, rise_seconds) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if _looking:
			rise.tween_property(model, "head_turn", look_at_camera, rise_seconds) \
					.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await pause(rise_seconds, held)
	release(held)


# Notes the shot the camera holds before a scene, once, so the scene's own
# shots (the chest's, the gift's) aren't mistaken for it.
func _begin_staging() -> void:
	if _staging:
		return
	_staging = true
	_shot_before = player.camera_rig.held_shot()


## The model of [param tool] to hold up, standing on end and turning (the
## knife point up, #207): its own model when it has one, otherwise a greybox
## bar in its colour. Freed by whoever adds it.
static func make_treasure(tool: HandTool) -> Node3D:
	if tool == null:
		return _treasure_of("", Vector3(0.15, 0.6, 0.06), Color.WHITE, 0.0)
	var treasure: Node3D = _treasure_of(tool.model_path, tool.model_size, tool.color,
			tool.hold_up_turn_degrees)
	treasure.set_meta(&"handle", tool.hold_up_handle)
	return treasure


## The model of [param item] to hold up (the captain's pot): its own model
## stood on end, handle up, turning on the spot; otherwise a greybox block.
static func make_item_treasure(item: Item) -> Node3D:
	var own: bool = item.hold_up_path.is_empty()
	var size: Vector3 = item.model_size if own else item.hold_up_size
	var treasure: Node3D = _treasure_of(item.model_path if own else item.hold_up_path, size,
			item.color, item.hold_up_turn_degrees)
	if is_zero_approx(item.hold_up_turn_degrees):
		# Something already upright rests on the hands, clear of your face.
		(treasure.get_node(^"Turn") as Node3D).position.y = size.y * 0.5
	treasure.set_meta(&"handle", item.hold_up_handle)
	treasure.set_meta(&"yaw", item.hold_up_yaw_degrees)
	treasure.set_meta(&"handle_off", item.hold_up_handle_off)
	return treasure


# A treasure to hold up: the model at [param path] fitted into [param size]
# (a greybox block in [param tint] without it), lit and haloed, its middle on
# the hands. [param turn_degrees] turns it about its forward axis to stand it
# up (a knife point up, a pot handle up).
static func _treasure_of(path: String, size: Vector3, tint: Color,
		turn_degrees: float) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Treasure"
	# What stands it on end: its length (X, for our Meshy models) turned up.
	var turn: Node3D = Node3D.new()
	turn.name = "Turn"
	turn.rotation_degrees.z = turn_degrees
	root.add_child(turn)
	var bar: MeshInstance3D = MeshInstance3D.new()
	bar.name = "Greybox"
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	bar.mesh = box
	var colour: StandardMaterial3D = StandardMaterial3D.new()
	colour.albedo_color = tint
	colour.metallic = 0.4
	bar.material_override = colour
	turn.add_child(bar)
	# Lit as a treasure is, in the chest's gold: a light of its own, and a
	# small soft halo behind it.
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "Light"
	light.light_color = TREASURE_GOLD
	light.light_energy = 0.6
	light.omni_range = 1.2
	# On the camera's side of it, or a solid thing shows only its dark back.
	light.position.z = 0.3
	root.add_child(light)
	var halo_mesh: QuadMesh = QuadMesh.new()
	halo_mesh.size = Vector2(0.55, 0.55)
	var halo_material: ShaderMaterial = ShaderMaterial.new()
	halo_material.shader = HALO_SHADER
	halo_material.set_shader_parameter(&"colour", TREASURE_GOLD)
	halo_material.set_shader_parameter(&"energy", 0.6)
	halo_mesh.material = halo_material
	var halo: MeshInstance3D = MeshInstance3D.new()
	halo.name = "Halo"
	halo.position.z = -0.23
	halo.mesh = halo_mesh
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)
	if not path.is_empty():
		var model: ThirdPartyModel = ThirdPartyModel.new()
		model.name = "Model"
		model.fit_size = size
		model.stand_ins = [bar]
		# Its middle on the hands, so it turns on the spot rather than round a
		# point off to one side (the pot orbited round its bowl, #207).
		model.dressed.connect(func(shown: bool) -> void:
			if shown:
				model.position = -_bounds_of(model).get_center())
		turn.add_child(model)
		model.path = path
	return root


# Puts your hands to the treasure: both palms under it, or your right fist round
# its handle. Nothing without hands that have fingers (the greybox).
func _take_hold() -> void:
	_let_go()
	var model: CharacterModel = _character()
	if model == null or model.skeleton == null or model.finger_bones().is_empty():
		return
	for left: bool in [true, false]:
		var mark: Marker3D = Marker3D.new()
		add_child(mark)
		var hand: HandHold = null
		if _handle > 0.0 and not left:
			hand = HandClasp.close_on(model, left, mark, HELD_RADIUS)
		else:
			hand = HandHold.take(model, left, mark)
			hand.curl = EASY
			hand.palm_out = 0.012
		if hand == null:
			mark.queue_free()
			continue
		hand.amount = 0.0
		hand.body = model
		# Out to the side and down, as the cheer has them; these face -Z.
		hand.elbow_pole = Vector3(-1.0 if left else 1.0, -0.6, 0.0)
		if _handle > 0.0 and not left:
			hand.elbow_pole = Vector3(0.6, -1.0, 0.0)
		_hands.append(hand)
		_marks.append(mark)


# Moves the hands' marks with the treasure, and the hands to them as your arms
# go up.
func _place_hands() -> void:
	var model: CharacterModel = _character()
	if model == null or _hands.is_empty():
		return
	var box: AABB = _bounds_of(_turn)
	var middle: Vector3 = hands_point()
	var half: float = -(box.position.y + _turn.position.y)
	var across: Vector3 = model.global_basis.x.normalized()
	for index: int in _hands.size():
		var hand: HandHold = _hands[index]
		if not is_instance_valid(hand):
			continue
		hand.amount = model.hold_up
		var left: bool = index == 0
		var forearm: Vector3 = _wrist(model, left) - _elbow(model, left)
		var clasp: HandClasp = hand as HandClasp
		if clasp != null:
			var grip: Vector3 = middle + _to_handle()
			var along: Vector3 = _treasure.global_basis.y.normalized()
			# The forearm as it will be: up from an elbow hanging under the fist.
			forearm = -model.global_basis.z.normalized() + Vector3.UP * 0.6
			_marks[index].global_transform = Transform3D(
					HandClasp.rolled(along, clasp.finger_way(), forearm, -across), grip)
			continue
		var side: float = -1.0 if left else 1.0
		# The palm faces in and a little up, the fingers carry on from the forearm:
		# the way a wrist holds something up without being bent back.
		var out: Vector3 = (Vector3.UP * 0.3 - across * side).normalized()
		var fingers: Vector3 = forearm.slide(out).normalized()
		var at: Vector3 = _wrist(model, left) + fingers * hand.palm_along
		if _handle <= 0.0:
			# By how wide it is across you, so a pan seen edge on has your hands at it too.
			var lies: Basis = _treasure.global_basis.orthonormalized()
			var span: float = absf(lies.x.dot(across)) * box.size.x \
					+ absf(lies.z.dot(across)) * box.size.z
			var wide: float = clampf(span * 0.5 - GIVE, 0.02, 0.24)
			at = middle + across * side * wide + Vector3.UP * (HOLD_AT - half)
		_marks[index].global_transform = Transform3D(
				Basis(fingers.cross(out), fingers, out), at)


func _let_go() -> void:
	for hand: HandHold in _hands:
		if is_instance_valid(hand):
			hand.queue_free()
	for mark: Marker3D in _marks:
		if is_instance_valid(mark):
			mark.queue_free()
	_hands.clear()
	_marks.clear()


# Where the clip has your wrist, or your right elbow, before the hands are put
# on anything.
func _wrist(model: CharacterModel, left: bool) -> Vector3:
	return _bone_at(model, "hand_l" if left else "hand_r")


func _elbow(model: CharacterModel, left: bool) -> Vector3:
	return _bone_at(model, "lowerarm_l" if left else "lowerarm_r")


func _bone_at(model: CharacterModel, bone: String) -> Vector3:
	var rig: Skeleton3D = model.skeleton
	return rig.global_transform * rig.get_bone_global_pose(
			rig.find_bone(model.bone_name(bone))).origin


# Lowers whatever's held up: it's gone (it's on your toolbar by now), your
# arms come down, the camera's back as it was, and a chest's light settles.
func _put_away() -> void:
	if _rise != null and _rise.is_valid():
		_rise.kill()
	if is_instance_valid(_treasure):
		_treasure.queue_free()
	_treasure = null
	_let_go()
	if _troubled:
		_troubled = false
		_wear(&"")
	var model: CharacterModel = _character()
	if model != null and model.hold_up > 0.0:
		create_tween().tween_property(model, "hold_up", 0.0, 0.35)
	if model != null and _looking:
		# Your head goes back to what it was watching before. What it watches is
		# given back at once, not when the turn is done: a talk can end on this
		# line, and it must find the head its own to let go (#1062).
		model.watch = _watch_before if is_instance_valid(_watch_before) else null
		# Through turn_head, so that a talk letting go of the head replaces this turn.
		model.turn_head(_turn_before, 0.35)
	_looking = false
	_watch_before = null
	if is_instance_valid(player):
		# Back to the shot from before (the conversation's), or the free camera.
		if is_instance_valid(_shot_before):
			player.camera_rig.hold_shot(_shot_before, true)
		else:
			player.camera_rig.release_shot(true)
	_shot_before = null
	_staging = false
	if is_instance_valid(_gift_shot):
		_gift_shot.queue_free()
	_gift_shot = null
	if is_instance_valid(_chest):
		_chest.settle()
	_chest = null


func _on_ended(_tree_id: StringName) -> void:
	if _chest != null or is_instance_valid(_treasure) or is_instance_valid(_gift_shot):
		_put_away()


func _character() -> CharacterModel:
	if not is_instance_valid(player):
		return null
	return player.get_node_or_null("Model/Character") as CharacterModel


func _wear(mood: StringName) -> void:
	var model: CharacterModel = _character()
	var face: FacePerformer = model.get_node_or_null("Face") as FacePerformer if model != null else null
	if face != null:
		face.set_mood(mood)


func _play(stream: AudioStream) -> void:
	if stream == null:
		return
	_sound.stream = stream
	_sound.play()


# Visible geometry in the parent's axes, ignoring the current placement.
static func _bounds_of(model: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var to_model: Transform3D = Transform3D.IDENTITY
		var at: Node = mesh
		while at != model and at != null:
			to_model = (at as Node3D).transform * to_model
			at = at.get_parent()
		var part: AABB = to_model * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return Transform3D(model.basis, Vector3.ZERO) * box


# A rolled chart and a tied coin purse share the usual treasure light and turn.
static func _souvenir(chart: bool) -> Node3D:
	var prize: Node3D = _treasure_of("", Vector3.ONE, Color.WHITE, 0.0)
	var turn: Node3D = prize.get_node(^"Turn") as Node3D
	(turn.get_node(^"Greybox") as Node3D).hide()
	if chart:
		turn.rotation_degrees.z = 63.0
		_band(turn, 0.045, 0.045, 0.41, 0.0, Color("f4ce8e"))
		for side: float in [-1.0, 1.0]:
			_band(turn, .046, .046, .006, .184 * side, Color("804334"))
			_band(turn, .032, .032, .009, .205 * side, Color("906637"))
			_band(turn, .025, .025, .012, .205 * side, Color("f4ce8e"))
		_band(turn, .048, .048, .039, 0, Color("8d2e1c"))
		_band(turn, .051, .051, .009, 0, Color.GOLD)
	else:
		var leather: Color = Color("8c3822")
		_band(turn, .122, .082, .06, -.082, leather)
		_band(turn, .115, .122, .082, -.011, leather)
		_band(turn, .049, .115, .069, .064, leather)
		_band(turn, .079, .049, .055, .126, leather)
		_band(turn, .06, .061, .021, .098, Color.GOLD)
		_band(turn, .065, .065, .012, .154, Color.GOLD)
	return prize


static func _band(parent: Node3D, top: float, bottom: float, height: float,
		y: float, tint: Color) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 24
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = .65 if tint == Color.GOLD else .0
	mesh.material = material
	part.mesh = mesh
	part.position.y = y
	parent.add_child(part)
