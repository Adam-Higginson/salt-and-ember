extends "res://scripts/first_voyage/island.gd"
## End this rehearsal in free movement. Leave the outing and boat for another day.


func begin_walk() -> void:
	safe = player.global_position
	_ready_to_play = true
	player.controls_enabled = true
	notes.show()
	if days.pages.write(DayPages.SUPPER):
		_record_discovery()


func _load_checkpoint() -> bool:
	# The normal voyage restores everyone's scheduled location. Clem is still
	# keeping watch here, even if the player has walked down to the beach.
	var rail: Transform3D = clem.global_transform
	if not super._load_checkpoint():
		return false
	days.village.lend(RowingMate.WHO, self)
	clem.set_present(true)
	clem.global_transform = rail
	clem.reset_physics_interpolation()
	return true


func _action() -> String:
	return ""


func _process(_delta: float) -> void:
	if _ready_to_play:
		notes.badge.visible = book.unread and not notes.page.visible
