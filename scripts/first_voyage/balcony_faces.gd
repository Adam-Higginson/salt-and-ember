extends RefCounted
## Clem tries to give a serious assessment. Their twin keeps a straight face
## until the shoulder bump. The eyes lead the Blender turns by a few frames.
## Call after both bodies have sampled their clips, including on dialogue holds.

var _player := Twin.new()
var _clem := Twin.new()


func setup(hero: CharacterModel, clem: CharacterModel) -> void:
	clear()
	_player.bind(hero)
	_clem.bind(clem)


func clear() -> void:
	_player.release()
	_clem.release()


func frame(seconds: float, speaking: StringName, held: float = 0.0) -> void:
	var t := seconds
	var now := t + held
	# The blink breaks contact with the eyepiece. Two different rhythms
	# keep the twins alive if the player takes time to pick a reply.
	var shut := _blink(t, [1.02, 1.44, 3.39, 5.02, 8.74, 15.2, 18.38, 22.59, 25.8, 29.7])
	var blink := _blink(t, [.64, 3.18, 6.25, 9.71, 14.8, 17.61, 21.69, 25.41, 28.34, 31.51])
	if held > 0.0:
		shut = maxf(shut, _blink(fmod(held, 4.34), [2.68]))
		blink = maxf(blink, _blink(fmod(held, 3.71), [1.73]))
	# Clem checks the boat, then looks across to see if the joke was serious.
	var study := _beat(t, 5.03, 5.8, 8.88, 9.9)
	var squint := _beat(t, 15.51, 16.9, 21.44, 21.85)
	var catch := _beat(t, 21.68, 21.91, 22.07, 22.43)
	var laugh := _beat(t, 22.03, 22.49, 23.59, 24.39)
	var chuckle := laugh * (.58 + .42 * sin((t - 22.41) * 12.0))
	var invite := _beat(t, 26.84, 27.62, 30.54, 31.98)
	var eager := _beat(t, -.4, .14, 1.84, 3.6) + invite
	var smile := _beat(t, 22.03, 22.4, 24.37, 26.23) + .59 * eager
	var focus := .29 * study + squint * (.85 + .07 * sin(3.5 * now))
	var across := _beat(t, -.6, -.1, 2.68, 2.86) + _beat(t, 21.69, 21.85, 25.96, 26.38)
	_clem.look((.68 * across + .03 * sin(3.6 * now)) * (1.0 - maxf(blink, laugh)),
			.59 * (study + squint) - .13 * eager)
	_clem.eyes(blink, focus, .51 * catch + .18 * eager, laugh)
	_clem.brows(.37 * eager + .57 * catch, .65 * focus, .65 * laugh)
	_clem.mouth(now, speaking == &"clem", smile, .46 * focus, chuckle)
	# The player sees Clem's face before replying. Hold the deadpan through
	# Clem's double take, then let the smile escape just after contact.
	var glass := 1.0 - smoothstep(1.04, 1.24, t)
	var surprise := _beat(t, 1.18, 1.35, 1.91, 3.08)
	var aside := _beat(t, 1.22, 1.38, 3.23, 3.38) + _beat(t, 18.36, 18.58, 25.84, 26.34)
	var dry := _beat(t, 18.16, 19.15, 22.52, 22.96)
	var grin := _beat(t, 22.67, 23.44, 24.67, 26.83) + .32 * invite
	_player.look((-.69 * aside + .03 * sin(2.2 * now)) * (1.0 - shut),
			.52 * study - .16 * dry + .35 * grin)
	_player.eyes(shut, .14 * study + .66 * dry + .16 * grin, .52 * surprise, 0.0, glass)
	_player.brows(.58 * surprise + .36 * dry, .19 * study, .33 * grin)
	var snicker := _beat(t, 22.96, 23.29, 23.74, 24.31) * (.31 + .18 * sin(15.0 * t))
	_player.mouth(now, speaking == &"hero", .91 * grin, .9 * dry, snicker)


static func _beat(t: float, start: float, peak: float, end: float, out: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(end, out, t))


static func _blink(t: float, beats: Array[float]) -> float:
	for at: float in beats:
		if t >= at and t < at + .22:
			return _beat(t - at, 0.0, .067, .1, .22)
	return 0.0


