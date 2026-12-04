@tool
class_name SeCatalog
extends RefCounted
## The one way to list content: everything else asks it, and nobody else
## walks folders. It is split into one file per domain in
## [code]core/catalog/[/code] (places, story, direct, ...), so areas built
## side by side add their queries without touching a shared file. Domains are
## made the first time they're asked for, cache what they read, and are
## cleared when files change.
##
## Ask a domain through its own [code]of[/code]:
## [codeblock]
## SeCatalogStory.of(services.catalog).moments()
## [/codeblock]

## Everything read has been forgotten: lists should be asked for again.
signal cleared

const DOMAIN_FOLDER: String = "res://addons/salt_ember/core/catalog"

var editor: SeEditor

var _domains: Dictionary[StringName, SeCatalogDomain] = {}


func _init(bridge: SeEditor) -> void:
	editor = bridge


## The domain kept in [code]core/catalog/<domain_name>.gd[/code].
func domain(domain_name: StringName) -> SeCatalogDomain:
	if not _domains.has(domain_name):
		var script: GDScript = load("%s/%s.gd" % [DOMAIN_FOLDER, domain_name]) as GDScript
		var made: SeCatalogDomain = script.new()
		made.attach(self)
		_domains[domain_name] = made
	return _domains[domain_name]


## Forgets everything: files have changed.
func clear() -> void:
	for made: SeCatalogDomain in _domains.values():
		made.clear()
	cleared.emit()


## The open location is now [param path]: forgets only what depends on it.
func location_changed(path: String) -> void:
	for made: SeCatalogDomain in _domains.values():
		made.location_changed(path)
