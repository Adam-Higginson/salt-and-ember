extends GameTestSuite

const Mud := preload("res://scripts/cleaning/muddy_boards.gd")
const Kit := preload("res://scripts/cleaning/cleaning_kit.gd")


func test_bare_boards_do_not_load_brush_and_crust_needs_return_strokes() -> void:
	var floorboards: Mud = Mud.new()
	assert_bool(floorboards.finish_if_clean()).is_false()
	floorboards.stroke(Vector2(.09,.09))
	assert_float(floorboards.kit.used[0]).is_zero()
	floorboards.lift()
	var centre: Vector2i = Vector2i(170,38)
	var before: float = floorboards.mask.get_pixelv(centre).r
	assert_float(before).is_greater(.0)
	floorboards.stroke(Vector2(centre)/Vector2(Mud.SIZE))
	var wet: Color = floorboards.mask.get_pixelv(centre)
	assert_float(wet.g).is_greater(.0)
	assert_float(wet.r).is_greater(before - .04)
	floorboards.lift()
	floorboards.stroke(Vector2(centre)/Vector2(Mud.SIZE))
	assert_float(floorboards.mask.get_pixelv(centre).r).is_less(wet.r-.03)


func test_two_trails_can_be_scrubbed_rinsed_and_wiped() -> void:
	var boards: Mud = Mud.new()
	var rinses: int = 0
	for phase: int in 2:
		for y: int in range(7,224,17):
			boards.lift()
			for x: int in range(3,320,8):
				boards.stroke(Vector2(x,y)/Vector2(Mud.SIZE))
				if boards.kit.used[0] >= Kit.RINSE_AT:
					boards.squeeze(Kit.Tool.SPONGE,1.)
					rinses += 1
		boards.finish_if_clean()
		assert_bool(boards.washed).is_true()
		assert_bool(boards.complete).is_equal(phase == 1)
	assert_int(rinses).is_between(2,4)
	assert_float(boards.kit.dirt).is_greater(.5)
	assert_float(boards.damp.get_pixel(170,38).r).is_greater(.5)


func test_rinsed_brush_can_clear_its_own_smear_and_another_print() -> void:
	var boards: Mud = Mud.new()
	var start: Vector2 = Vector2(25,52)/Vector2(Mud.SIZE)
	var end: Vector2 = Vector2(130,52)/Vector2(Mud.SIZE)
	boards.kit.used[0] = Kit.RINSE_AT
	boards.stroke(start)
	boards.stroke(end)
	assert_float(boards.mask.get_pixel(25,52).r).is_greater(.03)
	boards.squeeze(Kit.Tool.SPONGE,1.)
	assert_float(boards.kit.used[0]).is_zero()
	for point: Vector2 in [end,start,end,start]:
		boards.stroke(point)
	assert_float(boards.kit.used[0]).is_less(.22)
	assert_float(boards.mask.get_pixel(25,52).r).is_less(.03)
	boards.lift()
	for y: int in [5,55,5,55]:
		boards.stroke(Vector2(173,y)/Vector2(Mud.SIZE))
	assert_float(boards.kit.used[0]).is_less(.6)


func test_wiping_dry_wood_leaves_no_damp_trail() -> void:
	var boards: Mud = Mud.new()
	var point: Vector2 = Vector2(32,32)/Vector2(Mud.SIZE)
	boards.stroke(point, Kit.Tool.CLOTH)
	assert_float(boards.damp.get_pixel(32,32).r).is_zero()
	boards.lift()
	boards.stroke(point, Kit.Tool.SPONGE)
	boards.lift()
	boards.stroke(point, Kit.Tool.CLOTH)
	var absorbed: float = boards.damp.get_pixel(32,32).r
	assert_float(absorbed).is_between(.45,.5)
	boards.lift()
	boards.stroke(Vector2(.3,.1), Kit.Tool.CLOTH)
	assert_float(boards.damp.get_pixel(96,22).r).is_zero()
