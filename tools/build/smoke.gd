extends SceneTree
## Load the probe after the game's autoloads exist. Compiling references to
## gameplay classes earlier would fail to resolve the Game singleton.


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var source: Script = get_script()
	var driver: String = source.resource_path
	var probe: GDScript = load(driver.get_base_dir().path_join("new_game.gd")) as GDScript
	var node: Node = probe.new()
	root.add_child(node)
