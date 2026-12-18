extends GameTestSuite
## What a script swapped into a running game would leave behind, said rather
## than assumed.

const ReloadCheck := preload("res://tools/live/reload_check.gd")
const SCRIPT: String = """extends Node

const SPEED: int = 2

var _held: Dictionary = {
	"a": 1,
}


func _ready() -> void:
	_held.clear()


func speed() -> int:
	return SPEED
"""


func test_a_change_that_takes_effect_at_once_misses_nothing() -> void:
	var after: String = SCRIPT.replace("return SPEED", "return SPEED * 2") \
			.replace("SPEED: int = 2", "SPEED: int = 3") + "\n\nfunc more() -> void:\n\tpass\n"

	assert_array(ReloadCheck.missed(SCRIPT, after)).is_empty()


func test_a_new_or_restarted_variable_is_named() -> void:
	var added: String = SCRIPT.replace("var _held", "@onready var extra: int = 5\nvar _held")
	var restarted: String = SCRIPT.replace("\"a\": 1", "\"a\": 2")

	assert_str(str(ReloadCheck.missed(SCRIPT, added))).contains("extra")
	assert_str(str(ReloadCheck.missed(SCRIPT, restarted))).contains("_held")


func test_a_change_to_ready_is_named() -> void:
	var after: String = SCRIPT.replace("_held.clear()", "_held.erase(\"a\")")

	assert_str(str(ReloadCheck.missed(SCRIPT, after))).contains("_ready")
