extends Node2D

const Patterns = preload("res://scripts/constellations.gd")
const EnemyConstellations = preload("res://scripts/enemy_constellations.gd")
const Player = preload("res://scripts/player.gd")
const Enemy = preload("res://scripts/enemy.gd")
const SIZE := Vector2(1152, 648)
const BOUNDS := Rect2(24, 72, 1104, 386)
const COLORS := [Color("82dfff"), Color("ffd27e"), Color("cfabff")]
const SLOT_NAMES := ["BEAM", "BURST", "CHARGE"]
const SLOT_UNLOCK := [2, 1, 3]
const MATCH_LIMIT := 0.09
const BEAM_TICK := 0.2
const BEAM_DAMAGE := 0.2
const FORMATION_RETRY_LIMIT := 20.0
const PROJECTILE_SPEED := 85.0
const ORBIT_RADIUS := 34.0
const ORBIT_RATE := 2.4

# Optional artwork assigned in the Arena scene Inspector.
@export_group("Arena artwork")
@export var background_art: Texture2D
@export var floor_art: Texture2D
@export var projectile_art: Texture2D
@export var card_art: Texture2D
@export var beam_art: Texture2D
@export var enemy_laser_art: Texture2D
@export var interface_font: Font

var player
var enemies: Array = []
var projectiles: Array = []
var cards: Array = []
var used: Array = []
var wave := 1
var drawing := false
var stroke: Array = []
var phase := "gather"
var formation_edges: Array = []
var enemy_patterns: Array = []
var formation_index: int = 0
var pending_formation: bool = false
var fire_left := 0.0
var cooldown_left := 0.0
var warning_left := 0.0
var beam_left := 0.0
var burst_left := 0.0
var aim := Vector2.RIGHT
var flash_left := 0.0
var message := ""
var message_left := 0.0
var lost := false
var stars: Array = []
var formation: Array = []
var spawned := 0
var quota := 0
var spawn_delay := 0.0
var beam_tick_left := 0.0
var retry_left: float = -1.0
var laser_hit: bool = false

# Each finger owns one control until it is released.
const MOVE_CENTER := Vector2(82, 552)
const AIM_CENTER := Vector2(665, 552)
const STICK_RADIUS := 51.0
const RESTART_RECT := Rect2(1000, 8, 128, 48)
var touch_mode := false
var move_finger := -1
var aim_finger := -1
var draw_finger := -1
var move_stick := Vector2.ZERO
var aim_stick := Vector2.ZERO
var touch_aim := Vector2.RIGHT

func reset_touch() -> void:
	move_finger = -1
	aim_finger = -1
	draw_finger = -1
	move_stick = Vector2.ZERO
	aim_stick = Vector2.ZERO
	touch_aim = Vector2.RIGHT

func _ready() -> void:
	get_window().content_scale_size = Vector2i(1152, 648)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	touch_mode = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(120):
		stars.append(Vector2(rng.randf_range(0, SIZE.x), rng.randf_range(0, SIZE.y)))
	build_enemy_patterns()
	start_game()

func start_game() -> void:
	reset_touch()
	for child in get_children():
		if child.name != "FloorTiles":
			child.queue_free()
	enemies.clear()
	projectiles.clear()
	formation.clear()
	formation_edges = []
	wave = 1
	formation_index = 0
	pending_formation = false
	retry_left = -1.0
	laser_hit = false
	lost = false
	drawing = false
	stroke.clear()
	beam_left = 0
	burst_left = 0
	player = Player.new()
	add_child(player)
	player.position = BOUNDS.get_center()
	spawn_wave()
	say("Draw a card's pattern anywhere in the arena. Release to cast.")

func say(value: String) -> void:
	message = value
	message_left = 2.3

