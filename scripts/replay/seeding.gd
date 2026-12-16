class_name Seeding
extends RefCounted
## Opt-in reproducibility (#599): one master seed, and a stable seed of its own
## for each thing that makes random choices, so a situation can be played twice
## and behave the same way. Off unless asked for, when every site shuffles
## itself as before and ordinary play is as random as ever.
##
## Turn it on with [code]--repro-seed=7[/code] after the lone "--" on the command
## line (the DebugTools autoload reads it before the main scene loads), or call
## [method use] in a tool or a test before making the scene.
##
## Each site's seed comes from the master seed, the site's name and where its
## node sits in the tree, so adding one more thing that rolls dice doesn't shift
## what the others roll. Anything still using the global generator shares one
## stream, seeded from the master seed.
##
## It makes our own randomness repeat; it does not by itself make a run
## deterministic (see docs/replay.md for what has and hasn't been shown).

const ARGUMENT: String = "--repro-seed"

static var _on: bool = false
static var _master: int = 0
static var _issued: Dictionary[String, int] = {}


## Whether reproducibility mode is on.
static func is_on() -> bool:
	return _on


## The master seed, meaningful only while [method is_on].
static func master() -> int:
	return _master


## Turns the mode on. Call it before the scene to be replayed is made.
static func use(master_seed: int) -> void:
	_on = true
	_master = master_seed
	_issued.clear()
	seed(master_seed)


## Turns the mode off again, for tests.
static func off() -> void:
	_on = false
	_master = 0
	_issued.clear()
	randomize()


## Turns the mode on if [param args] ask for it, as
## [code]--repro-seed=7[/code] or [code]--repro-seed 7[/code]. Otherwise leaves
## things as they are. Returns why a seed that was asked for can't be used (see
## [method problem_in]): whoever called must stop, not run unseeded.
static func begin_from_args(args: PackedStringArray) -> String:
	var problem: String = problem_in(args)
	var value: String = _asked_for(args)
	if problem.is_empty() and value.is_valid_int():
		use(value.to_int())
	return problem


## Why the seed [param args] ask for can't be used, or nothing if they ask for
## none or for a whole number.
static func problem_in(args: PackedStringArray) -> String:
	for arg: String in args:
		if arg == ARGUMENT or arg.begins_with(ARGUMENT + "="):
			var value: String = _asked_for(args)
			if value.is_valid_int():
				return ""
			return "%s needs a whole number, not '%s'" % [ARGUMENT, value]
	return ""


## The seed for [param site] at [param node], or 0 while the mode is off. Never
## 0 while it's on, as some sites read 0 as "shuffle me".
static func seed_for(node: Node, site: StringName) -> int:
	if not _on:
		return 0
	var key: String = key_of(node, site)
	var made: int = ("%d|%s" % [_master, key]).hash()
	if made == 0:
		made = 1
	_issued[key] = made
	return made


## Seeds [param rng] for [param site] at [param node], or shuffles it while the
## mode is off.
static func apply(rng: RandomNumberGenerator, node: Node, site: StringName) -> void:
	if _on:
		rng.seed = seed_for(node, site)
	else:
		rng.randomize()


## A new generator for [param site] at [param node]: see [method apply].
static func new_rng(node: Node, site: StringName) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	apply(rng, node, site)
	return rng


## Seconds for things that run on a clock rather than on frame time (a bob, a
## pulse, a cooldown): the machine's clock while the mode is off, and the
## physics ticks played while it's on, so they fall on the same frames twice.
static func seconds() -> float:
	if _on:
		return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
	return Time.get_ticks_msec() / 1000.0


## The seeds handed out so far, by key, for comparing two runs.
static func issued() -> Dictionary[String, int]:
	return _issued.duplicate()


## Where [param node] is, and what for. A node the engine named for us (they
## start with "@" and carry a running number) is known by its class and its
## place among its siblings instead.
static func key_of(node: Node, site: StringName) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var at: Node = node
	while at != null:
		var part: String = String(at.name)
		if part.is_empty() or part.begins_with("@"):
			part = "%s#%d" % [at.get_class(), at.get_index()]
		parts.append(part)
		at = at.get_parent()
	parts.reverse()
	return "%s:%s" % [site, "/".join(parts)]


# The text given as the seed, or nothing.
static func _asked_for(args: PackedStringArray) -> String:
	for i: int in args.size():
		if args[i].begins_with(ARGUMENT + "="):
			return args[i].trim_prefix(ARGUMENT + "=")
		if args[i] == ARGUMENT:
			return args[i + 1] if i + 1 < args.size() else ""
	return ""
