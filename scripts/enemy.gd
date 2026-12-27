extends Node2D

enum Kind { BASIC, INFLATER, SHOOTER }
var kind := Kind.BASIC
const MAX_HP := 2
const SPLASH_RADIUS := 46.0
const SPLASH_DURATION := 0.5
const INFLATION_SCALE := 2.0
const DEFLATE_DURATION := 0.18
const GHOST_GLOW := Color("a99aff")
const GHOST_CORE := Color("eff5ff")
var max_hp: int = MAX_HP
var hp: float = float(MAX_HP)
var slot: int = -1
var was_at_star := false
var orbit_angle: float = 0.0
var goal := Vector2.ZERO
var timer := 1.5
var warning := 0.0
var expanded := 0.0
var deflate_left := 0.0
var shot_ready := false

const FRAME_SETS := [
	preload("res://art/basic_frames.tres"),
	preload("res://art/inflater_frames.tres"),
	preload("res://art/shooter_frames.tres"),
]
var visual: AnimatedSprite2D
var sprite_scale: float = 1.0
var visual_kind := -1
var hurt_left := 0.0
var attack_left := 0.0
var entering := false
var entry_start := Vector2.ZERO
var entry_landing := Vector2.ZERO
var entry_age := 0.0
var entry_duration := 1.0
var entry_height := 70.0

func start_entry(start: Vector2, landing: Vector2) -> void:
	entering = true
	entry_start = start
	entry_landing = landing
	entry_age = 0.0
	entry_duration = clampf(start.distance_to(landing) / 210.0, 0.75, 1.3)
	position = start

func _ready() -> void:
	visual = AnimatedSprite2D.new()
	visual.scale = Vector2.ONE * sprite_scale
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(visual)
	update_visual("idle")

func update_visual(state: String) -> void:
	if visual == null:
		return
	if visual_kind != int(kind):
		visual_kind = int(kind)
		visual.sprite_frames = FRAME_SETS[visual_kind]
	var frames := visual.sprite_frames
	var selected := state
	if not frames.has_animation(selected) or frames.get_frame_count(selected) == 0:
		selected = "idle"
	var available := frames.has_animation(selected) and frames.get_frame_count(selected) > 0
	visual.visible = available
	if available and (visual.animation != StringName(selected) or not visual.is_playing()):
		visual.play(selected)
	queue_redraw()

func take_damage(amount: float) -> bool:
	hurt_left = 0.16
	hp = maxf(0.0, hp - amount)
	if hp < 0.00001:
		hp = 0.0
	queue_redraw()
	return hp <= 0

func tick(delta: float, speed: float, _player_pos: Vector2) -> void:
	if entering:
		entry_age += delta
		var t := clampf(entry_age / entry_duration, 0, 1)
		position = entry_start.lerp(entry_landing, smoothstep(0.0, 1.0, t))
		if visual != null:
			visual.position.y = -sin(PI * t) * entry_height
			visual.flip_h = entry_landing.x < entry_start.x
		if t >= 1:
			entering = false
			if visual != null:
				visual.position = Vector2.ZERO
		update_visual("move")
		return
	var movement := goal - position
	position = position.move_toward(goal, speed * delta)
	if visual != null and absf(movement.x) > 1:
		visual.flip_h = movement.x < 0
	hurt_left = maxf(0, hurt_left - delta)
	attack_left = maxf(0, attack_left - delta)
	shot_ready = false
	warning = 0
	var was_expanded := expanded > 0
	expanded = maxf(0, expanded - delta)
	deflate_left = maxf(0, deflate_left - delta)
	if was_expanded and expanded <= 0:
		deflate_left = DEFLATE_DURATION
	if kind != Kind.BASIC:
		timer -= delta
		warning = maxf(0, 0.65 - timer) / 0.65
		if timer <= 0:
			attack_left = 0.3
			if kind == Kind.INFLATER:
				expanded = SPLASH_DURATION
			else:
				shot_ready = true
			timer = randf_range(5.5, 8.0) if kind == Kind.SHOOTER else randf_range(1.8, 3.1)
	var state := "idle"
	if movement.length() > 7:
		state = "move"
	if warning > 0:
		state = "warning"
	if attack_left > 0:
		state = "attack"
	if hurt_left > 0:
		state = "hurt"
	if visual != null and kind == Kind.INFLATER:
		var swell := 0.0
		if expanded > 0:
			swell = 1.0
		elif deflate_left > 0:
			swell = deflate_left / DEFLATE_DURATION
		elif warning > 0:
			swell = smoothstep(0.0, 1.0, warning)
		visual.scale = Vector2.ONE * sprite_scale * lerpf(1.0, INFLATION_SCALE, swell)
	update_visual(state)
	queue_redraw()

