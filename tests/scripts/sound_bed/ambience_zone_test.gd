extends GameTestSuite
## Tests for the soundscape's zones (#630): how a zone blends in with distance,
## ducks and muffles named bed layers, holds its place at the edge without
## flicker, gates the spot sounds that belong to it, asks for near-silence and
## routes its own reverb. The sound itself isn't tested.


func _zone(at: Vector3 = Vector3.ZERO) -> AmbienceZone:
	var zone: AmbienceZone = auto_free(AmbienceZone.new() as AmbienceZone)
	zone.position = at
	zone.extents = Vector3(10.0, 5.0, 10.0)
	zone.blend = 4.0
	zone.response = 0.0
	add_child(zone)
	return zone


func test_a_zone_is_nothing_outside_and_full_well_inside_and_eases_between() -> void:
	var zone: AmbienceZone = _zone()
	assert_float(zone.weight_at(Vector3(30.0, 0.0, 0.0))).is_equal(0.0)
	assert_float(zone.weight_at(Vector3(10.0, 0.0, 0.0))).is_equal(0.0)
	assert_float(zone.weight_at(Vector3.ZERO)).is_equal(1.0)
	var edge: float = zone.weight_at(Vector3(8.0, 0.0, 0.0))
	assert_float(edge).is_between(0.01, 0.99)
	assert_float(zone.weight_at(Vector3(7.0, 0.0, 0.0))).is_greater(edge)


func test_the_weight_follows_the_zones_own_position_and_turn() -> void:
	var zone: AmbienceZone = _zone(Vector3(100.0, 0.0, 50.0))
	assert_float(zone.weight_at(Vector3(100.0, 0.0, 50.0))).is_equal(1.0)
	assert_float(zone.weight_at(Vector3.ZERO)).is_equal(0.0)


func test_an_ellipse_zone_is_round() -> void:
	var zone: AmbienceZone = _zone()
	zone.shape = AmbienceZone.Shape.ELLIPSE
	# The corner of the box is outside the circle that fits in it.
	assert_float(zone.weight_at(Vector3(9.0, 0.0, 9.0))).is_equal(0.0)
	assert_float(zone.weight_at(Vector3(6.0, 0.0, 0.0))).is_greater(0.0)


func test_a_zone_does_not_flicker_when_the_listener_stands_on_its_edge() -> void:
	var zone: AmbienceZone = _zone()
	zone.enter_at = 0.5
	zone.leave_at = 0.3
	var edge_x: float = 10.0 - 2.0
	zone.snap(Vector3(edge_x, 0.0, 0.0))
	var before: bool = zone.active
	# Jitter a little either side of where it switched on or off.
	var flips: int = 0
	var was: bool = before
	for i: int in 40:
		zone.step(0.1, Vector3(edge_x + (0.15 if i % 2 == 0 else -0.15), 0.0, 0.0))
		if zone.active != was:
			flips += 1
			was = zone.active
	assert_int(flips).is_less_equal(1)


func test_the_latch_turns_on_high_and_off_low() -> void:
	assert_bool(BedMix.latch(false, 0.4, 0.5, 0.3)).is_false()
	assert_bool(BedMix.latch(false, 0.5, 0.5, 0.3)).is_true()
	assert_bool(BedMix.latch(true, 0.4, 0.5, 0.3)).is_true()
	assert_bool(BedMix.latch(true, 0.2, 0.5, 0.3)).is_false()


func test_a_zone_ducks_and_muffles_the_layers_it_names_and_only_those() -> void:
	var zone: AmbienceZone = _zone()
	zone.ducks = {"sea": 0.25}
	zone.muffles = {"sea": 800.0}
	zone.snap(Vector3.ZERO)
	var sea: PackedStringArray = PackedStringArray(["OpenSwell"])
	var other: PackedStringArray = PackedStringArray(["BuoyBell"])
	assert_float(AmbienceZone.gain_for(get_tree(), sea)).is_equal(0.25)
	assert_float(AmbienceZone.cutoff_for(get_tree(), sea)).is_less(1000.0)
	assert_float(AmbienceZone.gain_for(get_tree(), other)).is_equal(1.0)
	assert_float(AmbienceZone.cutoff_for(get_tree(), other)).is_equal(BedLayers.OPEN_HZ)


func test_a_zone_leaves_everything_alone_when_the_listener_is_outside() -> void:
	var zone: AmbienceZone = _zone()
	zone.ducks = {"sea": 0.25}
	zone.snap(Vector3(50.0, 0.0, 0.0))
	var sea: PackedStringArray = PackedStringArray(["OpenSwell"])
	assert_float(AmbienceZone.gain_for(get_tree(), sea)).is_equal(1.0)


