extends Node2D

const AudioBridge = preload("res://scripts/audio_bridge.gd")

const Patterns = preload("res://scripts/constellations.gd")
const LiveMarkers = preload("res://scripts/live_stroke_markers.gd")
const EnemyConstellations = preload("res://scripts/enemy_constellations.gd")
const Player = preload("res://scripts/player.gd")
const Enemy = preload("res://scripts/enemy.gd")
const SIZE := Vector2(1152, 648)
const BOUNDS := Rect2(80, 112, 1024, 448)
const COLORS := [Color("ff75aa"), Color("ffd27e"), Color("e69bc9")]
const SLOT_NAMES := ["BEAM", "BURST", "CHARGE"]
const SLOT_UNLOCK := [2, 1, 3]
const MATCH_LIMIT := 0.09
const INACTIVITY_REROLL_TIME := 20.0
const ENEMY_SCORE := [30, 60, 70]
const SCORE_VARIATION := 5
const COMBO_WINDOW := 1.0
const SCORE_COUNT_SPEED := 5.0
# Chance per defeated enemy, indexed by the player's current HP.
const HEAL_CHANCE := [0.0, 0.08, 0.05, 0.02, 0.005, 0.0]
const BEAM_TICK := 0.2
const BEAM_DAMAGE := 0.54
const ENEMY_PROGRESSION_RATE := 1.15
const BEAM_EXTEND := 0.16
const BEAM_RETRACT := 0.20
const FORMATION_RETRY_LIMIT := 20.0
const FORMATION_COOLDOWN := 0.65
const FORMATION_WARNING := 0.85
const PROJECTILE_SPEED := 85.0
const SHOOTER_SHOT := Color("4fa4b8")
const SHOOTER_GLOW := Color("92e8c0")
const SHOOTER_CORE := Color("f5ffe8")
const SHOOTER_SPARK := Color("f0b541")
const ORBIT_RADIUS := 34.0
const ORBIT_RATE := 2.4

func draw_shooter_projectile(projectile: Dictionary) -> void:
	var pos: Vector2 = projectile.pos
	var direction: Vector2 = Vector2(projectile.vel).normalized()
	var age: float = 5.5 - float(projectile.life)
	var pulse := 0.85 + 0.15 * sin(age * 16.0)
	draw_set_transform(pos, direction.angle(), Vector2.ONE)
	# Taper the spectral trail behind the projectile.
	for i in range(9):
		var t := float(i) / 9.0
		var x := -7.0 - t * 27.0
		var wobble := sin(age * 13.0 - t * 8.0) * t * 2.5
		draw_circle(Vector2(x, wobble), maxf(0.7, 5.0 * (1.0 - t)), Color(SHOOTER_SHOT, 0.48 * (1.0 - t)), true, -1, true)
	for i in range(4):
		var t := fposmod(age * 1.8 + float(i) * 0.25, 1.0)
		var y := sin(float(i) * 2.4 + age * 8.0) * (4.0 + t * 7.0)
		draw_line(Vector2(-9.0 - t * 22.0, y), Vector2(-6.0 - t * 22.0, y), Color(SHOOTER_SPARK if i % 2 == 0 else SHOOTER_GLOW, 0.7 * (1.0 - t)), 1.5, true)
	draw_circle(Vector2.ZERO, 12.0 * pulse, Color(SHOOTER_GLOW, 0.24), true, -1, true)
	draw_arc(Vector2.ZERO, 9.0, age * 5.0, age * 5.0 + 4.4, 24, SHOOTER_GLOW, 2, true)
	if projectile_art != null:
		draw_texture_rect(projectile_art, Rect2(-8, -8, 16, 16), false)
	else:
		draw_circle(Vector2.ZERO, 6.5, SHOOTER_SHOT, true, -1, true)
		draw_circle(Vector2(1.5, 0), 3.5, SHOOTER_CORE, true, -1, true)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

