extends Node2D

const AudioBridge = preload("res://scripts/audio_bridge.gd")

const ROSE := Color("ff488e")
const PLUM := Color("8c205e")
const CREAM := Color("fff1d5")
const VIOLET := Color("e69bc9")
const GOLD := Color("ffd36a")
const BURST_ACCENT := Color("ff6b85")
const LASER_GOLD := Color("ffda48")
const LASER_CORE := Color("fff6bb")
const LASER_SHADOW := Color("b96812")
var game
var events: Array[Dictionary] = []
var trail: Array[Dictionary] = []
var was_charged := false
var sample_left := 0.0
var clock := 0.0
var shake_left := 0.0
var shake_duration := 0.16
var shake_strength := 3.0
var camera: Camera2D
var bounds_cache: Dictionary = {}

func _ready() -> void:
	camera = Camera2D.new()
	camera.position = Vector2(592, 324)
	add_child(camera)

func clear_effects() -> void:
	events.clear()
	trail.clear()
	was_charged = false
	sample_left = 0
	shake_left = 0
	if camera != null:
		camera.offset = Vector2.ZERO
	queue_redraw()

func burst(pos: Vector2) -> void:
	AudioBridge.play_sfx("whoosh", -2.0)
	events.append({"kind": "burst", "pos": pos, "body": player_bounds(), "age": 0.0, "life": 0.85})
	shake(0.16, 3.0)

func stroke_cast(points: Array) -> void:
	if points.size() < 2:
		return
	AudioBridge.play_sfx("cast", -4.0, 0.1)
	events.append({"kind": "stroke_cast", "pos": points[0], "points": PackedVector2Array(points), "age": 0.0, "life": 0.38})

func shake(duration: float, strength: float) -> void:
	# Keep simultaneous kills from stacking into an excessive shake.
	if strength >= shake_strength * (shake_left / shake_duration):
		shake_duration = duration
		shake_left = duration
		shake_strength = strength

func star_arrival(pos: Vector2) -> void:
	AudioBridge.play_sfx("arrival", -9.0, 0.12)
	events.append({"kind": "arrival", "pos": pos, "age": 0.0, "life": 0.42})

func enemy_landing(pos: Vector2) -> void:
	AudioBridge.play_sfx("landing", -7.0, 0.10)
	events.append({"kind": "landing", "pos": pos, "age": 0.0, "life": 0.35})

func shooter_zap(pos: Vector2) -> void:
	AudioBridge.play_sfx("zap", -6.0, 0.10)
	events.append({"kind": "muzzle", "pos": pos, "age": 0.0, "life": 0.24})

func enemy_death(pos: Vector2, enemy_kind: int) -> void:
	AudioBridge.enemy_shatter()
	events.append({"kind": "death", "pos": pos, "enemy_kind": enemy_kind, "age": 0.0, "life": 0.55})
	shake(0.12, 2.2)
	if events.size() > 128:
		events.pop_front()

func player_hit(pos: Vector2) -> void:
	AudioBridge.play_sfx("hurt")
	events.append({"kind": "hurt", "pos": pos, "age": 0.0, "life": 0.38})
	shake(0.28, 5.0)

func player_heal(pos: Vector2) -> void:
	events.append({"kind": "heal", "pos": pos, "age": 0.0, "life": 0.65})

func impact(pos: Vector2) -> void:
	events.append({"kind": "impact", "pos": pos, "age": 0.0, "life": 0.4})
	if events.size() > 32:
		events.pop_front()

func _process(delta: float) -> void:
	clock += delta
	var charged: bool = game != null and game.player != null and game.player.charge_left > 0
	if was_charged and not charged and game != null and game.player != null:
		events.append({"kind": "end", "pos": game.player.position, "age": 0.0, "life": 0.45})
	was_charged = charged
	sample_left -= delta
	if charged and sample_left <= 0:
		var visual = game.player.visual
		var texture: Texture2D = null
		var sprite_scale := Vector2.ONE
		var flipped := false
		if visual != null and visual.visible and visual.sprite_frames != null:
			texture = visual.sprite_frames.get_frame_texture(visual.animation, visual.frame)
			sprite_scale = visual.scale
			flipped = visual.flip_h
		trail.append({"pos": game.player.position, "age": 0.0, "texture": texture, "scale": sprite_scale, "flip": flipped})
		sample_left = 0.045
	for i in range(trail.size() - 1, -1, -1):
		trail[i].age += delta
		if trail[i].age >= 0.38:
			trail.remove_at(i)
	for i in range(events.size() - 1, -1, -1):
		events[i].age += delta
		if events[i].age >= events[i].life:
			events.remove_at(i)
	shake_left = maxf(0, shake_left - delta)
	if camera != null:
		camera.offset = Vector2(sin(clock * 91), cos(clock * 113)) * (shake_left / shake_duration) * shake_strength
	if charged or not trail.is_empty() or not events.is_empty() or was_charged:
		queue_redraw()
	elif visible:
		# Clear the previous frame when the last effect expires.
		queue_redraw()

