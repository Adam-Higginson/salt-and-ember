@tool
class_name StoryReport
extends RefCounted
## The story check's results as lines the editor workspace reads (#350):
## [code]tools/story/list_problems.tscn[/code] writes them, and [method read]
## reads them back, skipping whatever else Godot printed.
##
## One problem is [constant PROBLEM] then a JSON object (severity "error" or
## "warning", category, place, message). The last line is [constant DONE]
## then a JSON object with the counts; without it the check didn't finish.

const PROBLEM: String = "SE_PROBLEM "
const DONE: String = "SE_CHECKED "


## One thing wrong, as the check found it.
class Finding extends RefCounted:
	var severity: String = "error"
	var category: String = ""
	## The file (and line or node) it's in, as the check says it.
	var place: String = ""
	var message: String = ""

	func is_error() -> bool:
		return severity == "error"


## What a whole run said.
class Result extends RefCounted:
	## False if the run never got to the end (it crashed, or couldn't start).
	var finished: bool = false
	var items: Array[Finding] = []

	func errors() -> int:
		return _count(true)

	func warnings() -> int:
		return _count(false)

	func _count(errors_wanted: bool) -> int:
		var found: int = 0
		for item: Finding in items:
			if item.is_error() == errors_wanted:
				found += 1
		return found


static func line_for(severity: String, category: String, place: String,
		message: String) -> String:
	return PROBLEM + JSON.stringify({"severity": severity, "category": category,
			"place": place, "message": message})


static func done_line(errors: int, warnings: int) -> String:
	return DONE + JSON.stringify({"errors": errors, "warnings": warnings})


static func read(output: String) -> Result:
	var result: Result = Result.new()
	for raw: String in output.split("\n"):
		var line: String = raw.trim_suffix("\r")
		if line.begins_with(DONE):
			result.finished = true
		elif line.begins_with(PROBLEM):
			var parsed: Variant = JSON.parse_string(line.substr(PROBLEM.length()))
			if not parsed is Dictionary:
				continue
			var said: Dictionary = parsed
			var item: Finding = Finding.new()
			item.severity = str(said.get("severity", "error"))
			item.category = str(said.get("category", ""))
			item.place = str(said.get("place", ""))
			item.message = str(said.get("message", ""))
			result.items.append(item)
	return result