# Optional artwork assigned in the Arena scene Inspector.
@export_group("Arena artwork")
@export var background_art: Texture2D
@export var floor_art: Texture2D
@export var projectile_art: Texture2D
@export var player_health_art: Texture2D = preload("res://art/PLAYER HEALTH.png")
@export var card_art: Texture2D = preload("res://art/card empty.png")
@export var beam_art: Texture2D
@export var enemy_laser_art: Texture2D
@export var interface_font: Font
@export_range(0.005, 4.0, 0.005) var player_sprite_scale: float = 1.0
@export_group("Enemy sprites")
@export_range(0.1, 8.0, 0.05) var basic_sprite_scale: float = 1.0
@export_range(0.1, 8.0, 0.05) var inflater_sprite_scale: float = 1.0
@export_range(0.1, 8.0, 0.05) var shooter_sprite_scale: float = 1.0
@export_group("Arena artwork")
@export_range(14.0, 60.0, 1.0) var charged_collision_radius := 25.0

@export_group("Debug")
@export var show_player_bounds := true

var player
var enemies: Array = []
var projectiles: Array = []
var cards: Array = []
var constellation_bag: Array[int] = []
var used: Array = []
var active_slot := -1
var dealt_wave := 0
var pending_deal := false
var hand_refresh_left := -1.0
var no_pattern_time := 0.0
var wave := 1
var drawing := false
var stroke: Array = []
var live_markers: Array = []
var marker_update_left := 0.0
var stroke_overlay: Line2D
var stroke_glows: Array[Line2D] = []
var controls_overlay
var effects_overlay
var beam_overlay
var beam_age := 0.0
var card_ui
var phase := "gather"
var formation_edges: Array = []
var enemy_patterns: Array = []
var formation_index: int = 0
var pending_formation: bool = false
var fire_left := 0.0
var cooldown_left := 0.0
var warning_left := 0.0
var warning_duration := 0.0
var warning_path: Array[Vector2i] = []
var warning_path_length := 0.0
var beam_left := 0.0
var burst_left := 0.0
var aim := Vector2.RIGHT
var flash_left := 0.0
var message := ""
var message_left := 0.0
var lost := false
var score := 0
var displayed_score := 0.0
var combo_count := 0
var combo_left := 0.0
var stars: Array = []
var shooting_stars: Array[Dictionary] = []
var shooting_star_delay := 0.8
var formation: Array = []
var spawned := 0
var quota := 0
var spawn_delay := 0.0
var beam_tick_left := 0.0
var retry_left: float = -1.0
var laser_hit: bool = false

# Each finger owns one control until it is released.
const MOVE_CENTER := Vector2(145, 415)
const AIM_CENTER := Vector2(1039, 415)
const STICK_RADIUS := 110.0
const RESTART_RECT := Rect2(620, 8, 128, 48)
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
	card_ui = preload("res://scripts/card_ui.gd").new()
	card_ui.name = "CardUI"
	card_ui.game = self
	card_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	card_ui.z_index = 998
	add_child(card_ui)
	beam_overlay = preload("res://scripts/beam_overlay.gd").new()
	beam_overlay.name = "BeamOverlay"
	beam_overlay.game = self
	beam_overlay.z_index = 990
	add_child(beam_overlay)
	effects_overlay = preload("res://scripts/attack_effects.gd").new()
	effects_overlay.name = "AttackEffects"
	effects_overlay.game = self
	effects_overlay.z_index = 989
	add_child(effects_overlay)
	start_game()
	stroke_overlay = Line2D.new()
	stroke_overlay.name = "StrokeOverlay"
	stroke_overlay.z_index = 1000
	stroke_overlay.width = 3.5
	stroke_overlay.default_color = Color("fffaff")
	stroke_overlay.antialiased = true
	stroke_overlay.joint_mode = Line2D.LINE_JOINT_ROUND
	stroke_overlay.begin_cap_mode = Line2D.LINE_CAP_ROUND
	stroke_overlay.end_cap_mode = Line2D.LINE_CAP_ROUND
	stroke_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(stroke_overlay)
	for layer in [[11.0, Color("a52bff22")], [7.0, Color("df2cff55")], [5.0, Color("ff65d999")]]:
		var glow := Line2D.new()
		glow.width = layer[0]
		glow.default_color = layer[1]
		glow.antialiased = true
		glow.joint_mode = Line2D.LINE_JOINT_ROUND
		glow.begin_cap_mode = Line2D.LINE_CAP_ROUND
		glow.end_cap_mode = Line2D.LINE_CAP_ROUND
		glow.show_behind_parent = true
		stroke_overlay.add_child(glow)
		stroke_glows.append(glow)
	controls_overlay = preload("res://scripts/touch_overlay.gd").new()
	controls_overlay.name = "TouchOverlay"
	controls_overlay.game = self
	controls_overlay.z_index = 999
	add_child(controls_overlay)