func test_a_layer_can_be_reached_by_its_name_its_tag_or_a_group() -> void:
	var names: PackedStringArray = PackedStringArray(["Wind", "gale"])
	assert_bool(BedLayers.matches(names, "Wind")).is_true()
	assert_bool(BedLayers.matches(names, "gale")).is_true()
	assert_bool(BedLayers.matches(names, "wind")).is_true()
	assert_bool(BedLayers.matches(names, "sea")).is_false()
	assert_bool(BedLayers.matches(names, "")).is_false()


func test_a_silent_zone_hushes_everything_else_but_not_to_nothing() -> void:
	var zone: AmbienceZone = _zone()
	zone.silence = 1.0
	zone.snap(Vector3.ZERO)
	var left: float = AmbienceZone.quiet_factor(get_tree())
	assert_float(left).is_less(0.1)
	assert_float(left).is_greater(0.0)
	zone.snap(Vector3(50.0, 0.0, 0.0))
	assert_float(AmbienceZone.quiet_factor(get_tree())).is_equal(1.0)


func test_a_zone_loop_is_heard_in_the_zone_and_not_out_of_it() -> void:
	var zone: AmbienceZone = _zone()
	var loop: ZoneLoop = ZoneLoop.new()
	zone.add_child(loop)
	assert_float(loop.level_for(1.0, 0.0, 1.0)).is_equal(1.0)
	assert_float(loop.level_for(0.0, 0.0, 1.0)).is_equal(0.0)
	# A near-silence takes it down, unless it is the zone's own room tone.
	assert_float(loop.level_for(1.0, 0.0, 0.05)).is_less(0.1)
	loop.survives_silence = true
	assert_float(loop.level_for(1.0, 0.0, 0.05)).is_equal(1.0)


func test_a_spot_sound_that_belongs_to_a_zone_plays_only_while_in_it() -> void:
	var zone: AmbienceZone = _zone()
	var shot: BedShot = BedShot.new()
	shot.recordings = ["res://assets/audio/intro/impactBell_heavy_001.ogg"]
	shot.zone = zone
	shot.around_listener = true
	auto_free(shot)
	add_child(shot)
	assert_bool(shot.is_audible()).is_true()
	zone.snap(Vector3(50.0, 0.0, 0.0))
	assert_bool(shot.play_now(Vector3(50.0, 0.0, 0.0))).is_false()
	zone.snap(Vector3.ZERO)
	assert_bool(shot.play_now(Vector3.ZERO)).is_true()


func test_a_zone_routes_its_reverb_through_an_area_on_a_bus_of_its_own() -> void:
	var zone: AmbienceZone = auto_free(AmbienceZone.new() as AmbienceZone)
	zone.reverb = "clearing"
	zone.priority = 2
	add_child(zone)
	var area: Area3D = zone.reverb_area()
	assert_object(area).is_not_null()
	assert_bool(area.reverb_bus_enabled).is_true()
	assert_int(area.priority).is_equal(2)
	var index: int = AudioServer.get_bus_index(area.reverb_bus_name)
	assert_int(index).is_greater_equal(0)
	assert_object(AudioServer.get_bus_effect(index, 0)).is_instanceof(AudioEffectReverb)
	# Asking again does not make a second bus.
	var count: int = AudioServer.bus_count
	BedLayers.reverb_bus("clearing")
	assert_int(AudioServer.bus_count).is_equal(count)


func test_a_zone_without_a_reverb_makes_no_area() -> void:
	var zone: AmbienceZone = _zone()
	assert_object(zone.reverb_area()).is_null()


func test_a_zone_ducks_the_spot_sounds_it_names() -> void:
	var zone: AmbienceZone = _zone()
	zone.ducks = {"village": 0.0}
	zone.snap(Vector3.ZERO)
	var shot: BedShot = BedShot.new()
	shot.name = "CottageLife"
	shot.recordings = ["res://assets/audio/intro/impactBell_heavy_001.ogg"]
	shot.around_listener = true
	auto_free(shot)
	add_child(shot)
	assert_bool(shot.is_audible()).is_true()
	assert_bool(shot.play_now(Vector3.ZERO)).is_false()
	zone.snap(Vector3(50.0, 0.0, 0.0))
	assert_bool(shot.play_now(Vector3(50.0, 0.0, 0.0))).is_true()