func deal() -> void:
	cards.clear()
	used = [false, false, false]
	# Tier weights are totals, independent of the number of patterns in a tier.
	var progress: float = clampf(float(wave - 1) / 19.0, 0, 1)
	var weights: Array = [lerpf(82, 12, progress), lerpf(13, 58, progress), lerpf(5, 30, progress)]
	var pools: Array = [[], [], []]
	for id in range(Patterns.PATTERNS.size()):
		var tier: int = Patterns.tier_for_level(int(Patterns.PATTERNS[id]["level"]))
		pools[tier].append(id)
	var hard_count: int = 0
	for slot in range(3):
		var available_weights: Array = weights.duplicate()
		if hard_count >= 2:
			available_weights[2] = 0.0
		for tier in range(3):
			if pools[tier].is_empty():
				available_weights[tier] = 0.0
		var rolled_tier: int = roll_tier(available_weights)
		if rolled_tier < 0:
			break
		# Avoid putting nearly identical drawings in the same hand.
		pools[rolled_tier].shuffle()
		var chosen_index: int = 0
		for j in range(pools[rolled_tier].size()):
			var candidate: int = pools[rolled_tier][j]
			var distinct: bool = true
			for existing in cards:
				var a: float = Patterns.score(Patterns.PATTERNS[candidate]["points"], int(existing))
				var b: float = Patterns.score(Patterns.PATTERNS[existing]["points"], candidate)
				if minf(a, b) < 0.035:
					distinct = false
					break
			if distinct:
				chosen_index = j
				break
		var chosen: int = pools[rolled_tier][chosen_index]
		pools[rolled_tier].remove_at(chosen_index)
		cards.append(chosen)
		if rolled_tier == 2:
			hard_count += 1
	flash_left = 0.65

func roll_tier(weights: Array) -> int:
	var total: float = 0.0
	for weight in weights:
		total += float(weight)
	if total <= 0:
		return -1
	var roll: float = randf() * total
	for i in range(weights.size()):
		roll -= float(weights[i])
		if roll < 0:
			return i
	for i in range(weights.size() - 1, -1, -1):
		if float(weights[i]) > 0:
			return i
	return -1

func build_enemy_patterns() -> void:
	enemy_patterns.clear()
	# Keep the original introductory formations.
	enemy_patterns.append({
		"name": "Triangulum", "level": 3, "min_wave": 1,
		"stars": [Vector2(0.5, 0.10), Vector2(0.93, 0.90), Vector2(0.07, 0.90)],
		"edges": [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 0)]
	})
	enemy_patterns.append({
		"name": "Kite", "level": 4, "min_wave": 2,
		"stars": [Vector2(0.5, 0.08), Vector2(0.93, 0.5), Vector2(0.5, 0.92), Vector2(0.07, 0.5)],
		"edges": [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 0)]
	})
	enemy_patterns.append({
		"name": "Cassiopeia", "level": 4, "min_wave": 2,
		"stars": [Vector2(0.07, 0.12), Vector2(0.28, 0.88), Vector2(0.5, 0.20), Vector2(0.72, 0.88), Vector2(0.93, 0.12)],
		"edges": [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4)]
	})
	for pattern in EnemyConstellations.PATTERNS:
		if pattern["name"] in ["Triangulum", "Cassiopeia"]:
			continue
		var level: int = pattern["level"]
		var unlock_wave: int = 1 + (level - 3)
		if level == 8:
			unlock_wave = 7
		enemy_patterns.append({
			"name": pattern["name"],
			"level": level,
			"min_wave": unlock_wave,
			"stars": pattern["stars"],
			"edges": pattern["edges"]
		})

func apply_formation() -> void:
	var pattern: Dictionary = enemy_patterns[formation_index]
	formation.clear()
	formation_edges = pattern["edges"]
	for point in pattern["stars"]:
		var normalized: Vector2 = Vector2(point)
		if formation_index >= 3:
			normalized = Vector2.ONE * 0.07 + normalized * 0.86
		formation.append(BOUNDS.position + normalized * BOUNDS.size)
	for e in enemies:
		e.slot = -1

func next_formation(available_enemies: int) -> bool:
	# Prefer the highest unlocked level that can be formed. Within that
	# level, continue from the current position in the library.
	var best_index: int = -1
	var best_level: int = 0
	for step in range(1, enemy_patterns.size()):
		var index: int = (formation_index + step) % enemy_patterns.size()
		var pattern: Dictionary = enemy_patterns[index]
		var level: int = pattern["level"]
		if int(pattern["min_wave"]) <= wave and pattern["stars"].size() <= available_enemies and level > best_level:
			best_index = index
			best_level = level
	if best_index >= 0:
		formation_index = best_index
		apply_formation()
		pending_formation = false
		retry_left = -1.0
		laser_hit = false
		return true
	pending_formation = true
	retry_left = -1.0
	return false

