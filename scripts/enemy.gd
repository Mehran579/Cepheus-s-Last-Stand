extends Node2D

enum Kind { BASIC, INFLATER, SHOOTER }
var kind := Kind.BASIC
const MAX_HP := 2
var max_hp: int = MAX_HP
var hp: int = MAX_HP
var slot: int = -1
var orbit_angle: float = 0.0
var goal := Vector2.ZERO
var timer := 1.5
var warning := 0.0
var expanded := 0.0
var shot_ready := false

func scale_to_wave(wave: int) -> void:
	var next_max: int = MAX_HP + int((wave - 1) / 4.0)
	hp += maxi(0, next_max - max_hp)
	max_hp = next_max
	queue_redraw()

func take_damage(amount: int) -> bool:
	hp = maxi(0, hp - amount)
	queue_redraw()
	return hp <= 0

func tick(delta: float, speed: float, _player_pos: Vector2) -> void:
	position = position.move_toward(goal, speed * delta)
	shot_ready = false
	warning = 0
	expanded = maxf(0, expanded - delta)
	if kind != Kind.BASIC:
		timer -= delta
		warning = maxf(0, 0.65 - timer) / 0.65
		if timer <= 0:
			if kind == Kind.INFLATER:
				expanded = 0.45
			else:
				shot_ready = true
			timer = randf_range(1.8, 3.1)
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
	draw_circle(Vector2.ZERO, 13, Color("342341"))
	draw_circle(Vector2.ZERO, 9, c)
	if kind == Kind.SHOOTER:
		draw_circle(Vector2.ZERO, 3, Color("ffffff"))

	if hp < max_hp:
		draw_rect(Rect2(-13, -19, 26, 4), Color("392039"))
		draw_rect(Rect2(-13, -19, 26.0 * float(hp) / float(max_hp), 4), Color("8cf5c5"))
