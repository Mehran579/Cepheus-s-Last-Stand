extends Node2D

enum Kind { BASIC, INFLATER, SHOOTER }
var kind := Kind.BASIC
const MAX_HP := 2
var max_hp: int = MAX_HP
var hp: float = float(MAX_HP)
var slot: int = -1
var was_at_star := false
var orbit_angle: float = 0.0
var goal := Vector2.ZERO
var timer := 1.5
var warning := 0.0
var expanded := 0.0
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

func scale_to_wave(wave: int) -> void:
	var next_max: int = MAX_HP + int((wave - 1) / 4.0)
	hp += maxi(0, next_max - max_hp)
	max_hp = next_max
	queue_redraw()

func take_damage(amount: float) -> bool:
	hurt_left = 0.16
	hp = maxf(0.0, hp - amount)
	if hp < 0.00001:
		hp = 0.0
	queue_redraw()
	return hp <= 0

func tick(delta: float, speed: float, _player_pos: Vector2) -> void:
	var movement := goal - position
	position = position.move_toward(goal, speed * delta)
	if visual != null and absf(movement.x) > 1:
		visual.flip_h = movement.x < 0
	hurt_left = maxf(0, hurt_left - delta)
	attack_left = maxf(0, attack_left - delta)
	shot_ready = false
	warning = 0
	expanded = maxf(0, expanded - delta)
	if kind != Kind.BASIC:
		timer -= delta
		warning = maxf(0, 0.65 - timer) / 0.65
		if timer <= 0:
			attack_left = 0.3
			if kind == Kind.INFLATER:
				expanded = 0.45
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
	update_visual(state)
	queue_redraw()

func _draw() -> void:
	var c := Color("ef829e")
	if kind == Kind.INFLATER:
		c = Color("ffb56b")
	elif kind == Kind.SHOOTER:
		c = Color("bd9cff")
	if warning > 0:
		draw_arc(Vector2.ZERO, 16 + warning * 15, 0, TAU, 32, c, 2)
	if expanded > 0:
		draw_circle(Vector2.ZERO, 40, Color(c, 0.35))
		draw_arc(Vector2.ZERO, 40, 0, TAU, 40, c, 2)
	if visual == null or not visual.visible:
		draw_circle(Vector2.ZERO, 13, Color("342341"))
		draw_circle(Vector2.ZERO, 9, c)
		if kind == Kind.SHOOTER:
			draw_circle(Vector2.ZERO, 3, Color("ffffff"))

	if hp < max_hp:
		draw_rect(Rect2(-13, -19, 26, 4), Color("392039"))
		draw_rect(Rect2(-13, -19, 26.0 * float(hp) / float(max_hp), 4), Color("8cf5c5"))
