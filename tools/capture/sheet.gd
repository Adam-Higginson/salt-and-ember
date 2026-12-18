extends SceneTree
## One labelled comparison sheet from pictures already taken (#616).
##
## `capture.gd` sheets the shots it takes itself, by relaunching the game.
## Pictures from a live session are already on disk, so this sheets those,
## reusing the same [CaptureSheet] layout:
##
## [codeblock]
## C:/Godot/godot_console.exe --headless --path . -s res://tools/capture/sheet.gd -- \
##     --out <scratchpad>/framings.png --title "our_protagonist" \
##     --caption "fov 32 as authored, then three tries" \
##     --shot "baseline fov 32=<scratchpad>/a.png" --shot "tilt up, fov 36=<scratchpad>/d.png"
## [/codeblock]
##
## Everything after the lone `--` is this tool's. `--shot` is repeatable and
## takes `<label>=<path to a png>`; the pictures become one row of columns, in
## the order given. Headless is right here: nothing is rendered, the sheet is
## built out of Image alone.
##
## Prints one `SHEET: <path>` line and exits 0, or a `SHEET ERROR:` line and
## exits 2 if the command line or a picture was wrong.

const CELL_WIDTH: int = 520


func _init() -> void:
	var out: String = ""
	var title: String = "Comparison"
	var caption: String = ""
	var labels: PackedStringArray = PackedStringArray()
	var paths: PackedStringArray = PackedStringArray()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var at: int = 0
	while at < args.size():
		var word: String = args[at]
		at += 1
		var value: String = args[at] if at < args.size() else ""
		match word:
			"--out":
				out = value
				at += 1
			"--title":
				title = value
				at += 1
			"--caption":
				caption = value
				at += 1
			"--shot":
				var halves: PackedStringArray = value.split("=", true, 1)
				if halves.size() != 2 or halves[1].is_empty():
					_stop("--shot wants <label>=<path to a png>, not '%s'" % value)
					return
				labels.append(halves[0])
				paths.append(halves[1])
				at += 1
			_:
				_stop("there is no option %s" % word)
				return
	if out.is_empty():
		_stop("--out <path to write the sheet to> is needed")
		return
	if paths.is_empty():
		_stop("give at least one --shot <label>=<path to a png>")
		return
	var pictures: Array[Image] = []
	for path: String in paths:
		var picture: Image = Image.load_from_file(path)
		if picture == null or picture.is_empty():
			_stop("couldn't read a picture at %s" % path)
			return
		pictures.append(picture)
	var sheet: CaptureSheet = CaptureSheet.new()
	sheet.column_count = pictures.size()
	sheet.row_count = 1
	sheet.cell_size = CaptureSheet.cell_for(pictures[0].get_size(), CELL_WIDTH)
	var built: Image = sheet.build(title, caption, labels, PackedStringArray([""]), [pictures])
	var folder: Error = DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	if folder != OK:
		_stop("couldn't make the folder for %s (%s)" % [out, error_string(folder)])
		return
	var saved: Error = built.save_png(out)
	if saved != OK:
		_stop("couldn't write %s (%s)" % [out, error_string(saved)])
		return
	print("SHEET: %s" % out)
	quit(0)


func _stop(why: String) -> void:
	printerr("SHEET ERROR: %s" % why)
	print("SHEET ERROR: %s" % why)
	quit(2)
