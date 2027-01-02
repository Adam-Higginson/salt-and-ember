class_name VoyageDays
extends Node
## Day and night in First Voyage, as one thing for the island to hold: the clock, the light it
## makes, the village that lives by it, somewhere to rest, and what goes on after dark.

## Something was settled that a voyage put away now should remember.
signal worth_keeping
## Something was seen that belongs in the journal.
signal worth_writing

const Notes = preload("res://scripts/first_voyage/field_notes.gd")
const Supplies = preload("res://scripts/first_voyage/supplies.gd")
const VILLAGE: PackedScene = preload(
		"res://scenes/prototype/first_voyage/days/village_day.tscn")

const Logbook = preload("res://scripts/first_voyage/logbook.gd")
const Chore = preload("res://scripts/first_voyage/days/chore.gd")
## What the voyage's save calls this.
const SECTION: String = "clock"

var clock: VoyageClock = VoyageClock.new()
## Optional first-day pacing. The clock still owns pauses, time and saves.
var opening_step: Callable
var sky: VoyageSky = VoyageSky.new()
var village: VillageDay
## The harbour garrison's own part of the day.
var watch: WatchDay
## What the days have put in the journal.
var pages: DayPages = DayPages.new()
var life: DayLife = DayLife.new()
var lamps: DayLamps = DayLamps.new()
var mate: RowingMate = RowingMate.new()
var rest: DayRest = DayRest.new()
var story: DayStory = DayStory.new()
## Jobs that hold the clock while they are being done.
var chores: Array[Chore] = []

var _notes: Notes
var _supplies: Supplies
var _talk: Conversation


func setup(world: ReefWaters, notes: Notes, supplies: Supplies, rowing: DayRowing) -> void:
	_notes = notes
	_supplies = supplies
	_talk = Conversation.find(world)
	add_child(sky)
	sky.setup(world)
	village = VILLAGE.instantiate() as VillageDay
	world.add_child(village)
	# The west jetty and the bed move with the painted bay.
	if rowing.west_enabled:
		for path: String in ["Clem/Boat", "Clem/BoatAgain"]:
			var mark: Node3D = village.get_node(path) as Node3D
			mark.global_position = RowingMate.AT_WEST
			mark.look_at(DayRowing.WEST)
		var bed: Node3D = world.get_node("TwinsDen/bed") as Node3D
		(village.get_node("Rest/HutBed") as Node3D).global_position = bed.global_position
	village.setup(world, clock)
	story.setup(clock, village)
	watch = village.get_node(^"WatchDay") as WatchDay
	watch.setup(world, village, clock)
	watch.signals.sent.connect(worth_keeping.emit)
	add_child(lamps)
	lamps.setup(world, sky, village, clock)
	add_child(life)
	life.setup(world, sky, village)
	life.fish_seen.connect(_write.bind(DayPages.FISH))
	life.fish_followed.connect(_write.bind(DayPages.FOLLOWED))
	life.wren_got_it.connect(_write.bind(DayPages.WREN))
	life.cat_chose_them.connect(_write.bind(DayPages.CAT))
	add_child(mate)
	mate.setup(world, village, rowing)
	add_child(rest)
	rest.can_rest = func() -> bool: return story.running.is_empty()
	rest.setup(world.walk.player, clock, notes, village.rest_spots())
	rest.rested.connect(_on_rested)
	_show_the_hour(0.0, true)


func _process(delta: float) -> void:
	_mind_the_pauses()
	var elapsed := delta
	if opening_step.is_valid() and not clock.is_paused():
		elapsed = opening_step.call(delta)
	clock.tick(elapsed)
	_show_the_hour(delta, false)


## Whether it used [param event]: somebody choosing how long to rest.
func takes(event: InputEvent) -> bool:
	if not rest.is_busy:
		return false
	rest.choose(event)
	return true


func is_clem_at_the_cove() -> bool:
	return mate.along or village.is_at_work(RowingMate.WHO)


## The arch on the blue pennant has been picked out through the glass: the garrison has seen it too.
func see_the_arch() -> void:
	if watch.is_here() and watch.signals.sight():
		worth_keeping.emit()


## Puts what the days remember into [param book], for it to keep with everything else.
func pack(book: Logbook) -> void:
	var kept: Dictionary = clock.to_dict()
	kept.merge(story.to_dict())
	kept["clem_along"] = mate.along
	kept["pages"] = pages.to_array()
	book.sections[SECTION] = kept
	book.sections[WatchDay.SECTION] = watch.pack()


## Has it all back, before the boat is. A voyage kept before there were days had Clem with the
## boat whenever it was out: [param course] is what it kept about that.
func unpack(book: Logbook, course: Dictionary) -> void:
	var kept: Dictionary = book.section(SECTION)
	clock.restore(kept)
	story.restore(kept)
	pages.restore(kept.get("pages", []))
	life.restore(pages.written.has(DayPages.FISH), pages.written.has(DayPages.FOLLOWED))
	var out: bool = course.get("aboard", false) or course.get("island_mooring", false)
	var along: Variant = kept.get("clem_along", true)
	watch.unpack(book.section(WatchDay.SECTION))
	village.recall_everybody()
	mate.along = out and along is bool and along
	village.settle()
	_show_the_hour(0.0, true)


## Shows [param minute] of today at once, for a picture or a test. Nobody is told.
func go_to(minute: int) -> void:
	clock.restore({"total": float((clock.day() - 1) * VoyageClock.DAY + minute)})
	village.settle()
	_show_the_hour(0.0, true)


func _show_the_hour(delta: float, at_once: bool) -> void:
	sky.show_time(clock.now() if story.running.is_empty() else story.minute, delta, at_once)


func _on_rested(_spot: RestSpot, _asleep: bool) -> void:
	mate.come_home_overnight()
	village.settle()
	_show_the_hour(0.0, true)
	if sky.dark < 0.5 and clock.now() < 8 * 60:
		life.wake_the_gulls(DayRest.IN_THE_DARK)
	else:
		life.hush_the_gulls()
	worth_keeping.emit()
	_write(DayPages.RESTED)


## Puts what the voyage has come to in the journal, in the order it came, and whatever a voyage
## kept before the journal had an order has done already.
func catch_up(book: Logbook, looked_in_the_boat: bool) -> void:
	var done: Dictionary[StringName, bool] = {
		DayPages.BOAT: looked_in_the_boat, DayPages.AFLOAT: book.rowed,
		DayPages.SHOAL: book.visited, DayPages.LENS: book.lens_found,
		DayPages.SPYGLASS: book.lens_fitted,
	}
	for page: StringName in done:
		if done[page]:
			pages.write(page)


func _write(page: StringName) -> void:
	if pages.write(page):
		worth_writing.emit()


# For looking at any hour while making things: Page Down is the next one.
func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if OS.is_debug_build() and key.pressed and key.keycode == KEY_PAGEDOWN \
			and not clock.is_paused():
		clock.wait_until((clock.minutes() / 60 + 1) % 24 * 60)
		village.settle()
		_show_the_hour(0.0, true)
		_notes.tell(clock.says(), 2.0)


# Each thing that needs time to stand still holds it for itself, so shutting the book over a
# conversation doesn't start the clock.
func _mind_the_pauses() -> void:
	_hold(_notes, _notes.page.visible)
	_hold(_supplies, _supplies.mixing)
	_hold(rest, rest.is_busy)
	for chore: Chore in chores:
		_hold(chore, chore.is_busy)
	if _talk != null:
		_hold(_talk, _talk.is_active())


func _hold(source: Object, held: bool) -> void:
	if held:
		clock.pause(source)
	else:
		clock.resume(source)