# Measure the visible pixels once per animation frame, accounting for sprite scale.
func player_bounds() -> Rect2:
	if game == null or game.player == null:
		return Rect2(-12, -12, 24, 24)
	var player = game.player
	var visual = player.visual
	if visual == null or not visual.visible or visual.sprite_frames == null:
		return Rect2(player.position - Vector2.ONE * 13, Vector2.ONE * 26)
	var texture: Texture2D = visual.sprite_frames.get_frame_texture(visual.animation, visual.frame)
	if texture == null:
		return Rect2(player.position - Vector2.ONE * 13, Vector2.ONE * 26)
	var key := texture.get_instance_id()
	if not bounds_cache.has(key):
		var image := texture.get_image()
		var used := Rect2i(Vector2i.ZERO, Vector2i(texture.get_size()))
		if image != null:
			if image.is_compressed():
				image.decompress()
			if not image.is_compressed():
				used = image.get_used_rect()
		bounds_cache[key] = used
	var pixels: Rect2i = bounds_cache[key]
	if not pixels.has_area():
		return Rect2(player.position - Vector2.ONE * 13, Vector2.ONE * 26)
	var local := Rect2(Vector2(pixels.position), Vector2(pixels.size))
	if visual.centered:
		local.position -= texture.get_size() * 0.5
	if visual.flip_h:
		local.position.x = -local.end.x
	if visual.flip_v:
		local.position.y = -local.end.y
	local.position += visual.offset
	var scale_value: Vector2 = visual.scale
	return Rect2(player.position + visual.position + local.position * scale_value, local.size * scale_value)

