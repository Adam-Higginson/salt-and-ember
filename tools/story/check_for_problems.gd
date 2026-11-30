@tool
extends EditorScript
## The editor's "Check For Problems" (#324). Open this file in the script
## editor and choose File > Run (Ctrl+Shift+X). It checks every flag, cutscene,
## mark, shot, clip and animation track in the game and prints what leads
## nowhere in the Output panel at the bottom. (It runs the game's checker in a
## separate Godot, so it works the same as tools/story/check.sh and the tests.)


func _run() -> void:
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tools/story/check_problems.gd",
	], output, true)
	for text: Variant in output:
		for line: String in str(text).split("\n"):
			if line.begins_with("ERROR") or line.begins_with("warning") \
					or line.begins_with("Checked"):
				print(line)
	print("Check For Problems: %s" % ("found errors above." if code != 0 else "no errors."))