func spawn_wave() -> void:
	spawned = 0
	quota = maxi(6, formation.size() + 2) + int((wave - 1) / 2.0) * 2
	if formation.is_empty():
		apply_formation()
	if pending_formation:
		next_formation(enemies.size() + quota)
	for e in enemies:
		e.scale_to_wave(wave)
	spawn_delay = 0
	phase = "gather"
	warning_left = 0
	fire_left = 0
	cooldown_left = 1.0
	deal()
	say("Wave %d" % wave)

func spawn_enemy() -> void:
	var e = Enemy.new()
	if wave >= 2 and spawned % 3 == 1:
		e.kind = Enemy.Kind.INFLATER
	if wave >= 3 and spawned % 3 == 2:
		e.kind = Enemy.Kind.SHOOTER
	e.scale_to_wave(wave)
	e.orbit_angle = randf_range(0, TAU)
	add_child(e)
	var edge := randi_range(0, 3)
	var pos := Vector2(randf_range(BOUNDS.position.x, BOUNDS.end.x), randf_range(BOUNDS.position.y, BOUNDS.end.y))
	match edge:
		0: pos.x = BOUNDS.position.x + 15
		1: pos.x = BOUNDS.end.x - 15
		2: pos.y = BOUNDS.position.y + 15
		3: pos.y = BOUNDS.end.y - 15
	e.position = pos
	enemies.append(e)
	spawned += 1

func update_stick(index: int, point: Vector2) -> void:
	if index == move_finger:
		move_stick = ((point - MOVE_CENTER) / STICK_RADIUS).limit_length()
		if move_stick.length() < 0.12:
			move_stick = Vector2.ZERO
	elif index == aim_finger:
		aim_stick = ((point - AIM_CENTER) / STICK_RADIUS).limit_length()
		if aim_stick.length() >= 0.15:
			touch_aim = aim_stick.normalized()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		start_game()
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		touch_mode = true
		# Input positions are in viewport coordinates, including stretch.
		var point: Vector2 = get_canvas_transform().affine_inverse() * event.position
		if event is InputEventScreenTouch:
			if event.pressed:
				if RESTART_RECT.has_point(point):
					start_game()
					return
				if lost or player == null:
					return
				if point.distance_to(MOVE_CENTER) <= STICK_RADIUS + 16 and move_finger == -1:
					move_finger = event.index
					update_stick(event.index, point)
				elif point.distance_to(AIM_CENTER) <= STICK_RADIUS + 16 and aim_finger == -1:
					aim_finger = event.index
					update_stick(event.index, point)
				elif BOUNDS.has_point(point) and draw_finger == -1:
					draw_finger = event.index
					drawing = true
					stroke = [point]
			else:
				if event.index == move_finger:
					move_finger = -1
					move_stick = Vector2.ZERO
				elif event.index == aim_finger:
					aim_finger = -1
					aim_stick = Vector2.ZERO
				elif event.index == draw_finger:
					if drawing:
						stroke.append(point)
						drawing = false
						cast_stroke()
					stroke.clear()
					draw_finger = -1
		else:
			if event.index == move_finger or event.index == aim_finger:
				update_stick(event.index, point)
			elif event.index == draw_finger and drawing and not stroke.is_empty():
				if Vector2(stroke[-1]).distance_to(point) >= 4:
					stroke.append(point)
		queue_redraw()
		return
	# Ignore mouse events synthesized from touch.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.pressed and move_finger == -1 and aim_finger == -1 and draw_finger == -1:
		touch_mode = false
	if touch_mode or lost or player == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if BOUNDS.has_point(event.position):
				drawing = true
				stroke = [event.position]
		elif drawing:
			stroke.append(event.position)
			drawing = false
			cast_stroke()
			stroke.clear()
	elif event is InputEventMouseMotion and drawing:
		if Vector2(stroke[-1]).distance_to(event.position) >= 4:
			stroke.append(event.position)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset_touch()
		drawing = false
		stroke.clear()

