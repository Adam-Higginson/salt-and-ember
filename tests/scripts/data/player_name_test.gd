extends GameTestSuite
## Tests for PlayerName: what makes a name, and putting it into words.


func test_a_name_is_tidied() -> void:
	var tidied: Dictionary[String, String] = {
		"Robin": "Robin",
		"robin": "Robin",
		"  Mary   Ann ": "Mary Ann",
		"-Jo-": "Jo",
		"O'Neil": "O'Neil",
		"*B[o]b{name}": "Bobname",
		"élan": "Élan",
		"123 !?": "",
		"": "",
	}
	for typed: String in tidied:
		assert_str(PlayerName.clean(typed)).is_equal(tidied[typed])


func test_a_name_is_never_too_long_and_never_ends_on_a_joiner() -> void:
	var long: String = PlayerName.clean("a".repeat(PlayerName.MAX_LETTERS - 1) + " bcd")

	assert_int(long.length()).is_less_equal(PlayerName.MAX_LETTERS)
	assert_bool(long.ends_with(" ")).is_false()


func test_only_the_name_token_is_filled_in() -> void:
	assert_str(PlayerName.fill("{name}! Oh, {name}.", "Jo")).is_equal("Jo! Oh, Jo.")
	assert_array(Array(PlayerName.mistakes_in("{name}, {nmae} and {name"))) \
			.contains_exactly(["{nmae}", "{name"])
