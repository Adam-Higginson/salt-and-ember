extends StreamWater
## The oak pool is the head of the existing brook. Keep the painted waterfall below it intact.
const CENTRE := Vector2(-5.3, 45.95)


static func shape(p: Vector2, height: float) -> float:
	var offset: Vector2 = p - CENTRE
	var shore: float = (offset * Vector2(1.0, 1.18)).length()
	if shore < 5.6:
		var blend: float = smoothstep(5.5, 3.1, shore) * smoothstep(42.2, 44.35, p.y)
		var lip: float = smoothstep(2.05, 3.32, shore)
		var bed: float = 7.09 + lip * 1.03
		# Keep the feeder and the throat open beneath the log and bridge.
		var run: float = absf(offset.x + offset.y * 0.29)
		if offset.y < 0:
			bed = lerpf(minf(height, 7.09), bed, smoothstep(0.74, 1.98, run))
		else:
			bed = lerpf(minf(height, 7.09 + offset.y * 0.12), bed, smoothstep(0.7, 1.57, run))
		return lerpf(height, bed, blend)
	# A horizontal sand pocket keeps the coffer and both arch feet grounded.
	if p.x > 11 and p.x < 24 and absf(p.y - 14.0) < 6:
		var crown: float = smoothstep(2.05, 0.7, absf(p.x - 15.6))
		height = lerpf(height, -4.14, crown * smoothstep(5.2, 2.9, absf(p.y - 14.0)))
		var pocket: float = p.distance_to(Vector2(19.35, 14.25))
		height = lerpf(height, -5.42, smoothstep(3.7, 1.22, pocket))
	return height


func width_at(far: float) -> float:
	var spread: float = smoothstep(0.6, 3.64, far) * smoothstep(8.0, 4.55, far)
	return super(far) + spread * 3.55
