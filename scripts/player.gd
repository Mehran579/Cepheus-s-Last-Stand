extends Node2D

var hp := 3
var charge_left := 0.0
var invulnerable := 0.0
var stun := 0.0
var arena := Rect2()

func tick(delta: float, bounds: Rect2) -> void:
	arena = bounds
	invulnerable = maxf(0, invulnerable - delta)
	stun = maxf(0, stun - delta)
	charge_left = maxf(0, charge_left - delta)
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var keys := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	direction = (direction + keys).limit_length()
	if stun <= 0:
		position += direction * (400.0 if charge_left > 0 else 220.0) * delta
	position = position.clamp(bounds.position + Vector2.ONE * 14, bounds.end - Vector2.ONE * 14)
	queue_redraw()

func hurt(cooldown: float = 1.2) -> bool:
	# Charge grants invulnerability to all damage, including formation lasers.
	if charge_left > 0 or invulnerable > 0 or hp <= 0:
		return false
	hp -= 1
	invulnerable = cooldown
	charge_left = 0
	queue_redraw()
	return true

func _draw() -> void:
	var c := Color("80eaff") if charge_left > 0 else Color("d9f5ff")
	if invulnerable > 0 and int(invulnerable * 12) % 2 == 0:
		c.a = 0.45
	if charge_left > 0:
		draw_circle(Vector2.ZERO, 25, Color(0.2, 0.8, 1, 0.22))
		draw_arc(Vector2.ZERO, 25, 0, TAU, 48, Color("80eaff"), 2, true)
	draw_circle(Vector2.ZERO, 13, Color("284c80"))
	draw_circle(Vector2.ZERO, 9, c)
	draw_line(Vector2(-5, 0), Vector2(5, 0), Color("183254"), 2)