func start_game() -> void:
	AudioBridge.stop_laser()
	reset_touch()
	for child in get_children():
		if child is TileMapLayer:
			continue
		if child != stroke_overlay and child != controls_overlay and child != card_ui and child != beam_overlay and child != effects_overlay:
			child.queue_free()
	if effects_overlay != null:
		effects_overlay.clear_effects()
	enemies.clear()
	projectiles.clear()
	formation.clear()
	formation_edges = []
	wave = 1
	cards.clear()
	constellation_bag.clear()
	used.clear()
	active_slot = -1
	dealt_wave = 0
	pending_deal = false
	hand_refresh_left = -1.0
	formation_index = pick_opening_formation()
	pending_formation = false
	retry_left = -1.0
	laser_hit = false
	lost = false
	score = 0
	displayed_score = 0.0
	combo_count = 0
	combo_left = 0.0
	drawing = false
	stroke.clear()
	if stroke_overlay != null:
		stroke_overlay.clear_points()
	beam_left = 0
	beam_age = 0
	burst_left = 0
	player = Player.new()
	player.sprite_scale = player_sprite_scale
	player.charge_radius = charged_collision_radius
	add_child(player)
	player.damaged.connect(_on_player_damaged)
	player.position = BOUNDS.get_center()
	spawn_wave()
	say("Draw a card's pattern anywhere in the arena. Release to cast.")

func _on_player_damaged() -> void:
	if effects_overlay != null and player != null:
		effects_overlay.player_hit(player.position)

func say(value: String) -> void:
	message = value
	message_left = 2.3

func deal() -> void:
	no_pattern_time = 0.0
	dealt_wave = wave
	pending_deal = false
	hand_refresh_left = -1.0
	var previous_hand: Array = cards.duplicate()
	cards.clear()
	used = [false, false, false]
	# Draw without replacement until the full library has been seen.
	var progress: float = clampf(float(wave - 1) / 10.0, 0, 1)
	var tier_weights: Array = [lerpf(75, 8, progress), lerpf(22, 47, progress), lerpf(3, 45, progress)]
	var tier_sizes: Array = [0, 0, 0]
	for pattern in Patterns.PATTERNS:
		var tier: int = Patterns.tier_for_level(int(pattern["level"]))
		tier_sizes[tier] += 1
	for slot in range(3):
		if constellation_bag.is_empty():
			for id in range(Patterns.PATTERNS.size()):
				constellation_bag.append(id)
		var candidates: Array[int] = []
		var weights: Array = []
		var total := 0.0
		for id in constellation_bag:
			if cards.has(id):
				continue
			var tier: int = Patterns.tier_for_level(int(Patterns.PATTERNS[id]["level"]))
			var weight: float = float(tier_weights[tier]) / maxi(1, int(tier_sizes[tier]))
			# Keep the opening approachable and favor longer drawings as play progresses.
			if wave >= 3 and Patterns.PATTERNS[id]["edges"].size() <= 2:
				weight *= 0.15
			if previous_hand.has(id):
				weight *= 0.01
			candidates.append(id)
			weights.append(weight)
			total += weight
		if candidates.is_empty():
			break
		var chosen: int = candidates[-1]
		# Try a few alternatives if two cards have very similar shapes.
		for attempt in range(5):
			var roll := randf() * total
			var index := candidates.size() - 1
			for j in range(candidates.size()):
				roll -= float(weights[j])
				if roll <= 0:
					index = j
					break
			chosen = candidates[index]
			var similar := false
			for existing in cards:
				var a: float = Patterns.score(Patterns.PATTERNS[chosen]["points"], int(existing))
				var b: float = Patterns.score(Patterns.PATTERNS[existing]["points"], chosen)
				if minf(a, b) < 0.035:
					similar = true
					break
			if not similar or candidates.size() == 1:
				break
			total -= float(weights[index])
			weights.remove_at(index)
			candidates.remove_at(index)
		cards.append(chosen)
		constellation_bag.erase(chosen)
	flash_left = 0.0
	if card_ui != null:
		card_ui.reveal()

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

