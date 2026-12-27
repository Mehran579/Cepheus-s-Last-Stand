extends Control

func _ready() -> void:
	$Play.pressed.connect(_start_game)
	$Play.grab_focus()

func _start_game() -> void:
	get_tree().change_scene_to_file("res://scenes/tutorial.tscn")
