extends GameTestSuite
## The animals people keep (#1239): what moves a goat and what doesn't, and hens who won't give up
## a warm bed.

const STEP: float = 0.1


func test_running_up_against_a_goat_does_not_move_her_but_a_knife_does() -> void:
	var goat: Goat = _animal("goat") as Goat
	goat.lie_at(goat.global_transform)
	goat.alarmed(Commotion.Kind.LANDING, goat.global_position + Vector3(0.5, 0, 0), 9.0)
	assert_int(goat.mood).is_equal(Goat.Mood.LYING)
	goat.alarmed(Commotion.Kind.HEARD, goat.global_position + Vector3(0.5, 0, 0), 9.0)
	assert_int(goat.mood).is_equal(Goat.Mood.LYING)
	goat.alarmed(Commotion.Kind.KNIFE, goat.global_position + Vector3(0.5, 0, 0), 4.0)
	assert_int(goat.mood).is_equal(Goat.Mood.GETTING_UP)


func test_a_goat_in_the_way_gives_in_to_somebody_who_waits() -> void:
	var goat: Goat = _animal("goat") as Goat
	goat.lie_at(goat.global_transform)
	_live(goat, Goat.PATIENCE * 2.0, Vector3(Goat.WAITING * 2.0, 0, 0))
	assert_int(goat.mood).is_equal(Goat.Mood.LYING)
	_live(goat, Goat.PATIENCE + 1.0, Vector3(2, 0, 0))
	assert_int(goat.mood).is_not_equal(Goat.Mood.LYING)


func test_a_frightened_hen_keeps_her_place_by_the_fire() -> void:
	var hen: Hen = _animal("hen") as Hen
	hen.sleep_at(hen.global_transform)
	assert_bool(hen.is_asleep()).is_true()
	hen.startle(hen.global_position + Vector3.RIGHT)
	assert_bool(hen.is_asleep()).is_false()
	assert_int(hen.mood).is_equal(Hen.Mood.ROOSTING)


func test_a_frightened_hen_in_front_still_knows_where_she_was_going() -> void:
	var hen: Hen = _animal("hen") as Hen
	hen.be_led()
	var set_off: Array[int] = [0]
	hen.leads = func() -> void: set_off[0] += 1
	hen.startle(hen.global_position + Vector3.RIGHT)
	assert_int(set_off[0]).is_zero()
	_live(hen, 8.0, Vector3(50, 0, 0))
	assert_int(set_off[0]).is_equal(1)


func test_a_kid_on_its_mothers_back_still_goes_to_bed() -> void:
	var mother: Goat = _animal("goat") as Goat
	var kid: GoatKid = _animal("goat_kid") as GoatKid
	kid.mother = mother
	mother.rising.connect(kid._hop_down)
	mother.lie_at(mother.global_transform)
	kid.graze_at_once()
	kid.is_on_top = true
	# Either may be told first.
	mother.go_to_bed(mother.global_transform)
	kid.go_to_bed(kid.global_transform)
	_live(kid, 20.0, Vector3(50, 0, 0))
	assert_bool(kid.is_on_top).is_false()
	assert_int(kid.mood).is_equal(Goat.Mood.ASLEEP)


func _animal(which: String) -> WildAnimal:
	var animal: WildAnimal = (load("res://scenes/wildlife/%s.tscn" % which) as PackedScene) \
			.instantiate() as WildAnimal
	auto_free(animal)
	add_child(animal)
	animal.set_physics_process(false)
	return animal


func _live(animal: WildAnimal, seconds: float, you: Vector3) -> void:
	for tick: int in int(seconds / STEP):
		animal.step(STEP, animal.global_position + you, 0.0)