func pick_opening_formation() -> int:
	var candidates: Array[int] = []
	for index in range(enemy_patterns.size()):
		var pattern: Dictionary = enemy_patterns[index]
		var count: int = pattern["stars"].size()
		if int(pattern["min_wave"]) <= 1 and count >= 4 and count <= 6:
			candidates.append(index)
	if candidates.is_empty():
		return 0
	return candidates.pick_random()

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
		e.was_at_star = false

func build_warning_path() -> void:
	warning_path.clear()
	warning_path_length = 0.0
	if formation_edges.is_empty():
		return
	var visited: Dictionary = {}
	trace_formation_from(formation_edges[0].x, visited)
	for edge in warning_path:
		warning_path_length += formation[edge.x].distance_to(formation[edge.y])

func trace_formation_from(node: int, visited: Dictionary) -> void:
	# Retrace existing edges when a constellation branches.
	for i in range(formation_edges.size()):
		if visited.has(i):
			continue
		var edge: Vector2i = formation_edges[i]
		if edge.x != node and edge.y != node:
			continue
		var next: int = edge.y if edge.x == node else edge.x
		visited[i] = true
		warning_path.append(Vector2i(node, next))
		trace_formation_from(next, visited)
		if visited.size() >= formation_edges.size():
			return
		warning_path.append(Vector2i(next, node))

func enemy_progress_wave() -> int:
	return 1 + roundi(float(wave - 1) * ENEMY_PROGRESSION_RATE)

func formation_coverage(star_points: Array) -> float:
	if star_points.is_empty():
		return 0.0
	var low := Vector2.ONE
	var high := Vector2.ZERO
	for point in star_points:
		low = low.min(Vector2(point))
		high = high.max(Vector2(point))
	var extent := high - low
	return extent.x * extent.y

func next_formation(available_enemies: int) -> bool:
	# Prefer the highest unlocked level that can be formed. Within that
	# level, continue from the current position in the library.
	var best_index: int = -1
	var best_level: int = 0
	var best_coverage := -INF
	# Prefer a formation that the current group can fill immediately.
	var capacity := mini(available_enemies, enemies.size()) if enemies.size() >= 3 else available_enemies
	for step in range(1, enemy_patterns.size()):
		var index: int = (formation_index + step) % enemy_patterns.size()
		var pattern: Dictionary = enemy_patterns[index]
		var level: int = pattern["level"]
		if int(pattern["min_wave"]) > enemy_progress_wave() or pattern["stars"].size() > capacity:
			continue
		var coverage := formation_coverage(pattern["stars"]) + randf_range(0.0, 0.2)
		if level > best_level or (level == best_level and coverage > best_coverage):
			best_index = index
			best_level = level
			best_coverage = coverage
	# Reuse the current formation if it is the only one the survivors can fill.
	if best_index < 0:
		var current: Dictionary = enemy_patterns[formation_index]
		if int(current["min_wave"]) <= enemy_progress_wave() and current["stars"].size() <= available_enemies:
			best_index = formation_index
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
	spawn_delay = 0
	phase = "gather"
	warning_left = 0
	fire_left = 0
	cooldown_left = FORMATION_COOLDOWN
	if cards.is_empty():
		deal()
	elif wave <= 3 and wave > dealt_wave:
		pending_deal = true
		if active_slot < 0 and hand_refresh_left < 0:
			deal()
	say("Wave %d" % wave)

