extends Node2D

var game

func _process(_delta: float) -> void:
	if game != null and game.beam_left > 0:
		queue_redraw()
	elif visible:
		visible = false
	if game != null and game.beam_left > 0:
		visible = true

const ROSE := Color("ff488e")
const GOLD := Color("ffc76b")
const CREAM := Color("fff1d5")
const PLUM := Color("8c205e")

func glow_point(point: Vector2, radius: float, strength: float) -> void:
	draw_circle(point, radius * 2.7, Color(PLUM, 0.24 * strength), true, -1, true)
	draw_circle(point, radius * 1.8, Color(ROSE, 0.42 * strength), true, -1, true)
	draw_circle(point, radius, Color(GOLD, 0.9 * strength), true, -1, true)
	draw_circle(point, radius * 0.48, Color(CREAM, strength), true, -1, true)

func _draw() -> void:
	if game == null or game.player == null or game.beam_left <= 0:
		return
	var contact: Dictionary = game.beam_contact()
	var origin: Vector2 = game.player.position
	var direction: Vector2 = game.aim
	var normal := direction.orthogonal()
	var full_length: float = contact["distance"]
	# Start the visible beam just outside the sprite silhouette.
	if game.effects_overlay != null:
		var body: Rect2 = game.effects_overlay.player_bounds()
		if body.has_point(origin):
			var exit_distance := INF
			if direction.x > 0.0001:
				exit_distance = minf(exit_distance, (body.end.x - origin.x) / direction.x)
			elif direction.x < -0.0001:
				exit_distance = minf(exit_distance, (body.position.x - origin.x) / direction.x)
			if direction.y > 0.0001:
				exit_distance = minf(exit_distance, (body.end.y - origin.y) / direction.y)
			elif direction.y < -0.0001:
				exit_distance = minf(exit_distance, (body.position.y - origin.y) / direction.y)
			if is_finite(exit_distance):
				var offset := minf(full_length, maxf(0, exit_distance + 2))
				origin += direction * offset
				full_length -= offset
	var extend := smoothstep(0.0, game.BEAM_EXTEND, game.beam_age)
	var retract := smoothstep(0.0, game.BEAM_RETRACT, game.beam_left)
	var length := full_length * extend * retract
	var endpoint := origin + direction * length
	var t: float = game.beam_age
	var pulse := 1.0 + 0.16 * sin(t * 47.0)
	var strength := minf(extend * 2.0, 1.0) * minf(retract * 2.0, 1.0)
	if length > 0.5:
		if game.beam_art != null:
			draw_set_transform(origin, direction.angle(), Vector2.ONE)
			draw_texture_rect(game.beam_art, Rect2(0, -15 * pulse, length, 30 * pulse), false, Color(1, 0.65, 0.78, strength))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		draw_line(origin, endpoint, Color(PLUM, 0.45 * strength), 36 * pulse, true)
		draw_line(origin, endpoint, Color(ROSE, 0.52 * strength), 23 * pulse, true)
		draw_line(origin, endpoint, Color(ROSE, 0.95 * strength), 13 * pulse, true)
		draw_line(origin, endpoint, Color(GOLD, 0.95 * strength), 6 * pulse, true)
		draw_line(origin, endpoint, Color(CREAM, strength), 3 * pulse, true)
	# Deterministic moving motes require no particle nodes or GPU effects.
	for i in range(32):
		var life := fposmod(float(i) * 0.6180339 + t * (0.6 + float(i % 4) * 0.12), 1.0)
		var spread := sin(float(i) * 12.31 + t * 9.0) * (5.0 + float(i % 5) * 3.0)
		var pos := origin + direction * (length * life) + normal * spread
		var alpha := sin(life * PI) * strength
		draw_circle(pos, 1.2 + float(i % 3) * 0.65, Color(GOLD if i % 3 == 0 else ROSE, alpha), true, -1, true)
	glow_point(origin, 7 * pulse, strength)
	if extend >= 0.99 and retract >= 0.99:
		glow_point(endpoint, 8 * pulse, strength)
		if contact["enemy"] != null:
			for i in range(10):
				var life := fposmod(t * 2.8 + float(i) / 10.0, 1.0)
				var offset := Vector2.from_angle(float(i) * 2.4 + t * 2.0) * (5 + life * 24)
				draw_circle(endpoint + offset, 2.3 * (1.0 - life), Color(CREAM, 1.0 - life), true, -1, true)
