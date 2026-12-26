extends RefCounted

# Reference diagrams and difficulty levels live in constellation_data.gd.
const PATTERNS = preload("res://scripts/constellation_data.gd").PATTERNS

static func tier_for_level(level: int) -> int:
	if level <= 2:
		return 0
	if level <= 5:
		return 1
	return 2

static func normalize_path(points: Array) -> Array:
	if points.is_empty():
		return []
	var low: Vector2 = points[0]
	var high: Vector2 = points[0]
	for p in points:
		low = low.min(Vector2(p))
		high = high.max(Vector2(p))
	var size: Vector2 = high - low
	var scale_factor: float = maxf(size.x, size.y)
	if scale_factor < 0.0001:
		return []
	var offset: Vector2 = (Vector2.ONE * scale_factor - size) * 0.5
	var result: Array = []
	for p in points:
		result.append((Vector2(p) - low + offset) / scale_factor)
	return result

static func path_length(points: Array) -> float:
	var total: float = 0.0
	for i in range(1, points.size()):
		total += Vector2(points[i - 1]).distance_to(Vector2(points[i]))
	return total

static func resample(points: Array, count: int = 64) -> Array:
	if points.size() < 2 or count < 2:
		return []
	var lengths: Array = [0.0]
	for i in range(1, points.size()):
		lengths.append(float(lengths[-1]) + Vector2(points[i - 1]).distance_to(Vector2(points[i])))
	var total: float = lengths[-1]
	if total < 0.0001:
		return []
	var result: Array = []
	var segment: int = 1
	for i in range(count):
		var distance: float = total * float(i) / float(count - 1)
		while segment < lengths.size() - 1 and float(lengths[segment]) < distance:
			segment += 1
		var span: float = float(lengths[segment]) - float(lengths[segment - 1])
		var t: float = 0.0 if span < 0.0001 else (distance - float(lengths[segment - 1])) / span
		result.append(Vector2(points[segment - 1]).lerp(Vector2(points[segment]), t))
	return result

static func distance_to_path(point: Vector2, path: Array) -> float:
	var closest: float = INF
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
		closest = minf(closest, point.distance_to(nearest))
	return closest

static func is_closed_path(path: Array) -> bool:
	if path.size() < 4:
		return false
	return Vector2(path[0]).distance_to(Vector2(path[-1])) < 0.0001

static func canonical_loop(path: Array) -> Array:
	var loop: Array = path.duplicate()
	if loop.size() < 3:
		return loop
	if Vector2(loop[0]).distance_to(Vector2(loop[-1])) >= 0.0001:
		loop.append(loop[0])
	var signed_area: float = 0.0
	for i in range(1, loop.size()):
		signed_area += Vector2(loop[i - 1]).cross(Vector2(loop[i]))
	if signed_area < 0.0:
		loop.reverse()
	return loop

static func score(stroke: Array, pattern_id: int) -> float:
	# Compare geometry in both directions. Closed shapes can start at any point.
	if stroke.size() < 2:
		return INF
	var drawn: Array = normalize_path(stroke)
	var target: Array = normalize_path(PATTERNS[pattern_id]["points"])
	if drawn.size() < 2 or target.size() < 2:
		return INF
	if bool(PATTERNS[pattern_id]["closed"]):
		# Accept either winding direction and any starting star. Small gaps
		# at the end of a hand-drawn loop are closed before comparison.
		if Vector2(drawn[0]).distance_to(Vector2(drawn[-1])) > 0.30:
			return INF
		drawn = canonical_loop(drawn)
		target = canonical_loop(target)
	var drawn_length: float = path_length(drawn)
	var target_length: float = path_length(target)
	if drawn_length < 0.5 or target_length < 0.5:
		return INF
	var drawn_samples: Array = resample(drawn)
	var target_samples: Array = resample(target)
	if drawn_samples.is_empty() or target_samples.is_empty():
		return INF
	var error: float = 0.0
	for p in drawn_samples:
		error += distance_to_path(Vector2(p), target) / float(drawn_samples.size())
	for p in target_samples:
		error += distance_to_path(Vector2(p), drawn) / float(target_samples.size())
	# Penalize extensive retracing without requiring an exact drawing speed.
	# Branching diagrams may need retracing from a different starting star.
	var excess: float = maxf(0.0, drawn_length / target_length - 2.5)
	return error * 0.5 + excess * 0.025