func spawn_enemy() -> void:
	var e = Enemy.new()
	if wave >= 2 and spawned % 3 == 1:
		e.kind = Enemy.Kind.INFLATER
	if wave >= 3 and spawned % 6 == 5:
		e.kind = Enemy.Kind.SHOOTER
		e.timer = randf_range(3.5, 5.0)
	match e.kind:
		Enemy.Kind.BASIC: e.sprite_scale = basic_sprite_scale
		Enemy.Kind.INFLATER: e.sprite_scale = inflater_sprite_scale
		Enemy.Kind.SHOOTER: e.sprite_scale = shooter_sprite_scale
	e.orbit_angle = randf_range(0, TAU)
	# Convert the current viewport to world coordinates, including camera offset.
	var visible_world: Rect2 = get_canvas_transform().affine_inverse() * get_viewport_rect()
	var margin: float = maxf(32.0, e.sprite_scale * 8.0 + 16.0)
	var landing := Vector2(randf_range(BOUNDS.position.x + 35, BOUNDS.end.x - 35), randf_range(BOUNDS.position.y + 35, BOUNDS.end.y - 35))
	var start := landing
	match randi_range(0, 3):
		0:
			landing.x = BOUNDS.position.x + 25
			start = Vector2(visible_world.position.x - margin, landing.y)
		1:
			landing.x = BOUNDS.end.x - 25
			start = Vector2(visible_world.end.x + margin, landing.y)
		2:
			landing.y = BOUNDS.position.y + 25
			start = Vector2(landing.x, visible_world.position.y - margin)
		3:
			landing.y = BOUNDS.end.y - 25
			start = Vector2(landing.x, visible_world.end.y + margin)
	e.start_entry(start, landing)
	add_child(e)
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
				if RESTART_RECT.has_point(event.position):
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
				elif BOUNDS.has_point(point) and draw_finger == -1 and active_slot < 0 and hand_refresh_left < 0:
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
	var world_point: Vector2 = get_canvas_transform().affine_inverse() * event.position if event is InputEventMouse else Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if BOUNDS.has_point(world_point) and active_slot < 0 and hand_refresh_left < 0:
				drawing = true
				stroke = [world_point]
		elif drawing:
			stroke.append(world_point)
			drawing = false
			cast_stroke()
			stroke.clear()
	elif event is InputEventMouseMotion and drawing:
		if Vector2(stroke[-1]).distance_to(world_point) >= 4:
			stroke.append(world_point)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset_touch()
		drawing = false
		stroke.clear()

func _process(delta: float) -> void:
	update_shooting_stars(delta)
	if stroke_overlay == null:
		return
	marker_update_left -= delta
	if drawing and marker_update_left <= 0:
		var available: Array = []
		for i in range(cards.size()):
			if not used[i] and dealt_wave >= SLOT_UNLOCK[i]:
				available.append(cards[i])
		live_markers = LiveMarkers.markers(stroke, available)
		marker_update_left = 0.12
	elif not drawing and not live_markers.is_empty():
		live_markers.clear()
	if drawing and stroke.size() > 1:
		var points := PackedVector2Array(stroke)
		stroke_overlay.points = points
		for glow in stroke_glows:
			glow.points = points
	else:
		stroke_overlay.clear_points()
		for glow in stroke_glows:
			glow.clear_points()

