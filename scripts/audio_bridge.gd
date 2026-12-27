extends RefCounted

# Resolve the autoload at runtime so editor parsing does not depend on its registration.
static func manager() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("GameAudio") if tree != null else null

static func play_sfx(key: String, offset_db := 0.0, cooldown := 0.0) -> void:
	var audio := manager()
	if audio != null:
		audio.call("play_sfx", key, offset_db, cooldown)

static func start_laser() -> void:
	var audio := manager()
	if audio != null:
		audio.call("start_laser")

static func stop_laser() -> void:
	var audio := manager()
	if audio != null:
		audio.call("stop_laser")

static func enemy_shatter() -> void:
	var audio := manager()
	if audio != null:
		audio.call("enemy_shatter")
