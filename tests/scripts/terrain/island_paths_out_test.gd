extends IslandSolidSuite
## Every path on the home island, walked from its start to its end.


func test_outward_paths_stay_walkable_with_solids() -> void:
	await _compare_paths(false)