func update_shooting_stars(delta: float) -> void:
	var had_stars := not shooting_stars.is_empty()
	shooting_star_delay -= delta
	if shooting_star_delay <= 0:
		shooting_star_delay = randf_range(1.8, 4.0)
		if shooting_stars.size() < 4:
			shooting_stars.append({
				"start": Vector2(randf_range(180, 1180), randf_range(-30, 480)),
				"direction": Vector2(-1, randf_range(0.35, 0.65)).normalized(),
				"speed": randf_range(350, 500),
				"life": randf_range(0.7, 1.1),
				"age": 0.0
			})
	for i in range(shooting_stars.size() - 1, -1, -1):
		shooting_stars[i].age += delta
		if shooting_stars[i].age >= shooting_stars[i].life:
			shooting_stars.remove_at(i)
	if had_stars or not shooting_stars.is_empty():
		queue_redraw()

func draw_shooting_stars() -> void:
	for star in shooting_stars:
		var age: float = star.age
		var fade := sin(PI * clampf(age / float(star.life), 0, 1))
		var direction: Vector2 = star.direction
		var head: Vector2 = Vector2(star.start) + direction * float(star.speed) * age
		for i in range(10):
			var t := float(i) / 10.0
			var a := head - direction * (t * 115)
			var b := head - direction * ((t + 0.1) * 115)
			draw_line(a, b, Color(0.72, 0.48, 1.0, fade * (1 - t) * 0.65), 4 * (1 - t) + 1, true)
		draw_circle(head, 9, Color(0.72, 0.48, 1.0, 0.16 * fade), true, -1, true)
		draw_circle(head, 3, Color(1, 0.94, 1, fade), true, -1, true)

func cast_stroke() -> void:
	if active_slot >= 0 or hand_refresh_left >= 0:
		return
	if stroke.size() < 3 or Patterns.path_length(stroke) < 35:
		return
	var best := INF
	var slot := -1
	for i in range(3):
		if used[i] or dealt_wave < SLOT_UNLOCK[i]:
			continue
		var score: float = Patterns.score(stroke, cards[i])
		if score < best:
			best = score
			slot = i
	if slot < 0 or best > MATCH_LIMIT:
		return
	active_slot = slot
	no_pattern_time = 0.0
	if effects_overlay != null:
		effects_overlay.stroke_cast(stroke)
	aim = touch_aim if touch_mode else player.global_position.direction_to(get_global_mouse_position())
	if aim == Vector2.ZERO:
		aim = Vector2.RIGHT
	match slot:
		0:
			beam_left = float(Enemy.MAX_HP) + BEAM_TICK + 0.25
			AudioBridge.start_laser()
			beam_age = 0.0
			beam_tick_left = BEAM_TICK
		1:
			burst_left = 0.35
			effects_overlay.burst(player.position)
			for e in enemies.duplicate():
				if e.position.distance_to(player.position) < 125:
					damage_enemy(e, e.max_hp)
		2:
			player.charge_left = 2.2
			AudioBridge.play_sfx("whoosh", -2.0)
	if card_ui != null:
		card_ui.queue_redraw()

func finish_attack() -> void:
	no_pattern_time = 0.0
	var slot := active_slot
	active_slot = -1
	used[slot] = true
	if card_ui != null:
		card_ui.drop_card(slot)
	var all_used := true
	for i in range(3):
		if dealt_wave >= SLOT_UNLOCK[i] and not used[i]:
			all_used = false
	if all_used or pending_deal:
		hand_refresh_left = 0.45

func damage_enemy(e, amount: float) -> void:
	if enemies.has(e) and e.take_damage(amount):
		remove_enemy(e)

