extends RefCounted

const Patterns = preload("res://scripts/constellations.gd")
static var cache: Dictionary = {}

# Decorative prefix fitting. Casting still uses Patterns.score independently.
static func candidates(id: int) -> Array:
	if cache.has(id):
		return cache[id]
	var original: Array = Patterns.PATTERNS[id]["points"].duplicate()
	var closed: bool = Patterns.PATTERNS[id]["closed"]
	if closed and original.size() > 2 and Vector2(original[0]).is_equal_approx(original[-1]):
		original.pop_back()
	var paths: Array = []
	var starts := mini(original.size(), 8) if closed else 1
	for start in range(starts):
		for reverse in range(2):
			var path: Array = []
			for step in range(original.size()):
				var index := (start + (step if reverse == 0 else -step) + original.size()) % original.size() if closed else (step if reverse == 0 else original.size() - 1 - step)
				path.append(original[index])
			if closed:
				path.append(path[0])
			var samples: Array = Patterns.resample(path, 25)
			if samples.is_empty():
				continue
			for k in range(3, 25, 3):
				var prefix: Array = samples.slice(0, k + 1)
				paths.append({"path": path, "samples": Patterns.resample(prefix, 16), "fraction": float(k) / 24.0})
	cache[id] = paths
	return paths

static func markers(stroke: Array, ids: Array) -> Array:
	if stroke.is_empty():
		return []
	var result: Array = [stroke[0]]
	var length: float = Patterns.path_length(stroke)
	if length < 16 or ids.is_empty():
		return result
	var drawn: Array = Patterns.resample(stroke, 16)
	if drawn.is_empty():
		return result
	var best := INF
	var best_scale := 0.0
	var best_path: Array = []
	var best_fraction := 0.0
	for id in ids:
		for candidate in candidates(int(id)):
			var samples: Array = candidate.samples
			var origin := Vector2(samples[0])
			var numerator := 0.0
			var denominator := 0.0
			for i in range(1, drawn.size()):
				var a := Vector2(samples[i]) - origin
				var b := Vector2(drawn[i]) - Vector2(drawn[0])
				numerator += a.dot(b)
				denominator += a.length_squared()
			if denominator < 0.00001:
				continue
			var scale_value := numerator / denominator
			if scale_value < 10:
				continue
			var error := 0.0
			for i in range(1, drawn.size()):
				var predicted := Vector2(drawn[0]) + (Vector2(samples[i]) - origin) * scale_value
				error += predicted.distance_squared_to(drawn[i])
			error = sqrt(error / float(drawn.size())) / length
			if error < best:
				best = error
				best_scale = scale_value
				best_path = candidate.path
				best_fraction = candidate.fraction
	if best > 0.075 or best_path.is_empty():
		return result
	var path_length: float = Patterns.path_length(best_path)
	var traveled := 0.0
	for i in range(1, best_path.size()):
		traveled += Vector2(best_path[i - 1]).distance_to(best_path[i])
		if traveled > path_length * best_fraction + 8.0 / best_scale:
			break
		var point := Vector2(stroke[0]) + (Vector2(best_path[i]) - Vector2(best_path[0])) * best_scale
		if Patterns.distance_to_path(point, stroke) <= clampf(best_scale * 0.045, 8, 16):
			result.append(point)
	return result
