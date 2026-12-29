extends RefCounted
## Dare the crossing. Reach up while planted, gather over both boots, push off the
## right toe last, then let the hips trail the rope. Thumb closes last and peels first.
## Only blends existing Blender takes. The rope follows the drawn right palm.

## Refresh the rope here so it sees the same animation sample as the drawn hand.
signal palm_placed

var _hero: Player3D
var _model: Node3D
var _kid: CharacterModel
var _layer: CatchLayer
var _hair: HairSprings
var _normal: float
var _wind: Tween
var _upright: Tween
var _seat: Vector3
var _contact: Vector3
var _holding: bool


func setup(hero: Player3D) -> void:
	_hero = hero
	_model = hero.get_node(^"Model") as Node3D
	_kid = _model.get_node(^"Character") as CharacterModel
	_kid.learn(&"Hook_Hang", Grapple.CLIPS[&"Hook_Hang"])
	if is_instance_valid(_kid.skeleton):
		_prepare()


func _prepare() -> void:
	_layer = CatchLayer.new()
	_kid.skeleton.add_child(_layer)
	_layer.fit(_kid)


func take(face: Vector3) -> void:
	if _upright != null:
		_upright.kill()
	_hero.turn_towards(_hero.global_position + face, 0.17)
	_holding = _kid.direct(&"Hook_Hang", &"loop", 0.0, 0.30)
	_contact = _hero.global_position + Vector3.UP * 1.65
	if not _holding or not is_instance_valid(_kid.skeleton):
		return
	_seat = _kid.knife_contact()
	_kid.hands_placed.connect(_place)
	_place()
	if not is_instance_valid(_layer):
		_prepare()
	_layer.begin()
	var springs: HairSprings = _kid.skeleton.get_node_or_null(^"HairSprings") as HairSprings
	if springs != null:
		if _wind != null:
			_wind.kill()
		if _hair != springs:
			_hair = springs
			_normal = springs.influence
		_wind = springs.create_tween()
		_wind.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_wind.tween_property(springs, ^"influence", _normal * 0.065, 0.10)


func ride(age: float, up: Vector3, face: Vector3, speed: float, delta: float) -> void:
	if is_instance_valid(_layer):
		_layer.age = age
		_layer.step = delta
	if age < 0.29:
		return
	var load: float = smoothstep(0.29, 0.55, age)
	var trail: float = clampf(speed * 0.016, -0.1, 0.1)
	var axis: Vector3 = Vector3.UP.lerp((up + face * trail).normalized(), load)
	ChainSwing.lean(_model, axis, face, 14.0, delta)


## Ease the thumb free in the last sixth of a second before a planned leap.
func anticipate(seconds_left: float) -> void:
	if is_instance_valid(_layer):
		_layer.last_lead = _layer.lead
		_layer.lead = clampf(0.17 - seconds_left, 0.0, 0.17)


func release(speed: Vector3) -> void:
	if _kid.hands_placed.is_connected(_place):
		_kid.hands_placed.disconnect(_place)
	if is_instance_valid(_layer):
		_layer.peel()
	if _holding:
		var blend: float = lerpf(0.38, 0.29, smoothstep(1.0, 6.0, speed.length()))
		_kid.direct(&"Drop_Down", &"hold", 0.0, blend)
	_upright = ChainSwing.stand_up(_model)


func land() -> void:
	if is_instance_valid(_layer):
		_layer.finish()
	if _holding:
		_kid.release_pose(0.32)
		_holding = false
	if is_instance_valid(_hair):
		_wind.kill()
		_wind = _hair.create_tween()
		_wind.tween_interval(0.16)
		_wind.tween_property(_hair, ^"influence", _normal, 0.36).set_trans(Tween.TRANS_SINE)


func palm() -> Vector3:
	if _holding:
		return _contact
	return _hero.get_global_transform_interpolated().origin + Vector3.UP * 1.65


func _place() -> void:
	if is_instance_valid(_kid.right_hand):
		_contact = _kid.right_hand.global_transform * _seat
		palm_placed.emit()


