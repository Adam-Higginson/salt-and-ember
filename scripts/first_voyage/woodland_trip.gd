extends "res://scripts/first_voyage/supper_walk.gd"
## The trip is a detour from the repair, not a second quest to accept.
const WoodFilm = preload("res://scripts/first_voyage/woodland_film.gd")
const OldStone = preload("res://scripts/intro/old_shrine.gd")
const WORK = preload("res://scripts/first_voyage/pier_work.gd")
enum Trip { PIER, CLIMB, GLADE, HOME }

# Frame the daylight carving from higher up the slope, keeping the far
# fence out of the shot without changing the original evening version.
class GladeStone extends OldStone:
	func _at_the_stone() -> void:
		super()
		_frame(_at(3.12, 1.62, 2.49), _at(1.68, -.02, .84), 36.0)
		_key.global_position = _at(2.25, .54, 1.42)
		_key.light_energy = 2.05

	func _listening() -> void:
		super()
		_key.light_energy = 1.0


var _trip := Trip.PIER
const After = preload("res://scripts/first_voyage/woodland_aftermath.gd")
var _after: After
var _wood_film: WoodFilm
var _memory: OldStone
var _awakened := false
var _remembered := false
var _wood_control := 0
var _line_work := WORK.new()
var _busy := false
var _hill := PackedVector3Array()
var _fork: int


func _wood_setup() -> void:
	wood.won.connect(_wood_won)
	wood.left_duel.connect(_leave_duel)


func _invite(guide: bool = true) -> void:
	if _trip != Trip.PIER or lunch.net_taken:
		return
	_line_work.finish()
	_walker.stop()
	_trip = Trip.CLIMB
	_next_step = 0.0
	_stop = 4
	_leg = Leg.WOOD
	if guide:
		# Reverse the walk home, finishing at the bend before the fallen log.
		var path := _outbound.slice(_fork, _outbound.size() - 6)
		path.reverse()
		var climb := _hill.slice(-5)
		climb.reverse()
		path.append_array(climb)
		_travel(Leg.WOOD, path)
		_walker.lead(player, true)


func _wood_walk(delta: float) -> bool:
	if wood.active() or wood.filming:
		return true
	var here := player.global_position
	var beach := BayFrame.seen(here)
	var climbing := beach.y > 22.0 and beach.y < 66.0 and beach.x > -22.0 and beach.x < 13.0
	if _trip == Trip.PIER and not lunch.net_taken and (climbing or wood.nearby()):
		_invite(false)
		if clem.global_position.distance_to(here) < 14.0:
			clem.head.say_now("Oi! Wait up!", SpeechBubble.Style.EXCLAIM)
	if _trip == Trip.PIER:
		return false
	if _trip == Trip.HOME:
		if climbing and not lunch.net_taken:
			_trip = Trip.CLIMB
			_walker.stop()
		elif not _walker.is_walking:
			_trip = Trip.PIER
			_stop = 4
		return true
	if wood.nearby():
		_trip = Trip.GLADE
	# Let the player double back or fetch something without towing Clem out to sea.
	if here.y < 2.5 and (beach.y < 16.0 or world.swimmer.is_swimming()) and (
			_trip == Trip.GLADE or clem.global_position.distance_to(WORK.FEET) > 6.0):
		_send_home()
		return true
	if _walker.is_leading:
		# Let the walker wait for a straggler. If the player cuts across to
		# a later stretch of the path, give them the lead instead.
		var feet := clem.global_position
		var ahead := _trip == Trip.GLADE or here.y > feet.y + 2.5
		if not ahead and feet.distance_to(here) > 5.0:
			for mark: Vector3 in _walker.remaining():
				if here.distance_to(mark) < 3.0 and feet.distance_to(mark) > 5.0:
					ahead = true
					break
		if not ahead:
			return true
		_walker.stop()
	# After the conversation, stay with the player until they actually move off.
	if wood.defeated and _trip == Trip.GLADE and clem.global_position.distance_to(here) < 2.4:
		_walker.stop()
		clem.face_towards(here)
		return true
	_follow_bay(delta)
	# The return journey must never enable the bridge challenge a second time.
	_stop = 4
	return true


func _send_home() -> void:
	_trip = Trip.HOME
	var path := _hill.slice(-5) if wood.defeated and lunch.net_taken else _hill.duplicate()
	path.append_array(_outbound.slice(_fork, _outbound.size() - 6))
	path.append(WORK.FEET)
	var nearest := 0
	for i: int in path.size():
		if clem.global_position.distance_squared_to(path[i]) < clem.global_position.distance_squared_to(path[nearest]):
			nearest = i
	_stop = 4
	_travel(Leg.WOOD, path.slice(nearest))
	_walker.speed = 1.64 if wood.defeated else 3.5


