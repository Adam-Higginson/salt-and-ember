extends IslandSolidSuite
## Every path on the home island, walked from its end back to its start.


func test_return_paths_stay_walkable_with_solids() -> void:
	await _compare_paths(true)