func test_a_spot_sound_hears_the_reverb_areas() -> void:
	var shot: BedShot = BedShot.new()
	shot.recordings = ["res://assets/audio/intro/impactBell_heavy_001.ogg"]
	auto_free(shot)
	add_child(shot)
	var speaker: AudioStreamPlayer3D = shot.get_child(0) as AudioStreamPlayer3D
	assert_int(speaker.area_mask).is_not_equal(0)


func test_a_muffled_spot_sound_stays_out_of_the_reverb_areas_so_its_filter_applies() -> void:
	var zone: AmbienceZone = _zone()
	zone.muffles = {"village": 800.0}
	zone.snap(Vector3.ZERO)
	var shot: BedShot = BedShot.new()
	shot.name = "CottageLife"
	shot.recordings = ["res://assets/audio/intro/impactBell_heavy_001.ogg"]
	shot.around_listener = true
	auto_free(shot)
	add_child(shot)
	var speaker: AudioStreamPlayer3D = shot.get_child(0) as AudioStreamPlayer3D
	assert_bool(shot.play_now(Vector3.ZERO)).is_true()
	assert_int(speaker.area_mask).is_equal(0)
	zone.snap(Vector3(50.0, 0.0, 0.0))
	assert_bool(shot.play_now(Vector3(50.0, 0.0, 0.0))).is_true()
	assert_int(speaker.area_mask).is_not_equal(0)


func test_an_ellipse_zones_reverb_volume_follows_both_its_radii() -> void:
	var zone: AmbienceZone = auto_free(AmbienceZone.new() as AmbienceZone)
	zone.shape = AmbienceZone.Shape.ELLIPSE
	zone.extents = Vector3(6.0, 4.0, 20.0)
	zone.reverb = "wood"
	add_child(zone)
	var body: CollisionShape3D = zone.reverb_area().get_child(0) as CollisionShape3D
	var prism: ConvexPolygonShape3D = body.shape as ConvexPolygonShape3D
	var widest_x: float = 0.0
	for point: Vector3 in prism.points:
		widest_x = maxf(widest_x, absf(point.x))
	assert_float(widest_x).is_less_equal(6.01)


func test_a_zones_own_sounds_are_kept_inside_it_for_its_reverb() -> void:
	var zone: AmbienceZone = _zone(Vector3(100.0, 0.0, 0.0))
	var inside: Vector3 = zone.inside_point(Vector3(130.0, 0.0, 40.0))
	assert_float(zone.depth_of(zone.to_local(inside))).is_greater(0.0)
	zone.shape = AmbienceZone.Shape.ELLIPSE
	inside = zone.inside_point(Vector3(130.0, 0.0, 40.0))
	assert_float(zone.depth_of(zone.to_local(inside))).is_greater(0.0)
	# A point already inside stays where it is.
	assert_object(zone.inside_point(Vector3(101.0, 0.0, 1.0))).is_equal(Vector3(101.0, 0.0, 1.0))


func test_a_reverb_goes_on_to_the_ambience_bus() -> void:
	var index: int = AudioServer.get_bus_index(BedLayers.reverb_bus("wood"))
	var ambience: bool = AudioServer.get_bus_index(Ambience.BUS) >= 0
	assert_str(AudioServer.get_bus_send(index)).is_equal(
			str(Ambience.BUS) if ambience else "Master")


func test_a_near_silence_hushes_other_spot_sounds_but_not_its_own() -> void:
	var clearing: AmbienceZone = _zone()
	clearing.silence = 1.0
	clearing.snap(Vector3.ZERO)
	var stranger: BedShot = BedShot.new()
	stranger.recordings = ["res://assets/audio/intro/impactBell_heavy_001.ogg"]
	stranger.around_listener = true
	auto_free(stranger)
	add_child(stranger)
	var own: BedShot = BedShot.new()
	own.recordings = ["res://assets/audio/intro/impactBell_heavy_001.ogg"]
	own.around_listener = true
	own.zone = clearing
	auto_free(own)
	add_child(own)
	assert_bool(stranger.play_now(Vector3.ZERO)).is_false()
	assert_bool(own.play_now(Vector3.ZERO)).is_true()


func test_a_zone_counts_only_while_it_is_in_the_game() -> void:
	var zone: AmbienceZone = _zone()
	assert_array(AmbienceZone.zones_in(get_tree())).contains([zone])
	var parent: Node = zone.get_parent()
	parent.remove_child(zone)
	assert_array(AmbienceZone.zones_in(get_tree())).not_contains([zone])
	parent.add_child(zone)
	assert_int(AmbienceZone.zones_in(get_tree()).count(zone)).is_equal(1)