# Layer the twin's own jump under the reaching torso until the rope takes the weight.
# Playback is independent of the arm clip. Leap_Up leaves the ground at 0.13 seconds.
class CatchLayer extends SkeletonModifier3D:
	var age: float = 0.0
	var step: float = 0.0
	var lead: float = 0.0
	var last_lead: float = 0.0
	var _landing: bool = false
	var _settling: Array[int] = []
	var _air: Dictionary[int, Quaternion] = {}
	var open: float = 0.0
	var fade: float = 0.0
	var _ready_hand: Dictionary[int, Quaternion] = {}
	var _locks: Dictionary[int, Quaternion] = {}
	var _jump: Animation
	var _legs: Dictionary[int, int] = {}
	var _start: Dictionary[int, Quaternion] = {}
	var _hips: int = -1
	var _height: int = -1
	var _toe: int = -1
	var _bank: float
	var _from: Vector3
	var _grip: Dictionary[int, Quaternion] = {}
	var _lag: Dictionary[int, float] = {}
	var _opening: bool = false
	var _riding: bool = false
	var _ease: Tween
	var _settle: Tween

	func fit(kid: CharacterModel) -> void:
		var rig: Skeleton3D = kid.skeleton
		# The off hand opens from the airborne pose as the feet take the weight.
		for joint: String in CharacterModel.PROFILE_FINGERS.values():
			if joint.begins_with("Left"):
				var finger: int = rig.find_bone(joint)
				if finger >= 0:
					_settling.append(finger)
		for bone: int in rig.get_bone_count():
			if rig.get_bone_name(bone).begins_with("Hair_"):
				_locks[bone] = rig.get_bone_pose_rotation(bone)
		var parts: CharacterParts = kid._whole_parts
		if parts != null and ArmReach.LAYERS.has_animation(parts.knife_hand):
			var shape: Animation = ArmReach.LAYERS.get_animation(parts.knife_hand)
			for track: int in shape.get_track_count():
				var joint: String = shape.track_get_path(track).get_concatenated_subnames()
				var bone: int = rig.find_bone(joint)
				if bone < 0:
					continue
				var rest: Quaternion = rig.get_bone_rest(bone).basis.get_rotation_quaternion()
				_ready_hand[bone] = rig.get_bone_pose_rotation(bone)
				_grip[bone] = rest * shape.rotation_track_interpolate(track, 0.0)
				_lag[bone] = 0.015 * floorf(float(track) / 3.0)
		_toe = rig.find_bone(&"RightToes")
		_jump = kid.clip_of(&"Leap_Up")
		if _jump == null:
			return
		for track: int in _jump.get_track_count():
			var joint: String = _jump.track_get_path(track).get_concatenated_subnames()
			var bone: int = rig.find_bone(joint)
			if bone < 0:
				continue
			if joint == "Hips" and _jump.track_get_type(track) == Animation.TYPE_POSITION_3D:
				_height = track
				_hips = bone
				_from = rig.get_bone_pose_position(bone)
			elif _jump.track_get_type(track) == Animation.TYPE_ROTATION_3D and (
					joint == "Hips" or joint.ends_with("Leg") or joint.ends_with("Foot")
					or joint.ends_with("Toes")):
				_legs[bone] = track
				_start[bone] = rig.get_bone_pose_rotation(bone)
				if joint != "Hips":
					_settling.append(bone)

	func begin() -> void:
		if _settle != null:
			_settle.kill()
		if _ease != null:
			_ease.kill()
		age = 0.0
		lead = 0.0
		last_lead = 0.0
		_landing = false
		_air.clear()
		fade = 0.0
		open = 0.0
		_opening = false
		_riding = true

	func peel() -> void:
		_opening = true
		_ease = create_tween().set_parallel()
		_ease.tween_property(self, ^"open", 1.0, 0.22)
		if age < 0.64:
			_ease.tween_property(self, ^"age", 0.64, 0.64 - age)

	func finish() -> void:
		if not _opening:
			return
		_landing = true
		_settle = create_tween()
		_settle.tween_property(self, ^"fade", 1.0, 0.28)
		_settle.tween_callback(func() -> void: _riding = false)

	func _process_modification() -> void:
		var rig: Skeleton3D = get_skeleton()
		if rig == null:
			return
		if not _riding:
			# Preserve the planted stance after foot placement, including the softened knees.
			for bone: int in _locks:
				_locks[bone] = rig.get_bone_pose_rotation(bone)
			for bone: int in _grip:
				_ready_hand[bone] = rig.get_bone_pose_rotation(bone)
			for bone: int in _legs:
				_start[bone] = rig.get_bone_pose_rotation(bone)
			if _hips >= 0:
				_from = rig.get_bone_pose_position(_hips)
			if _toe >= 0:
				_bank = rig.get_bone_global_pose(_toe).origin.y
			return
		# Follow the drawn body between physics ticks, especially at heel lift.
		var time: float = age
		var peel_time: float = lead
		if not _opening:
			var drawn: float = Engine.get_physics_interpolation_fraction()
			time = maxf(0.0, age - step * (1.0 - drawn))
			peel_time = lerpf(last_lead, lead, drawn)
		if time < 0.22:
			var give: float = smoothstep(0.0, 0.22, time)
			for bone: int in _locks:
				var wind: Quaternion = rig.get_bone_pose_rotation(bone)
				rig.set_bone_pose_rotation(bone, _locks[bone].slerp(wind, give))
		for bone: int in _grip:
			var curl: float = smoothstep(0.0, 0.26, time - 0.09 - _lag[bone])
			var thumb: bool = rig.get_bone_name(bone).begins_with("RightThumb")
			var loose: float = smoothstep(0.0 if thumb else 0.045, 0.17, peel_time)
			var release: float = smoothstep(0.0, 0.78 if thumb else 1.0, open)
			var amount: float = curl * (1.0 - release) * (1.0 - loose * (1.0 if thumb else 0.32))
			var hold: Quaternion = _ready_hand[bone].slerp(_grip[bone], amount)
			rig.set_bone_pose_rotation(bone, hold.slerp(rig.get_bone_pose_rotation(bone), fade))
		if _opening and time >= 0.64:
			# Carry the final airborne bend into ground placement over a fifth of
			# a second. Never hold the root, so an immediate stride still travels.
			for bone: int in _settling:
				var turn: Quaternion = rig.get_bone_pose_rotation(bone)
				if not _landing:
					_air[bone] = turn
				elif fade < 0.72 and _air.has(bone):
					var left: float = 1.0 - fade / 0.72
					var plant: float = 1.0 - left * left
					rig.set_bone_pose_rotation(bone, _air[bone].slerp(turn, plant))
		if _jump == null or time >= 0.64:
			return
		var crouch: float = smoothstep(0.04, 0.28, time)
		var hang: float = smoothstep(0.37, 0.64, time)
		var at: float = maxf(0.0, time - 0.29)
		for bone: int in _legs:
			var goal: Quaternion = _jump.rotation_track_interpolate(_legs[bone], at)
			# Keep some of the standing ankle angle as the heel comes off.
			var share: float = crouch
			if rig.get_bone_name(bone).ends_with("Foot"):
				share *= 1.0 - 0.76 * smoothstep(0.26, 0.40, time)
			var push: Quaternion = _start[bone].slerp(goal, share)
			rig.set_bone_pose_rotation(bone, push.slerp(rig.get_bone_pose_rotation(bone), hang))
		if _height >= 0:
			var lift: Vector3 = _jump.position_track_interpolate(_height, at) * rig.motion_scale
			var point: Vector3 = _from.lerp(lift, crouch)
			rig.set_bone_pose_position(_hips, point.lerp(rig.get_bone_pose_position(_hips), hang))
			# The standing jump assumes level ground. Keep its planted toe on this bank
			# until the heel lifts, then give the arc back to the swing.
			if _toe >= 0 and time < 0.52:
				var hips: Transform3D = rig.get_bone_global_pose(_hips)
				var rise: float = rig.get_bone_global_pose(_toe).origin.y - _bank
				hips.origin.y -= rise * (1.0 - smoothstep(0.30, 0.52, time))
				rig.set_bone_global_pose(_hips, hips)
