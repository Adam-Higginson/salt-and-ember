class_name HeldItemLabel3D
extends Label
## Names the item selected on the 3D player's toolbar (what they hold) and its
## quality, e.g. "Sliced Tomato ★★", or "Plate: Garden Salad ★★★" for a plate.
## Tools use their own name. Leave empty hands quiet.
##
## Display only: it reads the player's [Arms] and updates when they change.
## [Hud3D] hands it the player. The wording comes from the legacy 2D
## [method HeldItemLabel.describe], so both games read the same.

var _player: Player3D = null


## Starts showing what [param player] holds.
func setup(player: Player3D) -> void:
	add_to_group(&"interface_preferences")
	HearthUI.caption(self)
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	clip_text = true
	offset_top -= 3
	offset_bottom -= 3
	_player = player
	_player.toolbar.vessel_contents_changed.connect(_update)
	_player.arms.changed.connect(_update)
	_update()


func _update() -> void:
	var held: ItemInstance = _player.arms.top()
	var tool: HandTool = _player.toolbar.selected_tool()
	if tool != null:
		text = tool.display_name
	else:
		text = "" if held == null else HeldItemLabel.describe(held)
	refresh_interface()


func refresh_interface() -> void:
	var backing: StyleBox = HearthUI.backing(0.0) if not text.is_empty() else StyleBoxEmpty.new()
	add_theme_stylebox_override(&"normal", backing)
