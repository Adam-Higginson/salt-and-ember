extends GameTestSuite
## Tests for the fireflies' rhythm (#644): groups stay within their radius, each
## firefly blinks on its own cycle, a share rise and fade, the swarm thickens
## towards +X, and with everything left at its default the swarm is the one
## the fireflies always were. They test the rules, not how it looks.


func _flies() -> Fireflies:
	var flies: Fireflies = auto_free((load("res://scenes/atmosphere/fireflies.tscn")
			as PackedScene).instantiate() as Fireflies)
	return flies


func test_the_defaults_are_the_swarm_it_always_was() -> void:
	var flies: Fireflies = _flies()
	flies.count = 10
	flies.area = Vector2(20.0, 12.0)
	flies.height_band = Vector2(0.4, 1.8)
	add_child(flies)
	# The first firefly, from the seed's own draws, as before the rhythm existed.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = flies.seed_value
	var x: float = rng.randf_range(-0.5, 0.5) * 20.0
	var z: float = rng.randf_range(-0.5, 0.5) * 12.0
	var y: float = rng.randf_range(0.4, 1.8)
	var phase: float = rng.randf() * TAU
	assert_vector(flies.anchors[0]).is_equal_approx(Vector3(x, y, z), Vector3.ONE * 0.001)
	var blink: float = 0.5 + 0.5 * sin(2.0 * 0.9 + phase * 3.0)
	assert_float(flies.glow_at(0, 2.0)).is_equal_approx(0.2 + 0.8 * blink * blink, 0.0001)


func test_turning_the_rhythm_on_and_off_leaves_the_swarm_where_it_was() -> void:
	var plain: Fireflies = _flies()
	add_child(plain)
	var other: Fireflies = _flies()
	add_child(other)
	other.group_size = Vector2i(3, 7)
	other.rising = 0.3
	other.blink_cycle = Vector2(2.0, 5.0)
	other.thicken = 0.5
	other.group_size = Vector2i(1, 1)
	other.rising = 0.0
	other.blink_cycle = Vector2.ZERO
	other.thicken = 0.0
	assert_array(other.anchors).is_equal(plain.anchors)


func test_groups_keep_within_their_radius_and_hold_the_total() -> void:
	var flies: Fireflies = _flies()
	flies.count = 60
	flies.height_band = Vector2(0.5, 1.0)
	flies.group_size = Vector2i(3, 7)
	flies.group_radius = 1.0
	add_child(flies)
	assert_int(flies.anchors.size()).is_equal(60)
	# Walk the anchors in order: a group's members follow its first.
	var i: int = 0
	var groups: int = 0
	while i < flies.anchors.size():
		var first: Vector3 = flies.anchors[i]
		var size: int = 1
		while i + size < flies.anchors.size() and size < 7:
			var next: Vector3 = flies.anchors[i + size]
			if Vector2(next.x - first.x, next.z - first.z).length() > 1.0 + 0.001:
				break
			size += 1
		groups += 1
		i += size
	assert_int(groups).override_failure_message("not clustered: %d groups" % groups).is_less(25)


func test_each_firefly_has_its_own_blink_cycle_inside_the_range() -> void:
	var flies: Fireflies = _flies()
	flies.count = 30
	flies.blink_cycle = Vector2(2.0, 5.0)
	add_child(flies)
	# Over a window, a firefly's glow repeats with its own period: sample two
	# fireflies at the same times and check they are not in step.
	var in_step: int = 0
	for index: int in range(1, 30):
		var same: bool = true
		for step: int in 12:
			var time: float = 0.7 * float(step)
			if absf(flies.glow_at(index, time) - flies.glow_at(0, time)) > 0.05:
				same = false
		if same:
			in_step += 1
	assert_int(in_step).is_equal(0)
	for index: int in 30:
		var rate: float = flies._rates[index]
		assert_float(TAU / rate).is_between(2.0 - 0.001, 5.0 + 0.001)


func test_a_share_rise_into_the_canopy_and_fade_as_they_go() -> void:
	var flies: Fireflies = _flies()
	flies.count = 100
	flies.rising = 0.2
	flies.rise_height = 6.0
	flies.rise_time = 10.0
	add_child(flies)
	var risers: Array[int] = []
	for index: int in 100:
		if flies._risers[index] == 1:
			risers.append(index)
	assert_int(risers.size()).is_between(5, 40)
	var index: int = risers[0]
	# Near the top of its climb it is far above where it rests, and dim.
	var top_time: float = 0.0
	for step: int in 400:
		var time: float = float(step) * 0.05
		if flies._climb(index, time) > 0.97:
			top_time = time
			break
	assert_float(flies.position_at(index, top_time).y - flies.anchors[index].y).is_greater(3.0)
	assert_float(flies.glow_at(index, top_time)).is_less(0.1)
	# One that doesn't rise stays low.
	var stayer: int = 0
	while flies._risers[stayer] == 1:
		stayer += 1
	assert_float(flies.position_at(stayer, top_time).y - flies.anchors[stayer].y).is_less(1.0)


