@tool
class_name SeCatalogDomain
extends RefCounted
## One part of the [SeCatalog]. A domain reads lazily, keeps what it read in
## [method cached], and forgets it when told.

var _catalog: WeakRef
var _cache: Dictionary[StringName, Variant] = {}


func attach(catalog: SeCatalog) -> void:
	_catalog = weakref(catalog)


## The catalog this belongs to (held weakly, so neither keeps the other).
func owner() -> SeCatalog:
	var found: SeCatalog = _catalog.get_ref()
	return found


## What [param build] returns, kept until [method clear].
func cached(key: StringName, build: Callable) -> Variant:
	if not _cache.has(key):
		_cache[key] = build.call()
	return _cache[key]


func clear() -> void:
	_cache.clear()


## Override to forget what depends on the open location.
func location_changed(_path: String) -> void:
	pass


## Every file under [param folder] ending [param ending], sorted by path.
static func files_in(folder: String, ending: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(ending):
			found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(files_in(folder.path_join(sub), ending))
	found.sort()
	return found
