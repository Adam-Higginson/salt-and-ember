class_name SightlineCheck
extends RefCounted
## Whether a [SightTarget] can be seen from each [SightViewpoint], and what is
## in the way (#632). Usable from a test (see [method run]) and from the
## command [code]tools/sightline/sightline.gd[/code].
##
## For each viewpoint it looks from the eye to a grid of points through the
## target's box. A point is hidden if a collision body is on the line (the
## player and other characters are not), or if any node in group
## [code]sight_occluders[/code] says the line passes through one of its things
## ([TreePlanter]'s crowns do, which have no collider). The share of points in
## view is the target's visible share. It is an estimate by lines, not a
## picture: the render loop's pictures from each viewpoint are the proof.

## How many blockers to name for each viewpoint.
const NAMED: int = 4


## Every target seen from every viewpoint under [param scene], as an array of
## [code]{viewpoint, target, eye, seen, of, share, verdict, expect, ok,
## blocked_by}[/code]. [code]verdict[/code] is "visible", "partly" or "hidden";
## [code]ok[/code] is false when the viewpoint's expectation isn't met.
static func run(scene: Node, space: PhysicsDirectSpaceState3D) -> Array[Dictionary]:
	var tree: SceneTree = scene.get_tree()
	var results: Array[Dictionary] = []
	var occluders: Array[Node] = tree.get_nodes_in_group(&"sight_occluders")
	for node: Node in tree.get_nodes_in_group(SightViewpoint.GROUP):
		var viewpoint: SightViewpoint = node as SightViewpoint
		if viewpoint == null or not scene.is_ancestor_of(viewpoint):
			continue
		var eye: Vector3 = viewpoint.eye(space)
		for found: Node in tree.get_nodes_in_group(SightTarget.GROUP):
			var target: SightTarget = found as SightTarget
			if target == null or not scene.is_ancestor_of(target):
				continue
			var one: Dictionary = look(space, eye, target, occluders)
			one["viewpoint"] = str(viewpoint.name)
			one["target"] = str(target.name)
			var about_it: bool = viewpoint.target_name.is_empty() \
					or viewpoint.target_name == str(target.name)
			# An expectation about another target says nothing about this one.
			one["expect"] = viewpoint.expect if about_it else "any"
			var kind: String = one["verdict"]
			one["ok"] = _meets(str(one["expect"]), kind)
			results.append(one)
	return results


## One target seen from one eye.
static func look(space: PhysicsDirectSpaceState3D, eye: Vector3, target: SightTarget,
		occluders: Array[Node] = []) -> Dictionary:
	var skip: Array[RID] = Sightline.bodies_under(target.owner_node())
	var points: PackedVector3Array = target.sample_points()
	var seen: int = 0
	var counts: Dictionary[String, int] = {}
	for point: Vector3 in points:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, point)
		query.exclude = skip
		var blockers: Array[String] = []
		var hit: Dictionary = space.intersect_ray(query)
		while not hit.is_empty():
			var collider: Object = hit["collider"]
			var body: CollisionObject3D = collider as CollisionObject3D
			if body is CharacterBody3D or body is Crewmate:
				# A person standing there is not the wood. Look past them. Islanders
				# and the story's people are Crewmates, which are static bodies.
				skip.append(body.get_rid())
				query.exclude = skip
				hit = space.intersect_ray(query)
				continue
			blockers.append(_name_of(body))
			break
		for node: Node in occluders:
			if node.has_method(&"occluders_across"):
				var said: Array = node.call(&"occluders_across", eye, point)
				for name_of: Variant in said:
					blockers.append(str(name_of))
		if blockers.is_empty():
			seen += 1
		for blocker: String in blockers:
			counts[blocker] = counts.get(blocker, 0) + 1
	var share: float = float(seen) / float(maxi(points.size(), 1))
	var names: Array[String] = _most_common(counts)
	return {"eye": [eye.x, eye.y, eye.z], "target_at": _list(target.centre_point()),
			"seen": seen, "of": points.size(), "share": share,
			"verdict": verdict(share, target.hidden_below, target.visible_from),
			"blocked_by": names}


## "visible", "partly" or "hidden" for a [param share] of the target in view.
static func verdict(share: float, hidden_below: float, visible_from: float) -> String:
	if share < hidden_below:
		return "hidden"
	if share >= visible_from:
		return "visible"
	return "partly"


## The lines to print for [param results], one per viewpoint and target.
static func report(results: Array[Dictionary]) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for one: Dictionary in results:
		var blocked: Array = one["blocked_by"]
		var tail: String = "" if blocked.is_empty() else "  blocked by " + ", ".join(
				PackedStringArray(blocked))
		var expected: String = one["expect"]
		var fine: bool = one["ok"]
		var share: float = one["share"]
		var kind: String = one["verdict"]
		var flag: String = "" if expected == "any" else ("  [expected %s: %s]" % [expected,
				"ok" if fine else "FAILED"])
		lines.append("%s -> %s: %s (%d of %d points, %d%%)%s%s" % [one["viewpoint"],
				one["target"], kind.to_upper(), one["seen"], one["of"],
				roundi(share * 100.0), tail, flag])
	return lines


static func _meets(expect: String, verdict_now: String) -> bool:
	match expect:
		"visible":
			return verdict_now == "visible"
		"hidden":
			return verdict_now == "hidden"
	return true


static func _list(point: Vector3) -> Array:
	return [point.x, point.y, point.z]


static func _name_of(body: CollisionObject3D) -> String:
	if body == null:
		return "something unnamed"
	var parent: Node = body.get_parent()
	return body.name if parent == null else "%s/%s" % [parent.name, body.name]


static func _most_common(counts: Dictionary[String, int]) -> Array[String]:
	var keys: Array[String] = []
	keys.assign(counts.keys())
	keys.sort_custom(func(a: String, b: String) -> bool:
			return counts[a] > counts[b])
	return keys.slice(0, NAMED)
