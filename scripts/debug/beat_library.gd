@tool
class_name BeatLibrary
extends RefCounted
## Finds the beat presets: every [BeatPreset] saved in [constant FOLDER], and
## answers what the picker and the editor workspace (#350) ask of them: by
## chapter, and by quest and stage.
##
## [code]@tool[/code] so the editor workspace can use it. The [code]*_in[/code]
## forms take the presets to look through, so tests can give their own.

## Where the presets live.
const FOLDER: String = "res://data/beats"


## Every preset, by [member BeatPreset.order] and then file name.
static func all() -> Array[BeatPreset]:
	var found: Array[BeatPreset] = []
	var names: PackedStringArray = DirAccess.get_files_at(FOLDER)
	names.sort()
	for file_name: String in names:
		# An exported game lists resources with a .remap ending.
		var path: String = "%s/%s" % [FOLDER, file_name.trim_suffix(".remap")]
		if not path.ends_with(".tres"):
			continue
		var preset: BeatPreset = load(path) as BeatPreset
		if preset != null:
			found.append(preset)
	sort(found)
	return found


## Puts [param presets] in picker order: by [member BeatPreset.order], then id.
static func sort(presets: Array[BeatPreset]) -> void:
	presets.sort_custom(func(a: BeatPreset, b: BeatPreset) -> bool:
			return a.order < b.order or (a.order == b.order and a.id() < b.id()))


## The preset called [param id] (see [method BeatPreset.id]), or null.
static func find(id: StringName) -> BeatPreset:
	for preset: BeatPreset in all():
		if preset.id() == id:
			return preset
	return null


## The chapters, in story order: see [method chapters_in].
static func chapters() -> PackedStringArray:
	return chapters_in(all())


## The chapter headings of [param presets] ([method BeatPreset.chapter_label]),
## in the order of each chapter's first moment, with "Other" (moments with no
## chapter, or typed as "Other") last.
static func chapters_in(presets: Array[BeatPreset]) -> PackedStringArray:
	var ordered: Array[BeatPreset] = presets.duplicate()
	sort(ordered)
	var found: PackedStringArray = PackedStringArray()
	var other: bool = false
	for preset: BeatPreset in ordered:
		var heading: String = preset.chapter_label()
		if heading == BeatPreset.NO_CHAPTER:
			other = true
		elif not found.has(heading):
			found.append(heading)
	if other:
		found.append(BeatPreset.NO_CHAPTER)
	return found


## The moments under the heading [param chapter] (as [method chapters] names
## it), in picker order.
static func in_chapter(chapter: String) -> Array[BeatPreset]:
	return in_chapter_of(all(), chapter)


## [method in_chapter], looking through [param presets].
static func in_chapter_of(presets: Array[BeatPreset], chapter: String) -> Array[BeatPreset]:
	var found: Array[BeatPreset] = []
	for preset: BeatPreset in presets:
		if preset.chapter_label() == chapter:
			found.append(preset)
	sort(found)
	return found


## The moments about quest [param quest], or only those at its [param stage].
static func at_stage(quest: StringName, stage: StringName = &"") -> Array[BeatPreset]:
	return at_stage_of(all(), quest, stage)


## [method at_stage], looking through [param presets].
static func at_stage_of(presets: Array[BeatPreset], quest: StringName,
		stage: StringName = &"") -> Array[BeatPreset]:
	var found: Array[BeatPreset] = []
	for preset: BeatPreset in presets:
		if preset.quest == quest and (stage == &"" or preset.stage == stage):
			found.append(preset)
	sort(found)
	return found
