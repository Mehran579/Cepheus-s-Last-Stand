extends Node2D

var game

func _process(_delta: float) -> void:
	visible = game != null and game.touch_mode and not game.lost
	if visible:
		queue_redraw()

func _draw() -> void:
	if game == null or not game.touch_mode:
		return
	draw_stick(game.MOVE_CENTER, game.move_stick, "MOVE", Color("82dfff"))
	draw_stick(game.AIM_CENTER, game.aim_stick, "AIM", Color("cfabff"))

func draw_stick(center: Vector2, value: Vector2, caption: String, color: Color) -> void:
	var radius: float = game.STICK_RADIUS
	draw_circle(center, radius, Color(0.06, 0.1, 0.2, 0.38), true, -1.0, true)
	draw_arc(center, radius, 0, TAU, 64, Color(color, 0.65), 2, true)
	draw_circle(center + value * radius, 20, Color(color, 0.75), true, -1.0, true)
	draw_string(game.game_font(), center + Vector2(-45, radius + 19), caption, HORIZONTAL_ALIGNMENT_CENTER, 90, 14, Color(color, 0.85))