func cast_stroke() -> void:
	if stroke.size() < 3 or Patterns.path_length(stroke) < 35:
		say("Draw a larger pattern")
		return
	var best := INF
	var slot := -1
	for i in range(3):
		if used[i] or wave < SLOT_UNLOCK[i]:
			continue
		var score: float = Patterns.score(stroke, cards[i])
		if score < best:
			best = score
			slot = i
	if slot < 0 or best > MATCH_LIMIT:
		say("Pattern not recognized")
		return
	used[slot] = true
	aim = touch_aim if touch_mode else player.global_position.direction_to(get_global_mouse_position())
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	match slot:
		0:
			# Allow one extra tick after the time needed to defeat a full-HP enemy.
			var enemy_hp: int = Enemy.MAX_HP + int((wave - 1) / 4.0)
			beam_left = (float(enemy_hp) / BEAM_DAMAGE + 1.0) * BEAM_TICK
			beam_tick_left = BEAM_TICK
		1:
			burst_left = 0.35
			for e in enemies.duplicate():
				if e.position.distance_to(player.position) < 125:
					damage_enemy(e, e.max_hp)
		2:
			player.charge_left = 2.2
	say(SLOT_NAMES[slot] + " cast")
	var all_used := true
	for i in range(3):
		if wave >= SLOT_UNLOCK[i] and not used[i]:
			all_used = false
	if all_used:
		deal()

func damage_enemy(e, amount: float) -> void:
	if enemies.has(e) and e.take_damage(amount):
		remove_enemy(e)

func remove_enemy(e) -> void:
	if not enemies.has(e):
		return
	var was_in_formation: bool = e.slot >= 0
	enemies.erase(e)
	e.queue_free()
	if was_in_formation:
		if retry_left < 0 and not pending_formation:
			retry_left = FORMATION_RETRY_LIMIT
		phase = "gather"
		warning_left = 0
		fire_left = 0
		cooldown_left = 0.8

func _physics_process(delta: float) -> void:
	if player == null or lost:
		return
	player.tick(delta, BOUNDS, move_stick)
	flash_left = maxf(0, flash_left - delta)
	message_left = maxf(0, message_left - delta)
	burst_left = maxf(0, burst_left - delta)
	beam_left = maxf(0, beam_left - delta)
	beam_tick_left = maxf(0, beam_tick_left - delta)
	if beam_left > 0:
		aim = touch_aim if touch_mode else player.position.direction_to(get_global_mouse_position())
		if aim == Vector2.ZERO:
			aim = Vector2.RIGHT
		if beam_tick_left <= 0:
			beam_tick_left = BEAM_TICK
			var contact: Dictionary = beam_contact()
			var first = contact["enemy"]
			if first != null:
				damage_enemy(first, BEAM_DAMAGE)
	spawn_delay = maxf(0, spawn_delay - delta)
	var free_slots: int = formation.size() + 4 + mini(wave - 1, 6) - enemies.size()
	var remaining: int = quota - spawned
	# Wait for room for a burst, except near the end of the quota.
	if free_slots > 0 and remaining > 0 and spawn_delay <= 0:
		if free_slots >= 4 or remaining <= free_slots:
			var roll: float = randf()
			var burst_size: int = 1 if roll < 0.25 else randi_range(3, 4 + mini(int((wave - 1) / 5.0), 3))
			var amount: int = mini(burst_size, mini(free_slots, remaining))
			for i in range(amount):
				spawn_enemy()
			var pace: float = clampf(float(wave - 1) / 19.0, 0, 1)
			spawn_delay = randf_range(lerpf(3.5, 2.0, pace), lerpf(5.0, 3.5, pace))
	if spawned >= quota and enemies.size() <= 2 and enemies.size() < formation.size():
		wave += 1
		spawn_wave()
		return
	if retry_left >= 0:
		retry_left -= delta
		if retry_left <= 0:
			phase = "gather"
			fire_left = 0
			warning_left = 0
			cooldown_left = 2.5
			next_formation(enemies.size() + quota - spawned)
	assign_stars(delta)
	var ready_count := 0
	for i in range(enemies.size()):
		var e = enemies[i]
		e.tick(delta, minf(72.0 + float(wave - 1) * 3.0, 150.0), player.position)
		if e.slot >= 0 and e.position.distance_to(formation[e.slot]) < 7:
			ready_count += 1
		if e.shot_ready:
			var dir: Vector2 = e.position.direction_to(player.position)
			if dir == Vector2.ZERO:
				dir = Vector2.RIGHT
			projectiles.append({"pos": e.position, "vel": dir * PROJECTILE_SPEED, "life": 9.0})
		if e.expanded > 0 and e.position.distance_to(player.position) < 46:
			player.hurt()
		if player.charge_left > 0 and e.position.distance_to(player.position) < 26:
			damage_enemy(e, e.max_hp)
			ready_count = 0
			break
		if e.position.distance_to(player.position) < 22 and player.stun <= 0:
			player.stun = 0.35
			player.hurt()
	cooldown_left = maxf(0, cooldown_left - delta)
	if phase == "gather" and not pending_formation and cooldown_left <= 0 and ready_count == formation.size():
		phase = "warning"
		warning_left = maxf(1.25, 2.4 - float(wave - 1) * 0.06)
	elif phase == "warning":
		warning_left -= delta
		if warning_left <= 0:
			phase = "fire"
			fire_left = 2.5
			laser_hit = false
	elif phase == "fire":
		fire_left -= delta
		if not laser_hit and touches_laser(player.position):
			laser_hit = player.hurt()
		if fire_left <= 0:
			phase = "gather"
			var advanced: bool = next_formation(enemies.size() + quota - spawned)
			cooldown_left = 2.5
			if advanced:
				say("Next formation: " + str(enemy_patterns[formation_index]["name"]))
	for p in projectiles.duplicate():
		p.pos += Vector2(p.vel) * delta
		p.life -= delta
		if Vector2(p.pos).distance_to(player.position) < 17:
			player.hurt()
			projectiles.erase(p)
		elif p.life <= 0 or not BOUNDS.has_point(p.pos):
			projectiles.erase(p)
	if player.hp <= 0:
		lost = true
		reset_touch()
		drawing = false
		stroke.clear()
	queue_redraw()