func _draw() -> void:
	if entering:
		var height := sin(PI * clampf(entry_age / entry_duration, 0, 1))
		draw_set_transform(Vector2.ZERO, 0, Vector2(1.0 - height * 0.25, 0.35))
		draw_circle(Vector2.ZERO, 13, Color(0.035, 0.025, 0.09, 0.48 - height * 0.18), true, -1, true)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var c := Color("ef829e")
	if kind == Kind.INFLATER:
		c = Color("ffb56b")
	elif kind == Kind.SHOOTER:
		c = Color("bd9cff")
	if kind == Kind.INFLATER and warning > 0:
		draw_ghost_warning()
	elif warning > 0:
		draw_arc(Vector2.ZERO, 16 + warning * 15, 0, TAU, 32, c, 2)
	if kind == Kind.INFLATER and expanded > 0:
		draw_ghost_splash()
	if visual == null or not visual.visible:
		draw_circle(Vector2.ZERO, 13, Color("342341"))
		draw_circle(Vector2.ZERO, 9, c)
		if kind == Kind.SHOOTER:
			draw_circle(Vector2.ZERO, 3, Color("ffffff"))

	if hp < max_hp:
		draw_rect(Rect2(-13, -19, 26, 4), Color("392039"))
		draw_rect(Rect2(-13, -19, 26.0 * float(hp) / float(max_hp), 4), Color("8cf5c5"))

func draw_ghost_warning() -> void:
	var pulse := 0.5 + 0.5 * sin(warning * 24.0)
	draw_circle(Vector2.ZERO, SPLASH_RADIUS, Color(GHOST_GLOW, 0.09 + warning * 0.10), true, -1, true)
	draw_arc(Vector2.ZERO, SPLASH_RADIUS, 0, TAU, 64, Color(GHOST_GLOW, 0.55 + pulse * 0.3), 2, true)
	draw_arc(Vector2.ZERO, lerpf(15, SPLASH_RADIUS, warning), 0, TAU, 48, Color(GHOST_CORE, 0.7), 2, true)
	for i in range(8):
		var angle := TAU * float(i) / 8.0
		var direction := Vector2.RIGHT.rotated(angle)
		draw_line(direction * (SPLASH_RADIUS - 5), direction * (SPLASH_RADIUS + 2), GHOST_CORE, 2, true)

func draw_ghost_splash() -> void:
	var t := clampf(1.0 - expanded / SPLASH_DURATION, 0, 1)
	var fade := minf(1.0, (1.0 - t) / 0.3)
	var radius := maxf(2.0, SPLASH_RADIUS * (1.0 - pow(1.0 - t, 5)))
	draw_circle(Vector2.ZERO, radius, Color(GHOST_GLOW, 0.30 * fade), true, -1, true)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 72, Color(GHOST_CORE, fade), 4, true)
	draw_arc(Vector2.ZERO, maxf(1, radius * 0.78), 0, TAU, 56, Color(GHOST_GLOW, fade), 2, true)
	for i in range(12):
		var angle := TAU * float(i) / 12.0 + t * 0.35
		var direction := Vector2.RIGHT.rotated(angle)
		var pos := direction * (radius + t * (8 + (i % 3) * 5))
		draw_line(pos - direction * (5 * fade + 1), pos, Color(GHOST_CORE, fade), 2, true)
		draw_circle(pos, 2.5 * fade + 0.5, Color(GHOST_GLOW, fade), true, -1, true)