func ellipse_glow(center: Vector2, radii: Vector2, color: Color, outline: bool = false) -> void:
	if radii.x < 1 or radii.y < 1:
		return
	draw_set_transform(center, 0, radii)
	if outline:
		draw_arc(Vector2.ZERO, 1, 0, TAU, 64, color, 0.055, true)
	else:
		draw_circle(Vector2.ZERO, 1, color, true, -1, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func star(pos: Vector2, radius: float, color: Color, angle: float = 0.0) -> void:
	# Lines avoid triangulating tiny or nearly degenerate fading polygons.
	if radius < 1.0 or color.a < 0.01:
		return
	for i in range(4):
		var direction := Vector2.from_angle(angle + float(i) * PI / 4.0)
		var length := radius if i % 2 == 0 else radius * 0.45
		draw_line(pos - direction * length, pos + direction * length, color, maxf(1, radius * 0.18), true)

func draw_warning_trace() -> void:
	if game.warning_duration <= 0:
		return
	var remaining: float = game.warning_path_length * clampf(1.0 - game.warning_left / game.warning_duration, 0.0, 1.0)
	for edge in game.warning_path:
		var a: Vector2 = game.formation[edge.x]
		var b: Vector2 = game.formation[edge.y]
		var length := a.distance_to(b)
		if length < 0.001:
			continue
		if remaining <= 0:
			break
		var tip := a.lerp(b, minf(remaining / length, 1.0))
		draw_line(a, tip, Color(LASER_SHADOW, 0.75), 8, true)
		draw_line(a, tip, LASER_GOLD, 4, true)
		draw_line(a, tip, LASER_CORE, 1.5, true)
		if remaining <= length:
			draw_circle(tip, 11, Color(LASER_GOLD, 0.22), true, -1, true)
			draw_circle(tip, 5, Color(LASER_GOLD, 0.85), true, -1, true)
			star(tip, 7, LASER_CORE, clock * 3)
			break
		remaining -= length

func draw_formation() -> void:
	if game == null or game.lost:
		return
	for edge in game.formation_edges:
		var a: Vector2 = game.formation[edge.x]
		var b: Vector2 = game.formation[edge.y]
		if game.phase == "fire":
			var pulse := 1.0 + 0.10 * sin(clock * 35)
			draw_line(a, b, Color(LASER_SHADOW, 0.38), 34 * pulse, true)
			draw_line(a, b, Color(LASER_GOLD, 0.55), 19 * pulse, true)
			if game.enemy_laser_art != null:
				var vector := b - a
				if vector.length_squared() > 0.01:
					draw_set_transform(a, vector.angle(), Vector2.ONE)
					draw_texture_rect(game.enemy_laser_art, Rect2(0, -12, vector.length(), 24), false, Color(LASER_GOLD, 0.7))
					draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			draw_line(a, b, LASER_GOLD, 8 * pulse, true)
			draw_line(a, b, LASER_CORE, 3 * pulse, true)
			for i in range(7):
				var t := fposmod(clock * 0.9 + float(i) / 7.0, 1.0)
				star(a.lerp(b, t), 3.5, LASER_CORE, clock)
		elif game.phase == "warning":
			draw_line(a, b, Color(LASER_GOLD, 0.22), 1.5, true)
		else:
			draw_line(a, b, Color(LASER_GOLD, 0.28), 2, true)
	if game.phase == "warning":
		draw_warning_trace()
	for point in game.formation:
		var power := 1.0 if game.phase == "fire" else (0.8 if game.phase == "warning" else 0.4)
		draw_arc(point, 10 + power * 3, 0, TAU, 32, Color(LASER_GOLD, power), 2, true)
		if game.phase == "fire":
			draw_circle(point, 10, Color(LASER_GOLD, 0.35), true, -1, true)
			star(point, 10, LASER_CORE, clock * 0.5)
	# Holders remain visibly energized after reaching their assigned stars.
	for enemy in game.enemies:
		if enemy.slot < 0 or not enemy.was_at_star:
			continue
		var center: Vector2 = enemy.position
		var pulse := 1.0 + 0.08 * sin(clock * 9 + float(enemy.slot))
		var radius := 21.0 * pulse
		draw_arc(center, radius, 0, TAU, 48, Color(LASER_SHADOW, 0.95), 7, true)
		draw_arc(center, radius, 0, TAU, 48, Color(LASER_GOLD, 0.95), 3.5, true)
		draw_arc(center, radius + 5, clock * 2, clock * 2 + PI * 1.35, 32, Color(LASER_CORE, 0.85), 2, true)
		for i in range(4):
			var angle := clock * 2.5 + TAU * float(i) / 4.0
			var point := center + Vector2.from_angle(angle) * (radius + 6)
			star(point, 4.5, LASER_CORE, angle)

func draw_event(event: Dictionary, t: float, pos: Vector2) -> void:
	var alpha := 1.0 - t
	match event.kind:
		"heal":
			var radius := 14.0 + 14.0 * t
			draw_arc(pos, radius, 0, TAU, 48, Color("9dffdc", alpha * 0.7), 2, true)
			for i in range(7):
				var angle := TAU * float(i) / 7.0
				var point := pos + Vector2.from_angle(angle) * radius + Vector2(0, -22 * t)
				star(point, 4 * alpha, Color("d5ffed", alpha))
		"landing":
			var radius := 8.0 + 22.0 * t
			draw_set_transform(pos, 0, Vector2(1, 0.38))
			draw_arc(Vector2.ZERO, radius, 0, TAU, 36, Color("b9a4dd", alpha * 0.7), 2, true)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			for i in range(6):
				var offset := Vector2.from_angle(TAU * float(i) / 6.0) * radius
				draw_circle(pos + Vector2(offset.x, offset.y * 0.38 - 5 * sin(t * PI)), 2 * alpha + 0.5, Color("d4c0ee", alpha), true, -1, true)
		"muzzle":
			draw_circle(pos, 13 * alpha + 1, Color("92e8c0", alpha * 0.45), true, -1, true)
			draw_arc(pos, 8 + 14 * t, 0, TAU, 32, Color("f5ffe8", alpha), 2, true)
			star(pos, 9 * alpha, Color("f5ffe8", alpha), t * PI)
		"stroke_cast":
			var points: PackedVector2Array = event.points
			var glow := pow(alpha, 2.0)
			draw_polyline(points, Color("9b2dff", 0.32 * glow), 22.0 * alpha + 2.0, true)
			draw_polyline(points, Color("ed36dc", 0.75 * glow), 12.0 * alpha + 1.0, true)
			draw_polyline(points, Color("ff9cf1", glow), 6.0 * alpha + 1.0, true)
			draw_polyline(points, Color(1, 1, 1, glow), 2.5 * alpha + 0.5, true)
			var stride := maxi(1, int(points.size() / 10.0))
			for i in range(0, points.size(), stride):
				var offset := Vector2.from_angle(float(i) * 2.4) * t * 12.0
				star(points[i] + offset, 5.0 * alpha, Color("fff0ff", glow), t * PI)
		"arrival":
			# Brief settling arcs keep arrival distinct from an area attack.
			var radius := lerpf(23.0, 16.0, 1.0 - pow(1.0 - t, 2))
			var tint := Color("a9c9ff")
			for i in range(3):
				var angle := TAU * float(i) / 3.0 + t * 0.3
				draw_arc(pos, radius, angle, angle + 0.65, 16, Color(tint, 0.65 * alpha), 1.8, true)
			var glint := pos + Vector2(0, -radius - 3 * sin(t * PI))
			star(glint, 3.5 * alpha, Color("d9e7ff", alpha))
		"death":
			var color := Color("ff729d") if int(event.enemy_kind) == 0 else (Color("ffae58") if int(event.enemy_kind) == 1 else Color("c595ff"))
			var radius := 8 + 34 * (1 - pow(1 - t, 2))
			draw_circle(pos, 12 * alpha + 1, Color(color, 0.55 * alpha), true, -1, true)
			draw_arc(pos, radius, 0, TAU, 40, Color(color, alpha), 2, true)
			for i in range(12):
				var direction := Vector2.from_angle(float(i) * 2.39996)
				var tip := pos + direction * radius * (0.7 + float(i % 4) * 0.13)
				draw_line(tip - direction * 6 * alpha, tip, Color(color, alpha), 2, true)
				star(tip, 3 * alpha, Color(CREAM, alpha), t)
		"hurt":
			var radius := 16 + 38 * t
			draw_arc(pos, radius, 0, TAU, 48, Color("ff5378", alpha), 4 * alpha + 1, true)
			for i in range(8):
				var direction := Vector2.from_angle(TAU * float(i) / 8)
				draw_line(pos + direction * radius, pos + direction * (radius + 8 * alpha), Color(CREAM, alpha), 2, true)
			var size: Vector2 = game.SIZE
			for inset in range(4):
				draw_rect(Rect2(Vector2.ONE * inset * 3, size - Vector2.ONE * inset * 6), Color(1, 0.18, 0.3, alpha * 0.32), false, 4, true)

func _draw() -> void:
	draw_formation()
	if game != null and game.drawing:
		for marker in game.live_markers:
			var point: Vector2 = marker
			draw_circle(point, 11, Color("a52bff60"), true, -1, true)
			draw_arc(point, 7, 0, TAU, 28, Color("ff65d9"), 2.5, true)
			draw_circle(point, 4, Color("fffaff"), true, -1, true)
	if game != null and game.drawing and not game.stroke.is_empty():
		var tip: Vector2 = game.stroke[-1]
		var pulse := 1.0 + 0.12 * sin(clock * 18)
		draw_circle(tip, 10 * pulse, Color("a52bff25"), true, -1, true)
		draw_circle(tip, 6 * pulse, Color("ff36cb66"), true, -1, true)
		draw_circle(tip, 3 * pulse, Color("fffaff"), true, -1, true)
		star(tip, 10 * pulse, Color("fffaff"), clock * 2)
		for i in range(4):
			var angle := clock * 5 + TAU * float(i) / 4.0
			var mote := tip + Vector2.from_angle(angle) * (11 + float(i % 2) * 4)
			star(mote, 2.5, Color("d575ff"), angle)
	for mote in trail:
		var life: float = 1.0 - float(mote.age) / 0.38
		var pos: Vector2 = mote.pos
		if mote.texture != null:
			var scale_value: Vector2 = mote.scale
			if mote.flip:
				scale_value.x *= -1
			draw_set_transform(pos, 0, scale_value)
			draw_texture(mote.texture, -Vector2(mote.texture.get_size()) * 0.5, Color(ROSE, 0.25 * life))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		draw_circle(pos, 12 * life, Color(ROSE, 0.12 * life), true, -1, true)
		star(pos, 8 * life, Color(VIOLET, 0.65 * life), clock)
	# Draw a luminous aura and orbiting constellation during charge.
	if was_charged and game != null and game.player != null:
		var body := player_bounds()
		var center := body.get_center()
		var pulse := 1.0 + 0.035 * sin(clock * 12)
		var radii := (body.size * 0.5 + Vector2(7, 9)) * pulse
		# Layer a dark rim, saturated rose and a hot gold edge around the sprite.
		var rim := PackedVector2Array()
		var flames := PackedVector2Array()
		for i in range(65):
			var angle := TAU * float(i) / 64.0
			var unit := Vector2.from_angle(angle)
			var ripple := 1.0 + 0.04 * sin(angle * 8 + clock * 5)
			rim.append(center + unit * radii * ripple)
			var spike := pow(maxf(0, sin(angle * 9 - clock * 4)), 6)
			flames.append(center + unit * (radii + Vector2(6, 8)) * (1.0 + 0.22 * spike) + Vector2(0, -5 * spike))
		draw_polyline(flames, Color(PLUM, 0.95), 7, true)
		draw_polyline(flames, Color(ROSE, 0.95), 3, true)
		draw_polyline(rim, Color(PLUM, 0.95), 8, true)
		draw_polyline(rim, Color(ROSE, 1.0), 5, true)
		draw_polyline(rim, Color(CREAM, 0.95), 1.6, true)
		var previous := Vector2.ZERO
		var first := Vector2.ZERO
		for i in range(5):
			var unit := Vector2.from_angle(clock * 2.0 + TAU * float(i) / 5.0)
			var point := center + unit * (radii + Vector2(9, 11))
			if i == 0:
				first = point
			else:
				draw_line(previous, point, Color(GOLD, 0.8), 1.5, true)
			star(point, 5, Color(CREAM, 1), clock)
			previous = point
		draw_line(previous, first, Color(GOLD, 0.8), 1.5, true)
		for i in range(16):
			var t := fposmod(clock * 1.7 + float(i) * 0.618, 1.0)
			var unit := Vector2.from_angle(float(i) * 2.4 + clock)
			var point := center + unit * radii * (0.95 + t * 0.8) + Vector2(0, -t * 8)
			star(point, 4.5 * (1 - t), Color(GOLD if i % 2 == 0 else ROSE, 1 - t))

	for event in events:
		var t: float = clampf(float(event.age) / float(event.life), 0, 1)
		var pos: Vector2 = event.pos
		var kind: String = event.kind
		if kind in ["arrival", "death", "hurt", "heal", "stroke_cast", "landing", "muzzle"]:
			draw_event(event, t, pos)
			continue
		var warm := kind == "burst"
		var primary: Color = GOLD if warm else ROSE
		var secondary: Color = BURST_ACCENT if warm else VIOLET
		var radius: float = (125 if warm else 38) * (1.0 - pow(1.0 - t, 3))
		if kind == "end":
			radius = 38 * (1.0 - t)
		var alpha := 1.0 - t
		if warm and event.has("body"):
			var body: Rect2 = event.body
			var glow := body.size * (0.5 + t * 0.4)
			ellipse_glow(body.get_center(), glow, Color(GOLD, 0.42 * alpha))
			var start_radius := minf(95, maxf(body.size.x, body.size.y) * 0.5 + 5)
			radius = lerpf(start_radius, 125.0, 1.0 - pow(1.0 - t, 3))
		draw_circle(pos, maxf(1, radius * 0.22), Color(primary, 0.20 * alpha), true, -1, true)
		for ring in range(3):
			var r := radius * (1.0 - float(ring) * 0.19)
			if r > 1:
				draw_arc(pos, r, 0, TAU, 80, Color(primary if ring != 1 else secondary, alpha * (0.85 - ring * 0.15)), maxf(1, 5 * alpha - ring), true)
		for i in range(26 if warm else 12):
			var angle := float(i) * 2.39996
			var dist := radius * (0.65 + float(i % 5) * 0.13)
			var point := pos + Vector2.from_angle(angle) * dist
			star(point, (3 + float(i % 3) * 1.5) * alpha, Color(primary if i % 2 == 0 else secondary, alpha), angle + t)
		if warm:
			for i in range(6):
				var angle := TAU * float(i) / 6 + 0.2
				var a := pos + Vector2.from_angle(angle) * radius * 0.70
				var b := pos + Vector2.from_angle(angle + 0.18) * radius * 0.88
				draw_line(a, b, Color(GOLD, alpha * 0.7), 1.5, true)
				star(b, 3 * alpha, Color(GOLD, alpha))

	# Temporary bounds display. The circle matches the arena-edge movement margin.
	if game != null and game.show_player_bounds and game.player != null:
		var bounds := player_bounds()
		var center: Vector2 = game.player.position
		draw_rect(bounds, Color(1.0, 0.9, 0.25, 0.95), false, 1.5)
		draw_arc(center, game.player.collision_radius(), 0, TAU, 48, Color(0.3, 1.0, 0.65, 0.95), 2, true)
		draw_line(center - Vector2(4, 0), center + Vector2(4, 0), Color.WHITE, 1.5, true)
		draw_line(center - Vector2(0, 4), center + Vector2(0, 4), Color.WHITE, 1.5, true)
