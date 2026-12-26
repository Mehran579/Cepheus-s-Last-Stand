extends SceneTree

const Patterns = preload("res://scripts/constellations.gd")

func _initialize() -> void:
	var failed: int = 0
	for id in range(Patterns.PATTERNS.size()):
		var path: Array = Patterns.PATTERNS[id]["points"].duplicate()
		if Vector2(path[0]).distance_to(Vector2(path[-1])) > 0.0001:
			continue
		var reversed: Array = path.duplicate()
		reversed.reverse()
		var forward_score: float = Patterns.score(path, id)
		var reverse_score: float = Patterns.score(reversed, id)
		if forward_score > 0.0001 or reverse_score > 0.0001:
			push_error("Loop failed in either direction: %s" % Patterns.PATTERNS[id]["name"])
			failed += 1
		# Start at another star and traverse in reverse.
		var shifted: Array = path.slice(0, path.size() - 1)
		shifted = shifted.slice(1) + shifted.slice(0, 1)
		shifted.append(shifted[0])
		shifted.reverse()
		if Patterns.score(shifted, id) > 0.0001:
			push_error("Shifted loop failed: %s" % Patterns.PATTERNS[id]["name"])
			failed += 1
	if failed == 0:
		print("Closed-loop direction checks passed.")
	quit(1 if failed > 0 else 0)