func assign_stars(delta: float) -> void:
	var occupied: Array = []
	for i in range(formation.size()):
		var holder = null
		for e in enemies:
			if e.slot == i:
				holder = e
				break
		if holder == null:
			var closest: float = INF
			for e in enemies:
				if e.slot >= 0:
					continue
				var distance: float = e.position.distance_squared_to(formation[i])
				if distance < closest:
					closest = distance
					holder = e
			if holder != null:
				holder.slot = i
		if holder != null:
			holder.goal = formation[i]
			occupied.append(holder)
	for e in enemies:
		if e.slot >= 0:
			continue
		var nearest_holder = null
		var nearest_distance: float = INF
		# Prefer stars that have already been reached.
		for holder in occupied:
			if holder.position.distance_to(holder.goal) >= 7:
				continue
			var distance: float = e.position.distance_squared_to(holder.position)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest_holder = holder
		if nearest_holder == null:
			for holder in occupied:
				var distance: float = e.position.distance_squared_to(holder.position)
				if distance < nearest_distance:
					nearest_distance = distance
					nearest_holder = holder
		if nearest_holder != null:
			e.orbit_angle += ORBIT_RATE * delta
			e.goal = (nearest_holder.position + Vector2.from_angle(e.orbit_angle) * ORBIT_RADIUS).clamp(BOUNDS.position + Vector2.ONE * 14, BOUNDS.end - Vector2.ONE * 14)

# Find the first enemy touched by the beam, including its hit radius.
func beam_contact() -> Dictionary:
	var first = null
	var distance: float = 650.0
	for e in enemies:
		var relative: Vector2 = e.position - player.position
		var along: float = relative.dot(aim)
		var side: float = absf(relative.cross(aim))
		if along < 0 or side >= 19:
			continue
		var entry: float = maxf(0, along - sqrt(19.0 * 19.0 - side * side))
		if entry < distance:
			distance = entry
			first = e
	return {"enemy": first, "distance": distance}

func touches_laser(point: Vector2) -> bool:
	for edge in formation_edges:
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(point, formation[edge.x], formation[edge.y])
		if nearest.distance_to(point) < 15:
			return true
	return false

func game_font() -> Font:
	return interface_font if interface_font != null else ThemeDB.fallback_font

