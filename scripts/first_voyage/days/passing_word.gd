extends Node
## Something an islander tells you as you go by (#1239), once a morning while it is still of use:
## how the big goat is got round, whose eggs those are. Said in a bubble, with nobody stopping.

## How near you have to come, and how near the next thing they say waits for you to go.
const NEAR: float = 3.6
## How often it looks, in seconds.
const LOOK_EVERY: float = 0.4


class Word:
	var who: StringName
	var words: PackedStringArray
	## Whether it is worth saying now.
	var when: Callable
	## Between these, in minutes since midnight.
	var hours: Vector2 = Vector2(0, 1440)
	var said_on: int = -1
	## The story flag that keeps it from ever being said again, or none for one that may be.
	var once: StringName


var _words: Array[Word] = []
var _village: VillageDay
var _player: Player3D
var _wait: float = 0.0


func setup(village: VillageDay, player: Player3D) -> void:
	_village = village
	_player = player


## [param who] says [param words], one bubble after another, while [param when] holds. With the
## flag [param once], it is said once and for all.
func add(who: StringName, words: PackedStringArray, hours: Vector2, when: Callable,
		once: StringName = &"") -> void:
	var word: Word = Word.new()
	word.who = who
	word.words = words
	word.hours = hours
	word.when = when
	word.once = once
	_words.append(word)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _village == null or not _player.controls_enabled:
		return
	_wait = LOOK_EVERY
	var today: int = _village.clock.morning_day()
	var now: float = _village.clock.now()
	for word: Word in _words:
		if word.said_on != today and now >= word.hours.x and now < word.hours.y \
				and not (word.once != &"" and Game.dialogue.is_set(word.once)) \
				and _is_by(word.who) and word.when.call():
			word.said_on = today
			if word.once != &"":
				Game.dialogue.set_flag(word.once)
			_say(word)
			return


func _is_by(who: StringName) -> bool:
	if not _village.is_about(who):
		return false
	var body: Crewmate = _village.residents[who].body
	return body.is_present() and body.global_position.distance_to(_player.global_position) < NEAR


func _say(word: Word) -> void:
	var head: Speaker = _village.residents[word.who].body.head
	head.hush()
	for line: String in word.words:
		head.say(line)
