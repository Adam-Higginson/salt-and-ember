extends StreamWater
## The oak pool is the head of the existing brook. Keep the painted waterfall below it intact.
const CENTRE := Vector2(-5.3, 45.95)


static func shape(p: Vector2, height: float) -> float:
	var offset: Vector2 = p - CENTRE
	var shore: float = (offset * Vector2(1.0, 0.84)).length()
	# A crescent of shallow water below the oak, clear of the launch point.
	var cove: float = smoothstep(-0.55, 1.28, offset.y) * smoothstep(3.5, 1.73, offset.y)
	shore -= cove * smoothstep(1.4, 3.1, offset.x) * 0.87
	# Feather the ends of the angled bridge into both footpaths.
	for foot: Vector2 in [Vector2(-9.25, 42.98), Vector2(-1.66, 41.20)]:
		height = lerpf(height, 7.83, smoothstep(2.05, 0.92, p.distance_to(foot)))
	# Leave room to run out from the swing beneath the far end of the log.
	if offset.x < -3.3:
		var landing: float = smoothstep(3.35, 1.58, offset.distance_to(Vector2(-5.77, -1.1)))
		height = lerpf(height, 7.9, landing)
	if offset.x > 3.6:
		# A sloping beach, clear of the path down from the hut.
		var beach: float = smoothstep(3.6, 4.52, offset.x) * smoothstep(7.2, 5.0, offset.x)
		height = lerpf(height, 7.94, beach * smoothstep(2.65, 1.48, absf(offset.y)))
	if shore < 5.6:
		var blend: float = smoothstep(5.5, 3.1, shore) * smoothstep(42.2, 44.35, p.y)
		var lip: float = smoothstep(2.58, 3.32, shore)
		var bed: float = 7.09 + lip * 1.03
		if offset.x > 0.0:
			var apron: float = smoothstep(2.33, 3.04, offset.x) * smoothstep(4.6, 3.4, offset.x)
			bed -= apron * 0.24
		# Keep the feeder and the throat open beneath the log and bridge.
		var run: float = absf(offset.x + offset.y * 0.29)
		if offset.y < 0:
			bed = lerpf(minf(height, 7.09), bed, smoothstep(0.74, 1.98, run))
		else:
			bed = lerpf(minf(height, 7.09 + offset.y * 0.12), bed, smoothstep(0.7, 1.57, run))
		var level: float = lerpf(height, bed, blend)
		# The sand under the oak must meet the end grain, without burying the log.
		level = lerpf(level, 8.01, smoothstep(1.32, 0.5, offset.distance_to(Vector2(2.95, 2.74))))
		level = lerpf(level, 8.0, smoothstep(1.37, 0.49, offset.distance_to(Vector2(-3.65, -1.96))))
		# Water reaches beneath the arch, but leave the landing to its left dry.
		var arch: float = smoothstep(1.72, 0.6, absf(offset.x + 3.24))
		arch *= smoothstep(0.18, 1.03, offset.y) * smoothstep(3.47, 2.28, offset.y)
		return lerpf(level, 6.92, arch)
	# A horizontal sand pocket keeps the coffer and both arch feet grounded.
	if p.x > 11 and p.x < 24 and absf(p.y - 14.0) < 6:
		var crown: float = smoothstep(2.05, 0.7, absf(p.x - 15.6))
		height = lerpf(height, -4.14, crown * smoothstep(5.2, 2.9, absf(p.y - 14.0)))
		var pocket: float = p.distance_to(Vector2(19.35, 14.25))
		height = lerpf(height, -5.42, smoothstep(3.7, 1.22, pocket))
	return height


# Hold the water level across the basin even where the original channel is deeper.
# The water drops over the sill on the upstream side of the bridge.
func _over_near(at: Vector2, flow: Vector2) -> float:
	var ground_y: float = super(at, flow)
	var outlet: float = CENTRE.y - BayFrame.seen(Vector3(at.x, 0.0, at.y)).y
	if outlet > 3.42:
		return ground_y
	var spill: float = smoothstep(2.62, 3.27, outlet)
	return lerpf(maxf(ground_y, 7.095), ground_y, spill)


func width_at(far: float) -> float:
	var spread: float = smoothstep(0.6, 2.88, far) * smoothstep(7.24, 5.22, far)
	return super(far) + spread * 4.8
