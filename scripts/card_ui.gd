extends Node2D

const Patterns = preload("res://scripts/constellations.gd")
const REVEAL_SIZE := Vector2(300, 400)
const HUD_SIZE := Vector2(68, 90.667)
const HOLD := 1.15
const FADE_IN := 0.30
const SHRINK := 0.55
const DROP_TIME := 0.45

var game
var revealing := false
var elapsed := 0.0
var reveal_slots: Array[int] = []
var drops: Dictionary = {}

func visible_slots() -> Array[int]:
	var slots: Array[int] = []
	if game == null or game.cards.size() != 3 or game.used.size() != 3:
		return slots
	for i in range(3):
		if game.dealt_wave >= game.SLOT_UNLOCK[i]:
			slots.append(i)
	return slots

func reveal() -> void:
	drops.clear()
	reveal_slots = visible_slots()
	if reveal_slots.is_empty():
		return
	elapsed = 0.0
	revealing = true
	get_tree().paused = true
	queue_redraw()

func drop_card(slot: int) -> void:
	drops[slot] = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	# Keep the HUD aligned to the viewport as the camera moves or shakes.
	queue_redraw()
	if not drops.is_empty():
		for slot in drops.keys():
			drops[slot] = float(drops[slot]) + delta
			if float(drops[slot]) >= DROP_TIME:
				drops.erase(slot)
		queue_redraw()
	if revealing:
		elapsed += delta
		if elapsed >= HOLD + SHRINK:
			revealing = false
			get_tree().paused = false
		queue_redraw()

func hud_rect(index: int) -> Rect2:
	# Keep unlocked cards together at the bottom right.
	return Rect2(Vector2(1076 - (2 - index) * 74, 553), HUD_SIZE)

func _draw() -> void:
	if game == null:
		return
	draw_set_transform_matrix(get_canvas_transform().affine_inverse())
	draw_hud()
	if game.lost:
		draw_rect(Rect2(Vector2.ZERO, game.SIZE), Color(0.02, 0.03, 0.08, 0.8))
		hud_text(Vector2(440, 300), "FORMATION LOST", 32, Color("ff9aaa"))
		hud_text(Vector2(465, 344), "Tap RESTART" if game.touch_mode else "Press R to restart", 20, Color.WHITE)
		if game.touch_mode:
			draw_restart()
		return
	var slots: Array[int] = reveal_slots if revealing else visible_slots()
	var shown: Array[int] = []
	for slot in slots:
		if not game.used[slot] or drops.has(slot):
			shown.append(slot)
	var reveal_opacity := 1.0
	if revealing:
		reveal_opacity = smoothstep(0.0, FADE_IN, elapsed)
		draw_rect(Rect2(Vector2.ZERO, game.SIZE), Color(0.015, 0.025, 0.07, 0.68 * reveal_opacity))
	var progress := 0.0
	if revealing:
		progress = clampf((elapsed - HOLD) / SHRINK, 0.0, 1.0)
		progress = smoothstep(0.0, 1.0, progress)
	# HUD positions use the unlocked slots, so spent cards leave their own space.
	for slot in shown:
		var order: int = slots.find(slot)
		var target := hud_rect(3 - slots.size() + order)
		var rect := target
		if revealing:
			var center := Vector2(game.SIZE.x / 2.0 + (float(order) - float(slots.size() - 1) / 2.0) * 320.0, game.SIZE.y / 2.0)
			var start := Rect2(center - REVEAL_SIZE / 2.0, REVEAL_SIZE)
			rect = Rect2(start.position.lerp(target.position, progress), start.size.lerp(target.size, progress))
		var opacity := reveal_opacity
		if drops.has(slot):
			var fall := clampf(float(drops[slot]) / DROP_TIME, 0.0, 1.0)
			rect.position.y += 110.0 * fall * fall
			opacity = 1.0 - fall
		draw_card(slot, rect, opacity)

func hud_text(pos: Vector2, text: String, size: int, color: Color) -> void:
	var font: Font = game.game_font()
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color("17132e"))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func draw_restart() -> void:
	draw_rect(game.RESTART_RECT, Color("263754"))
	draw_rect(game.RESTART_RECT, Color("82dfff"), false, 2)
	hud_text(game.RESTART_RECT.position + Vector2(23, 31), "RESTART", 17, Color.WHITE)

func draw_hud() -> void:
	hud_text(Vector2(24, 39), "CEPHEUS  /  LAST STAND", 22, Color("d9eaff"))
	var hp: int = game.player.hp if game.player != null else 3
	hud_text(Vector2(340, 39), "WAVE %d   HP %d   LEFT %d" % [game.wave, hp, game.quota - game.spawned + game.enemies.size()], 20, Color("d9eaff"))
	if game.touch_mode:
		draw_restart()
	else:
		hud_text(Vector2(755, 38), "WASD move  /  Hold LMB draw  /  R restart", 15, Color("b9cbed"))
	if game.message_left > 0:
		hud_text(Vector2(38, 103), game.message, 16, Color("d9eaff"))

func draw_card(slot: int, rect: Rect2, opacity: float) -> void:
	if game.card_art != null:
		draw_texture_rect(game.card_art, rect, false, Color(1, 1, 1, opacity))
	else:
		draw_rect(rect, Color(0.10, 0.09, 0.26, opacity))
		draw_rect(rect, Color(Color("ffd27e"), opacity), false, 2)
	var id: int = game.cards[slot]
	var color: Color = game.COLORS[slot]
	color.a = opacity
	var font: Font = game.game_font()
	var name_size := maxi(8, int(rect.size.x * 0.10))
	# Keep constellation geometry square so reference angles stay intact.
	var side := minf(rect.size.x * 0.60, rect.size.y * 0.32)
	var center := rect.position + rect.size * Vector2(0.5, 0.46)
	var box := Rect2(center - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	var points := PackedVector2Array()
	for point in Patterns.PATTERNS[id]["points"]:
		points.append(box.position + Vector2(point) * box.size)
	if points.size() > 1:
		draw_polyline(points, color, maxf(1.0, rect.size.x * 0.012), true)
	for point in points:
		draw_circle(point, maxf(1.4, rect.size.x * 0.017), color)
	var card_name: String = Patterns.PATTERNS[id]["name"]
	if card_name.length() > 14:
		name_size = maxi(7, int(name_size * 0.85))
	draw_string(font, rect.position + Vector2(rect.size.x * 0.12, rect.size.y * 0.735), card_name, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x * 0.76, name_size, Color(1.0, 0.94, 0.82, opacity))
