extends Control

func _ready() -> void:
	$Continue.pressed.connect(_begin)
	$Continue.grab_focus()

func _begin() -> void:
	get_tree().change_scene_to_file("res://scenes/arena.tscn")