func test_thickening_gathers_them_on_the_plus_x_side() -> void:
	var flies: Fireflies = _flies()
	flies.count = 200
	flies.area = Vector2(20.0, 10.0)
	flies.thicken = 0.8
	add_child(flies)
	var right: int = 0
	for anchor: Vector3 in flies.anchors:
		if anchor.x > 0.0:
			right += 1
	assert_int(right).is_greater(130)
	for anchor: Vector3 in flies.anchors:
		assert_float(absf(anchor.x)).is_less_equal(10.0 + 0.001)


func test_a_sharper_halo_is_a_tighter_glow_and_zero_is_the_soft_one() -> void:
	var soft: QuadMesh = GlowMote.quad(0.25, 0.0)
	var tight: QuadMesh = GlowMote.quad(0.25, 1.0)
	var soft_texture: GradientTexture2D = (soft.material as StandardMaterial3D).albedo_texture
	var tight_texture: GradientTexture2D = (tight.material as StandardMaterial3D).albedo_texture
	assert_int(soft_texture.gradient.get_point_count()).is_equal(2)
	# Out at the glow's middle radius the tight one has far less light.
	var halfway: float = 0.4
	assert_float(tight_texture.gradient.sample(halfway).r) \
			.is_less(soft_texture.gradient.sample(halfway).r)


func test_a_zero_width_swarm_stays_finite_when_thickened() -> void:
	var flies: Fireflies = _flies()
	flies.area = Vector2(0.0, 10.0)
	flies.thicken = 0.7
	add_child(flies)
	for anchor: Vector3 in flies.anchors:
		assert_bool(anchor.is_finite()).is_true()


func test_a_firefly_near_the_camera_keeps_less_of_itself_than_one_at_the_start_distance() -> void:
	var flies: Fireflies = _flies()
	add_child(flies)
	flies.near_fade = Vector2(2.5, 0.8)
	assert_float(flies.near_factor(0.0)).is_equal(0.0)
	assert_float(flies.near_factor(0.8)).is_equal(0.0)
	assert_float(flies.near_factor(1.6)).is_between(0.05, 0.95)
	assert_float(flies.near_factor(2.5)).is_equal(1.0)
	# Nothing changes beyond the start distance.
	assert_float(flies.near_factor(2.6)).is_equal(1.0)
	assert_float(flies.near_factor(40.0)).is_equal(1.0)
	# It only ever gets less as the camera comes closer.
	var last: float = 0.0
	for step: int in 30:
		var here: float = flies.near_factor(float(step) * 0.1)
		assert_float(here).is_greater_equal(last)
		last = here


func test_the_near_fade_can_be_turned_off() -> void:
	var flies: Fireflies = _flies()
	add_child(flies)
	flies.near_fade = Vector2.ZERO
	assert_float(flies.near_factor(0.1)).is_equal(1.0)


func test_the_near_fade_works_with_groups_blinks_and_risers() -> void:
	var flies: Fireflies = _flies()
	flies.count = 60
	flies.group_size = Vector2i(3, 7)
	flies.blink_cycle = Vector2(2.0, 5.0)
	flies.rising = 0.3
	add_child(flies)
	# A camera sitting right on a firefly: that one is gone, far ones are whole.
	var time: float = 3.7
	var camera: Vector3 = flies.global_transform * flies.position_at(5, time)
	assert_float(flies.near_factor_at(5, time, camera)).is_equal(0.0)
	var whole: int = 0
	for index: int in 60:
		var keeps: float = flies.near_factor_at(index, time, camera)
		assert_float(keeps).is_between(0.0, 1.0)
		if keeps == 1.0:
			whole += 1
	assert_int(whole).is_greater(30)
	# The faded glow is never brighter than the unfaded one.
	assert_float(flies.glow_at(5, time) * flies.near_factor_at(5, time, camera)) \
			.is_less_equal(flies.glow_at(5, time))


func test_a_glow_keeps_its_instance_scale_so_a_near_firefly_really_shrinks() -> void:
	var mote: QuadMesh = GlowMote.quad(0.25)
	assert_bool((mote.material as StandardMaterial3D).billboard_keep_scale).is_true()
