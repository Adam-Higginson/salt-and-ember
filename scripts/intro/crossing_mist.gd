extends Node3D
## One passage towards the glass. The wind continues in a lull at the oars.
## Sightings start once by distance, then finish even if the rower stops.

const MistVoice = preload("res://scripts/weather/mist_voice.gd")
const Shadow = preload("res://scripts/weather/mist_shadow.gd")

var _reply: MistVoice = MistVoice.new()
var _boat: Rowboat
var _sea: Sea
var _storm: IslandStorm
var _course: Vector2
var _next: int = 0
var _under: float = -1.
var _from: Vector2
var _swim: Vector2
var _blink: float = -1.


func begin(boat: Rowboat, sea: Sea, storm: IslandStorm, course: Vector2) -> void:
	add_child(_reply)
	_reply.follow(storm, boat, true)
	_boat = boat
	_sea = sea
	_storm = storm
	_course = course
	_boat.blade_in.connect(_catch)
	var wake: Node = boat.get_node_or_null(^"BoatWake")
	if wake != null:
		for child: Node in wake.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).set_instance_shader_parameter(&"night_foam", 1.)
	var bounce: OmniLight3D = OmniLight3D.new()
	bounce.light_color = Color("f7b069")
	bounce.light_energy = .55
	bounce.light_volumetric_fog_energy = 0.
	bounce.omni_range = 4.7
	_boat.add_child(bounce)
	bounce.position = Vector3(.34, 1.42, .48)


func _catch() -> void:
	var port: Node3D = _boat.get_node_or_null(^"OarPort/Oar/Blade") as Node3D
	var starboard: Node3D = _boat.get_node_or_null(^"OarStarboard/Oar/Blade") as Node3D
	if port == null or starboard == null:
		return
	var a: Vector3 = port.global_position
	var b: Vector3 = starboard.global_position
	_storm.blades = Vector4(a.x, a.z, b.x, b.z)
	_storm.since_catch = 0.
	_sea.set_instance_shader_parameter(&"blades", _storm.blades)


func advance(delta: float, progress: float, guide: Vector3) -> void:
	var here: Vector3 = _boat.global_position
	var power: float = clampf(_boat.velocity.length() / 4.2, .01, 1.)
	_storm.keel = Vector4(here.x, here.z, Rowboat.forward_of(_boat.heading).angle(), power)
	_storm.sanctuary = Vector4(guide.x, guide.y, guide.z, 4.1)
	_storm.since_catch += delta
	_sea.set_instance_shader_parameter(&"since_catch", _storm.since_catch)
	_sea.set_instance_shader_parameter(&"pilot", Vector4(guide.x, guide.y, guide.z, 1.))
	var side: Vector2 = _course.orthogonal()
	if _next == 0 and progress >= .16:
		_next += 1
		_glimpse(Shadow.Shape.PASSAGE, _course * 26. - side * 19., side * 25., 5.2, 1.49)
	elif _next == 1 and progress >= .43:
		_next += 1
		_under = 0.
		_swim = (side * .86 + _course * .51).normalized()
		_from = Vector2(here.x, here.z) + _course * 15. - _swim * 20.
		var start: Vector3 = Vector3(_from.x, _sea.global_position.y, _from.y)
		_reply.passage(start, Vector3(_swim.x, 0., _swim.y) * 37.)
	elif _next == 2 and progress >= .72:
		_next += 1
		_glimpse(Shadow.Shape.CURL, _course * 22. - side * 6.8, -side * .9, 3.9, .82)
	if _under >= 0.:
		_under += delta
		var at: Vector2 = _from + _swim * _under * 9.
		var depth: float = smoothstep(0., .84, _under) * (1. - smoothstep(3.3, 4.8, _under))
		var back: Vector4 = Vector4(at.x, at.y, _swim.angle(), depth)
		_sea.set_instance_shader_parameter(&"sounding", back)
		if _under >= 4.8:
			_under = -1.
	if _blink >= 0.:
		_blink -= delta
		if _blink <= 0.:
			_blink = -1.
			_storm.strike()


func _glimpse(shape: Shadow.Shape, offset: Vector2, slide: Vector2, duration: float,
		size: float) -> void:
	var limb: Shadow = Shadow.new()
	add_child(limb)
	limb.scale = Vector3.ONE * size
	var side: Vector2 = _course.orthogonal()
	limb.rotation.y = -side.angle()
	var start: Vector3 = _boat.global_position + Vector3(offset.x, 0., offset.y)
	start.y = _sea.global_position.y - .72
	limb.appear(shape, start, Vector3(slide.x, -2., slide.y), duration)
	limb.backlight(shape == Shadow.Shape.CURL)
	_blink = duration * .39
