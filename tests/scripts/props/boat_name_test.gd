extends GameTestSuite
## Tests for BoatName (#231): the rowboat's name board, most of it broken
## off, so the whole name is never shown.

const BOAT_NAME: String = "res://scenes/props/home/boat_name.tscn"


func test_it_never_shows_the_whole_name() -> void:
	var board: BoatName = _new_board()
	for name_now: String in ["MOORHAVEN", "AB", "SEVENTEEN LETTERS"]:
		board.full_name = name_now
		for share: float in [0.0, 0.3, 0.5, 0.99, 1.0]:
			board.kept = share
			assert_str(board.shown()).is_not_equal(name_now)
			assert_bool(name_now.begins_with(board.shown())).is_true()
			# At least one letter is always left to read.
			assert_int(board.shown().length()).is_greater_equal(1)


func test_the_board_shows_what_is_left_and_ends_at_the_break() -> void:
	var board: BoatName = _new_board()
	board.full_name = "MOORHAVEN"
	board.kept = 0.45
	var letters: Label3D = board.get_node("Letters") as Label3D
	assert_str(letters.text).is_equal("MOOR")
	assert_str(board.shown()).is_equal("MOOR")
	var plank: BoxMesh = (board.get_node("Board") as MeshInstance3D).mesh as BoxMesh
	assert_float(plank.size.x).is_equal_approx(board.board_length(), 0.001)
	# Fewer letters, a shorter board.
	var longer: float = board.board_length()
	board.kept = 0.2
	assert_float(board.board_length()).is_less(longer)
	var broken_end: Node3D = board.get_node("Break") as Node3D
	assert_float(broken_end.position.x).is_greater(board.board_length() * 0.8)


func test_two_boards_keep_their_own_lengths() -> void:
	var one: BoatName = _new_board()
	var two: BoatName = _new_board()
	one.kept = 0.2
	two.kept = 0.8
	var one_plank: BoxMesh = (one.get_node("Board") as MeshInstance3D).mesh as BoxMesh
	var two_plank: BoxMesh = (two.get_node("Board") as MeshInstance3D).mesh as BoxMesh
	assert_float(one_plank.size.x).is_less(two_plank.size.x)


func _new_board() -> BoatName:
	var board: BoatName = (load(BOAT_NAME) as PackedScene).instantiate() as BoatName
	auto_free(board)
	add_child(board)
	return board