func draw_beam_texture(start: Vector2, end: Vector2, texture: Texture2D, width: float) -> void:
	var vector := end - start
	if vector.length_squared() < 0.01:
		return
	draw_set_transform(start, vector.angle(), Vector2.ONE)
	draw_texture_rect(texture, Rect2(0, -width / 2, vector.length(), width), false)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func label_at(pos: Vector2, value: String, size: int, color: Color) -> void:
	draw_string(game_font(), pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func draw_pattern(id: int, rect: Rect2, color: Color) -> void:
	var pts := PackedVector2Array()
	for p in Patterns.PATTERNS[id]["points"]:
		pts.append(rect.position + Vector2(p) * rect.size)
	draw_polyline(pts, color, 2, true)
	for p in pts:
		draw_circle(p, 3.5, color)
	if not pts.is_empty():
		draw_arc(pts[0], 6, 0, TAU, 24, Color.WHITE, 1.5, true)

func draw_stick(center: Vector2, value: Vector2, caption: String, color: Color) -> void:
	draw_circle(center, STICK_RADIUS, Color(0.08, 0.13, 0.24, 0.92))
	draw_arc(center, STICK_RADIUS, 0, TAU, 48, color, 2, true)
	draw_circle(center + value * STICK_RADIUS, 17, color)
	draw_string(game_font(), center + Vector2(-45, 70), caption, HORIZONTAL_ALIGNMENT_CENTER, 90, 14, Color.WHITE)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("0b1023"))
	if background_art != null:
		draw_texture_rect(background_art, Rect2(Vector2.ZERO, SIZE), false)
	else:
		for p in stars:
			draw_circle(p, 1.3, Color("435575"))
	if floor_art != null:
		draw_texture_rect(floor_art, BOUNDS, false)
	else:
		draw_rect(BOUNDS, Color("141c35"), true)
	draw_rect(BOUNDS, Color("51678f"), false, 2)
	for x in range(48, 1128, 48):
		draw_line(Vector2(x, 73), Vector2(x, 457), Color(0.3, 0.4, 0.6, 0.10))
	for y in range(96, 458, 48):
		draw_line(Vector2(25, y), Vector2(1127, y), Color(0.3, 0.4, 0.6, 0.10))
	# Draw each edge separately so branching constellations keep their shape.
	for edge in formation_edges:
		var a: Vector2 = formation[edge.x]
		var b: Vector2 = formation[edge.y]
		draw_line(a, b, Color(0.5, 0.65, 0.95, 0.25), 2, true)
		if phase == "warning":
			draw_line(a, b, Color("ff688b"), 2, true)
		elif phase == "fire":
			if enemy_laser_art != null:
				draw_beam_texture(a, b, enemy_laser_art, 26)
			else:
				draw_line(a, b, Color(1, 0.15, 0.35, 0.25), 26, true)
				draw_line(a, b, Color("ff688b"), 9, true)
				draw_line(a, b, Color("ffe4ef"), 3, true)
	for point in formation:
		draw_arc(point, 10, 0, TAU, 24, Color(0.6, 0.75, 1, 0.45), 2, true)
		draw_circle(point, 3, Color(0.6, 0.75, 1, 0.5))
	if beam_left > 0 and player != null:
		var contact: Dictionary = beam_contact()
		var endpoint: Vector2 = player.position + aim * float(contact["distance"])
		if beam_art != null:
			draw_beam_texture(player.position, endpoint, beam_art, 30)
		else:
			draw_line(player.position, endpoint, Color(0.3, 0.8, 1, 0.25), 30, true)
			draw_line(player.position, endpoint, COLORS[0], 8, true)
	if burst_left > 0 and player != null:
		draw_arc(player.position, 125 * (1 - burst_left / 0.35) + 8, 0, TAU, 64, COLORS[1], 4, true)
	for p in projectiles:
		if projectile_art != null:
			draw_texture_rect(projectile_art, Rect2(Vector2(p.pos) - Vector2(8, 8), Vector2(16, 16)), false)
		else:
			draw_circle(p.pos, 6, Color("d8a5ff"))
	if drawing and stroke.size() > 1:
		draw_polyline(PackedVector2Array(stroke), Color("a3edff"), 3, true)
	label_at(Vector2(24, 39), "CEPHEUS  /  LAST STAND", 22, Color("d9eaff"))
	label_at(Vector2(340, 39), "WAVE %d   HP %d   LEFT %d" % [wave, player.hp if player != null else 3, quota - spawned + enemies.size()], 20, Color("d9eaff"))
	if touch_mode:
		draw_rect(RESTART_RECT, Color("263754"))
		draw_rect(RESTART_RECT, Color("82dfff"), false, 2)
		label_at(RESTART_RECT.position + Vector2(23, 31), "RESTART", 17, Color.WHITE)
	else:
		label_at(Vector2(755, 38), "WASD move  /  Hold LMB draw  /  R restart", 15, Color("92a9ca"))
	if not enemy_patterns.is_empty():
		var current: Dictionary = enemy_patterns[formation_index]
		if not touch_mode:
			label_at(Vector2(38, 483), "ENEMY FORMATION  /  %s  /  LEVEL %d" % [current["name"], current["level"]], 15, Color("b0c8ff"))
			label_at(Vector2(38, 508), "CASTING", 20, Color("d9eaff"))
			label_at(Vector2(38, 538), "Hold LMB and trace a card from its first star to its last.", 17, Color("92a9ca"))
			label_at(Vector2(38, 564), "Release to cast. Spend every unlocked card to refresh the hand.", 17, Color("92a9ca"))
			label_at(Vector2(38, 590), "Red lines warn of enemy lasers. Only the lines deal damage.", 17, Color("ff829b"))
	if touch_mode:
		draw_stick(MOVE_CENTER, move_stick, "MOVE", COLORS[0])
		draw_stick(AIM_CENTER, aim_stick, "AIM", COLORS[2])
		label_at(Vector2(160, 532), "Draw inside the arena", 18, Color("d9eaff"))
		label_at(Vector2(160, 560), "Lift finger to cast", 17, Color("92a9ca"))
		label_at(Vector2(160, 589), "Wave %d  /  HP %d" % [wave, player.hp if player != null else 3], 17, Color("92a9ca"))
	if cards.size() == 3:
		for i in range(3):
			var r := Rect2(747 + i * 130, 471, 120, 143)
			if card_art != null:
				draw_texture_rect(card_art, r, false)
			else:
				draw_rect(r, Color("202c48"))
			draw_rect(r, COLORS[i], false, 2)
			if wave < SLOT_UNLOCK[i]:
				label_at(r.position + Vector2(9, 73), "LOCKED", 16, Color("7889a5"))
			elif used[i]:
				label_at(r.position + Vector2(12, 73), "USED", 18, Color("7889a5"))
			else:
				draw_pattern(cards[i], Rect2(r.position + Vector2(17, 28), Vector2(86, 86)), COLORS[i])
				label_at(r.position + Vector2(7, 20), SLOT_NAMES[i], 15, COLORS[i])
				var level: int = Patterns.PATTERNS[cards[i]]["level"]
				label_at(r.position + Vector2(99, 19), str(level), 13, Color("d9eaff"))
				var card_name: String = Patterns.PATTERNS[cards[i]]["name"]
				var font_size: int = 11 if card_name.length() > 13 else 13
				draw_string(game_font(), r.position + Vector2(4, 135), card_name, HORIZONTAL_ALIGNMENT_CENTER, 112, font_size, Color("d9eaff"))
	if flash_left > 0:
		label_at(Vector2(380, 105), "NEW CONSTELLATIONS", 24, Color("ffffff"))
		for i in range(3):
			if wave >= SLOT_UNLOCK[i]:
				draw_pattern(cards[i], Rect2(400 + i * 110, 120, 65, 65), COLORS[i])
	if message_left > 0:
		label_at(Vector2(38, 103), message, 16, Color("d9eaff"))
	if lost:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.02, 0.03, 0.08, 0.8))
		label_at(Vector2(440, 300), "FORMATION LOST", 32, Color("ff9aaa"))
		label_at(Vector2(465, 344), "Tap RESTART" if touch_mode else "Press R to restart", 20, Color.WHITE)
		if touch_mode:
			draw_rect(RESTART_RECT, Color("263754"))
			draw_rect(RESTART_RECT, Color("82dfff"), false, 2)
			label_at(RESTART_RECT.position + Vector2(23, 31), "RESTART", 17, Color.WHITE)