class Twin:
	var idle: ShapeFace
	var processing: bool
	var skin: MeshInstance3D
	var keys: Dictionary[StringName, int] = {}
	var rig: Skeleton3D
	var pupils: Array[int] = []

	func bind(actor: CharacterModel) -> void:
		idle = actor.get_node_or_null(^"Face") as ShapeFace
		if not idle or not actor.skeleton:
			return
		rig = actor.skeleton
		for child: Node in rig.get_children():
			var mesh := child as MeshInstance3D
			if not mesh or not mesh.mesh or mesh.find_blend_shape_by_name(ShapeFace.BLINK_SHAPE) < 0:
				continue
			skin = mesh
			processing = idle.is_processing()
			idle.set_process(false)
			for mood: StringName in ShapeFace.MOODS.values():
				shape(mood, 0.0)
			for bone: StringName in ShapeFace.EYE_BONES:
				var index := rig.find_bone(bone)
				if index >= 0:
					pupils.append(index)
			return

	func release() -> void:
		if is_instance_valid(skin):
			for key: StringName in keys:
				shape(key, 0.0)
			look(0.0, 0.0)
			if is_instance_valid(idle):
				idle.set_process(processing)
		skin = null
		pupils.clear()
		keys.clear()

	func shape(key: StringName, amount: float) -> void:
		if not is_instance_valid(skin):
			return
		if not keys.has(key):
			keys[key] = skin.find_blend_shape_by_name(key)
		if keys[key] >= 0:
			skin.set_blend_shape_value(keys[key], clampf(amount, 0.0, 1.0))

	# Same rest axes as ShapeFace, sampled on the film clock instead of
	# following its random gaze timer. Only the two eyeballs turn here.
	func look(x: float, y: float) -> void:
		var degrees := ShapeFace.eyes_for(Vector2(x, y))
		var turn := Basis(Vector3.UP, deg_to_rad(degrees.x)) * Basis(Vector3.RIGHT, deg_to_rad(degrees.y))
		for bone: int in pupils:
			var axis := rig.get_bone_global_rest(bone).basis.orthonormalized()
			var local := axis.inverse() * turn * axis
			var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
			rig.set_bone_pose_rotation(bone, rest * local.get_rotation_quaternion())

	func eyes(shut: float, narrow: float, wide: float, joy: float, glass: float = 0.0) -> void:
		var open := (1.0 - shut) * (1.0 - joy)
		shape(&"Fcl_EYE_Close", shut + .24 * joy * (1.0 - shut))
		shape(&"Fcl_EYE_Close_L", open * (glass + .38 * narrow))
		shape(&"Fcl_EYE_Close_R", open * .22 * narrow)
		shape(&"Fcl_EYE_Angry", .38 * narrow * open)
		shape(&"Fcl_EYE_Surprised", wide * open)
		shape(&"Fcl_EYE_Joy", .89 * joy * (1.0 - shut))

	func brows(raise: float, furrow: float, joy: float) -> void:
		shape(&"Fcl_BRW_Surprised", raise)
		shape(&"Fcl_BRW_Angry", furrow)
		shape(&"Fcl_BRW_Joy", joy)

	func mouth(t: float, talking: bool, smile: float, dry: float, laugh: float) -> void:
		var vowel := (.5 + .5 * sin(23.3 * t + sin(8.6 * t))) if talking else 0.0
		var roundness := .5 + .5 * sin(9.1 * t)
		shape(&"Fcl_MTH_Down", (.45 + .55 * dry) * (1.0 - smile))
		shape(&"Fcl_MTH_Close", .49 * (1.0 - vowel) * (1.0 - smile))
		shape(&"Fcl_MTH_Sorrow", dry * (1.0 - vowel))
		shape(&"Fcl_MTH_Fun", .87 * smile * (1.0 - laugh))
		shape(&"Fcl_MTH_Joy", .2 * smile + .69 * laugh)
		shape(&"Fcl_MTH_O", .26 * vowel * roundness)
		shape(&"Fcl_MTH_A", .25 * vowel * (1.0 - roundness) + .15 * laugh)