func remove_enemy(e) -> void:
	if not enemies.has(e):
		return
	combo_count = combo_count + 1 if combo_left > 0 else 1
	combo_left = COMBO_WINDOW
	var base_points: int = ENEMY_SCORE[int(e.kind)]
	score += (base_points + randi_range(-SCORE_VARIATION, SCORE_VARIATION)) * combo_count
	if player != null and player.hp > 0 and player.hp < Player.MAX_HP:
		if randf() < HEAL_CHANCE[player.hp] and player.heal():
			if effects_overlay != null:
				effects_overlay.player_heal(player.position)
	if effects_overlay != null:
		effects_overlay.enemy_death(e.position, int(e.kind))
	var was_in_formation: bool = e.slot >= 0
	enemies.erase(e)
	e.queue_free()
	if was_in_formation:
		if retry_left < 0 and not pending_formation:
			retry_left = FORMATION_RETRY_LIMIT
		phase = "gather"
		warning_left = 0
		fire_left = 0
		cooldown_left = FORMATION_COOLDOWN

func _physics_process(delta: float) -> void:
	if player == null or lost:
		return
	combo_left = maxf(0.0, combo_left - delta)
	if combo_left <= 0:
		combo_count = 0
	if displayed_score < score:
		displayed_score = lerpf(displayed_score, float(score), 1.0 - exp(-SCORE_COUNT_SPEED * delta))
		if float(score) - displayed_score < 0.15:
			displayed_score = float(score)
	player.tick(delta, BOUNDS, move_stick)
	if hand_refresh_left >= 0:
		hand_refresh_left -= delta
		if hand_refresh_left <= 0:
			deal()
	elif active_slot < 0:
		no_pattern_time += delta
		if no_pattern_time >= INACTIVITY_REROLL_TIME:
			# Cancel any unfinished stroke before replacing its cards.
			drawing = false
			draw_finger = -1
			stroke.clear()
			live_markers.clear()
			hand_refresh_left = 0.45
	# Consume the card only once its attack has finished.
	if active_slot >= 0:
		var finished := false
		match active_slot:
			0: finished = beam_left <= 0
			1: finished = burst_left <= 0
			2: finished = player.charge_left <= 0
		if finished:
			finish_attack()
	flash_left = maxf(0, flash_left - delta)
	message_left = maxf(0, message_left - delta)
	burst_left = maxf(0, burst_left - delta)
	if beam_left > 0:
		beam_age += delta
		beam_left = maxf(0, beam_left - delta)
		if beam_left <= 0:
			AudioBridge.stop_laser()
	beam_tick_left = maxf(0, beam_tick_left - delta)
	if beam_left > 0:
		aim = touch_aim if touch_mode else player.position.direction_to(get_global_mouse_position())
		if aim == Vector2.ZERO:
			aim = Vector2.RIGHT
		if beam_tick_left <= 0 and beam_age >= BEAM_EXTEND:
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
			spawn_delay = randf_range(lerpf(3.5, 2.0, pace), lerpf(5.0, 3.5, pace)) / ENEMY_PROGRESSION_RATE
	# Once spawning ends, survivors must be able to fill the next formation.
	# Three or more survivors can still be short of a larger constellation.
	if spawned >= quota and enemies.size() < formation.size():
		phase = "gather"
		warning_left = 0
		fire_left = 0
		cooldown_left = FORMATION_COOLDOWN
		if next_formation(enemies.size()):
			say("Next formation: " + str(enemy_patterns[formation_index]["name"]))
		else:
			# Keep the survivors. New spawns in the next wave join them.
			wave += 1
			spawn_wave()
		return
	if retry_left >= 0:
		retry_left -= delta
		if retry_left <= 0:
			phase = "gather"
			fire_left = 0
			warning_left = 0
			cooldown_left = FORMATION_COOLDOWN
			next_formation(enemies.size() + quota - spawned)
	assign_stars(delta)
	var ready_count := 0
	for i in range(enemies.size()):
		var e = enemies[i]
		var was_entering: bool = e.entering
		var was_warning: bool = e.warning > 0
		e.tick(delta, minf(72.0 + float(enemy_progress_wave() - 1) * 3.0, 150.0), player.position)
		if e.entering:
			continue
		if was_entering:
			effects_overlay.enemy_landing(e.position)
		if e.kind == Enemy.Kind.INFLATER and not was_warning and e.warning > 0:
			AudioBridge.play_sfx("inflate", -6.0, 0.15)
		var at_star: bool = e.slot >= 0 and e.position.distance_to(formation[e.slot]) < 7
		if at_star:
			ready_count += 1
			if not e.was_at_star and effects_overlay != null:
				effects_overlay.star_arrival(formation[e.slot])
		e.was_at_star = at_star
		if e.shot_ready:
			effects_overlay.shooter_zap(e.position)
			var dir: Vector2 = e.position.direction_to(player.position)
			if dir == Vector2.ZERO:
				dir = Vector2.RIGHT
			projectiles.append({"pos": e.position, "vel": dir * PROJECTILE_SPEED, "life": 5.5})
		if e.expanded > 0 and e.position.distance_to(player.position) < Enemy.SPLASH_RADIUS:
			player.hurt()
		if player.charge_left > 0 and e.position.distance_to(player.position) < player.collision_radius() + 12.0:
			effects_overlay.impact(e.position)
			damage_enemy(e, e.max_hp)
			ready_count = 0
			break
		if e.position.distance_to(player.position) < 22:
			player.hurt()
	cooldown_left = maxf(0, cooldown_left - delta)
	if phase == "gather" and not pending_formation and cooldown_left <= 0 and ready_count == formation.size():
		phase = "warning"
		warning_left = maxf(0.55, FORMATION_WARNING - float(wave - 1) * 0.015)
		warning_duration = warning_left
		build_warning_path()
	elif phase == "warning":
		warning_left -= delta
		if warning_left <= 0:
			phase = "fire"
			AudioBridge.play_sfx("enemy_laser", -5.0)
			fire_left = 2.5
			laser_hit = false
	elif phase == "fire":
		fire_left -= delta
		if not laser_hit and touches_laser(player.position):
			laser_hit = player.hurt()
		if fire_left <= 0:
			phase = "gather"
			var advanced: bool = next_formation(enemies.size() + quota - spawned)
			cooldown_left = FORMATION_COOLDOWN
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
		AudioBridge.stop_laser()
		lost = true
		reset_touch()
		drawing = false
		stroke.clear()
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")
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
				if e.slot >= 0 or e.entering:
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
		if e.slot >= 0 or e.entering:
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
	var distance: float = BOUNDS.size.length()
	if aim.x > 0.0001:
		distance = minf(distance, (BOUNDS.end.x - player.position.x) / aim.x)
	elif aim.x < -0.0001:
		distance = minf(distance, (BOUNDS.position.x - player.position.x) / aim.x)
	if aim.y > 0.0001:
		distance = minf(distance, (BOUNDS.end.y - player.position.y) / aim.y)
	elif aim.y < -0.0001:
		distance = minf(distance, (BOUNDS.position.y - player.position.y) / aim.y)
	distance = maxf(0, distance)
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

func _draw() -> void:
	draw_rect(Rect2(-32, -16, 1216, 680), Color("0b1023"))
	if background_art != null:
		draw_texture_rect(background_art, Rect2(0, 0, 1184, 648), false)
	else:
		for p in stars:
			draw_circle(p, 1.3, Color("435575"))
	draw_shooting_stars()
	if floor_art != null:
		draw_texture_rect(floor_art, BOUNDS, false)
	elif background_art == null:
		draw_rect(BOUNDS, Color("141c35"), true)
	for x in range(48, 1128, 48):
		draw_line(Vector2(x, 73), Vector2(x, BOUNDS.end.y - 1), Color(0.3, 0.4, 0.6, 0.10))
	for y in range(96, int(BOUNDS.end.y), 48):
		draw_line(Vector2(25, y), Vector2(1127, y), Color(0.3, 0.4, 0.6, 0.10))
	for p in projectiles:
		draw_shooter_projectile(p)