func _wood_objective() -> String:
	if wood.active():
		return wood.hint()
	if wood.nearby():
		if wood.defeated:
			return "Take the fishing net by the stump" if not lunch.net_taken else ""
		if not wood.given:
			return "Pick up the stick by the fallen log"
		if not (player.get_node(^"Duellist") as Duellist).stick_selected():
			return "Select the stick to face the Stumpback" if _awakened else "Take out the stick and look for the net"
		return "Step towards the Stumpback" if _awakened else "Look for the net with Clem"
	if _trip in [Trip.CLIMB, Trip.GLADE] and not lunch.net_taken:
		if player.global_position.y < 6:
			return "Climb the steps beside the falls"
		if player.global_position.y < 12:
			return "Follow the uphill path before the den"
		return "Find the fishing net by the woodland shrine"
	return ""


func _wood_arrival() -> void:
	if not wood.nearby() or wood.active() or wood.filming or not player.is_on_floor() \
			or world.swimmer.is_swimming() or grapple.is_busy() or player.toolbar.is_carrying():
		return
	if wood.defeated:
		if lunch.net_taken and not _remembered and _trip == Trip.GLADE:
			_wood_cut(true)
			_stage_after(true, true)
		return
	if not wood.given or not (player.get_node(^"Duellist") as Duellist).stick_selected():
		return
	var gap := player.global_position.distance_to(wood.centre)
	if gap > (4.6 if _awakened else 7.25):
		return
	_walker.stop()
	_line_work.finish()
	_trip = Trip.GLADE
	_save()
	_wood_cut(true)
	_wood_film = WoodFilm.new()
	_wood_film.resuming_duel = _awakened
	world.add_child(_wood_film)
	_wood_film.begin(wood.enemy, player, clem, world, talk, lunch.net, wood.litter)
	if _awakened:
		_face_guard(false)


func _wood_cut(on: bool) -> void:
	_busy = on
	wood.filming = on
	player.camera_rig.set_process_unhandled_input(not on)
	if on:
		_walker.stop()
		_detector.focused = null
		_detector.clear_busy()
		_wood_control = player.take_controls()
		player.reset_motion()
		days.clock.pause(wood)
		notes.hide()
		_hud.hide()
	else:
		player.give_back_controls(_wood_control)
		days.clock.resume(wood)
		notes.show()
		_hud.show()


func _wood_frame(delta: float) -> bool:
	if _memory != null:
		return true
	if _after != null:
		if _after.play(delta):
			_finish_after()
		return true
	if wood.filming and _wood_film != null:
		if wood.defeated:
			if _wood_film.afterwards(delta):
				_leave_duel()
				wood.enemy.hide()
				_stage_after(false, false)
		elif _wood_film.opening(delta):
			_face_guard(true)
		return true
	if wood.active():
		clem.face_towards(wood.enemy.global_position)
	return false


func _face_guard(thrown: bool) -> void:
	_wood_film.hand_over(thrown)
	_wood_cut(false)
	_awakened = true
	wood.begin_duel()


func _leave_duel() -> void:
	_walker.stop()
	if _wood_film != null:
		_wood_film.clear()
		_wood_film.queue_free()
		_wood_film = null


func _wood_won() -> void:
	if _wood_film == null:
		_save()
		return
	_wood_cut(true)
	_wood_film.begin_afterwards()


func _stage_after(leaving: bool, offer: bool) -> void:
	_after = After.new()
	world.add_child(_after)
	_after.stage(player, clem, talk, world.get_node(^"Island/Terrain") as Terrain3D,
			lunch._rack, leaving, offer, days.pages.written.has(DayPages.LEADS[0]))


func _finish_after(skipped: bool = false) -> void:
	var shrine := _after.shrine and not skipped
	var leaving := _after.goodbye
	var feet := _after.global_position
	_after.finish()
	_after = null
	_wood_cut(false)
	if shrine:
		_visit_stone(world.get_node(^"ShrineWood/ShrineStone") as Node3D)
		return
	if leaving:
		_rejoin(feet)
		_send_home()
	else:
		_face_net()
	_save()


func _face_net() -> void:
	_rejoin(lunch.net + Vector3(-.85, .02, -.46))
	player.camera_rig.look_along(lunch.net - player.global_position)
	player.camera_rig.reframe()


func _end_wood() -> void:
	_leave_duel()
	wood.enemy.hide()
	_wood_cut(false)
	_face_net()
	_save()


func _wood_skip(event: InputEvent) -> bool:
	if _memory == null and not wood.filming:
		return false
	if event.is_action_pressed(&"skip_cutscene") or event.is_action_pressed(&"menu_back"):
		get_viewport().set_input_as_handled()
		if _memory != null:
			_leave_stone()
		elif _after != null:
			_finish_after(true)
		elif wood.defeated:
			_end_wood()
		else:
			_face_guard(false)
	return true


func _visit_stone(stone: Node3D) -> void:
	_busy = true
	_walker.stop()
	days.clock.pause(wood)
	notes.hide()
	_memory = GladeStone.new()
	world.add_child(_memory)
	_memory.finished.connect(_leave_stone)
	_memory.begin(world.walk, clem, stone)


func _leave_stone() -> void:
	_memory.stop()
	_memory = null
	_busy = false
	_remembered = true
	days.clock.resume(wood)
	notes.show()
	player.camera_rig.look_along(wood.centre - player.global_position)
	player.camera_rig.reframe()
	_wood_cut(true)
	_stage_after(true, false)
