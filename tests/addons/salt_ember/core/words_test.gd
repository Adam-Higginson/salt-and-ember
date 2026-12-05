extends GameTestSuite
## The short phrases more than one part of the workspace says.


func test_one_of_something_has_no_s() -> void:
	assert_str(SeWords.count(1, "problem")).is_equal("1 problem")
	assert_str(SeWords.count(0, "problem")).is_equal("0 problems")
	assert_str(SeWords.count(2, "problem")).is_equal("2 problems")


func test_how_long_ago_in_words() -> void:
	assert_str(SeWords.ago(59.0)).is_equal("just now")
	assert_str(SeWords.ago(60.0)).is_equal("1 min ago")
	assert_str(SeWords.ago(3600.0)).is_equal("1 h ago")
	assert_str(SeWords.ago(86400.0)).is_equal("1 day ago")
	assert_str(SeWords.ago(200000.0)).is_equal("2 days ago")


func test_a_story_never_checked_says_so() -> void:
	var problems: SeProblems = SeProblems.new()

	assert_str(SeWords.problem_summary(problems, 0.0)).is_equal("Not checked yet.")


func test_a_clean_story_says_when_it_was_checked() -> void:
	var problems: SeProblems = SeProblems.new()
	problems.state = SeProblems.State.CHECKED
	problems.checked_at = 1000.0

	assert_str(SeWords.problem_summary(problems, 1120.0)) \
			.is_equal("✓ Nothing leads nowhere · checked 2 min ago")


func test_a_story_that_could_not_be_checked_says_so() -> void:
	var problems: SeProblems = SeProblems.new()
	problems.state = SeProblems.State.FAILED

	assert_str(SeWords.problem_summary(problems, 0.0)) \
			.is_equal("The story couldn't be checked.")
