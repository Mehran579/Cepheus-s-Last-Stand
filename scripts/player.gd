extends Node2D

signal damaged

const DEFAULT_FRAMES := preload("res://art/player_frames.tres")
const OUTLINE_SHADER := preload("res://scripts/player_outline.gdshader")
var outline: ShaderMaterial
var outline_charged := false
var outline_initialized := false
var visual: AnimatedSprite2D
var sprite_scale: float = 1.0
var charge_radius := 25.0
const MAX_HP := 5
var hp := MAX_HP
var charge_left := 0.0
var invulnerable := 0.0
var hit_flash_left := 0.0
var stun := 0.0
var arena := Rect2()

func _ready() -> void:
	visual = AnimatedSprite2D.new()
	visual.scale = Vector2.ONE * sprite_scale
	outline = ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	visual.material = outline
	update_outline(false)
	visual.sprite_frames = DEFAULT_FRAMES
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(visual)
	update_visual("idle")

func update_outline(charged: bool) -> void:
	if outline == null or (outline_initialized and outline_charged == charged):
		return
	outline_initialized = true
	outline_charged = charged
	outline.set_shader_parameter("outline_pixels", (3.5 if charged else 1.5) / maxf(sprite_scale, 0.001))
	outline.set_shader_parameter("edge_color", Color("ff488e") if charged else Color("b63771"))
	outline.set_shader_parameter("hot_color", Color("fff1d5") if charged else Color("ffd4b8"))

func update_visual(state: String) -> void:
	if visual == null:
		return
	var frames := visual.sprite_frames
	var selected := state
	if not frames.has_animation(selected) or frames.get_frame_count(selected) == 0:
		selected = "idle"
	var available := frames.has_animation(selected) and frames.get_frame_count(selected) > 0
	visual.visible = available
	if available and visual.animation != StringName(selected):
		visual.play(selected)
	elif available and not visual.is_playing():
		visual.play(selected)
	queue_redraw()

func collision_radius() -> float:
	return charge_radius if charge_left > 0 else 14.0

func tick(delta: float, bounds: Rect2, touch_direction: Vector2 = Vector2.ZERO) -> void:
	arena = bounds
	invulnerable = maxf(0, invulnerable - delta)
	hit_flash_left = maxf(0, hit_flash_left - delta)
	if visual != null and outline != null:
		var blink_on := invulnerable > 0 and int(invulnerable * 16.0) % 2 == 0
		visual.modulate.a = 0.22 if blink_on and hit_flash_left <= 0 else 1.0
		outline.set_shader_parameter("hit_flash", 1.0 if hit_flash_left > 0 else 0.0)
	stun = maxf(0, stun - delta)
	charge_left = maxf(0, charge_left - delta)
	update_outline(charge_left > 0)
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var keys := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	direction = (direction + keys + touch_direction).limit_length()
	if visual != null and absf(direction.x) > 0.05:
		visual.flip_h = direction.x < 0
	if stun <= 0:
		position += direction * (400.0 if charge_left > 0 else 220.0) * delta
	var margin := Vector2.ONE * collision_radius()
	position = position.clamp(bounds.position + margin, bounds.end - margin)
	update_visual("charge" if charge_left > 0 else ("hurt" if invulnerable > 0 else ("move" if direction.length_squared() > 0.01 else "idle")))
	queue_redraw()

func heal(amount: int = 1) -> bool:
	if hp <= 0 or hp >= MAX_HP or amount <= 0:
		return false
	hp = mini(MAX_HP, hp + amount)
	queue_redraw()
	return true

func hurt(cooldown: float = 1.2) -> bool:
	# Charge grants invulnerability to all damage, including formation lasers.
	if charge_left > 0 or invulnerable > 0 or hp <= 0:
		return false
	hp -= 1
	invulnerable = cooldown
	hit_flash_left = 0.12
	stun = 0.0
	if outline != null:
		outline.set_shader_parameter("hit_flash", 1.0)
	if visual != null:
		visual.modulate.a = 1.0
	charge_left = 0
	damaged.emit()
	queue_redraw()
	return true

func _draw() -> void:
	if visual != null and visual.visible:
		return
	var c := Color("80eaff") if charge_left > 0 else Color("d9f5ff")
	if invulnerable > 0 and int(invulnerable * 12) % 2 == 0:
		c.a = 0.45
	if charge_left > 0:
		draw_circle(Vector2.ZERO, 25, Color(0.2, 0.8, 1, 0.22))
		draw_arc(Vector2.ZERO, 25, 0, TAU, 48, Color("80eaff"), 2, true)
	draw_circle(Vector2.ZERO, 13, Color("284c80"))
	draw_circle(Vector2.ZERO, 9, c)
	draw_line(Vector2(-5, 0), Vector2(5, 0), Color("183254"), 2)
