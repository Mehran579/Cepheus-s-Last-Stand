extends Node

@export_range(-60.0, 0.0, 0.5) var music_volume_db := -18.0
@export_range(-60.0, 0.0, 0.5) var sfx_volume_db := -8.0

const MUSIC_PATH := "res://music/bg music.mp3"
const SOUNDS := {
	"cast": "res://music/new chime.mp3",
	"enemy_laser": "res://music/another lsaer beam (for eneemies this time).mp3",
	"arrival": "res://music/chime when enemy in position.mp3",
	"landing": "res://music/enemy comes insdie the arena (soft imapct).mp3",
	"inflate": "res://music/for swelling i guesssssssss.mp3",
	"laser": "res://music/laser beam (it stays a long).mp3",
	"hurt": "res://music/player takes damage.mp3",
	"whoosh": "res://music/rising whoosh.mp3",
	"shatter_1": "res://music/shatter 1.mp3",
	"shatter_2": "res://music/shatter 2 really weak.mp3",
	"shatter_3": "res://music/shatter 3.mp3",
	"zap": "res://music/zap (can use when the shooter shoots.mp3",
}

var music: AudioStreamPlayer
var laser: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
var streams: Dictionary = {}
var last_played: Dictionary = {}
var next_voice := 0
var audio_enabled := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	audio_enabled = DisplayServer.get_name() != "headless"
	music = AudioStreamPlayer.new()
	add_child(music)
	var background: AudioStream = load(MUSIC_PATH)
	if background is AudioStreamMP3:
		background = background.duplicate()
		background.loop = true
	music.stream = background
	music.volume_db = music_volume_db
	if audio_enabled:
		music.play()
	laser = AudioStreamPlayer.new()
	add_child(laser)
	for i in range(12):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	for key in SOUNDS:
		streams[key] = load(SOUNDS[key])

func play_sfx(key: String, offset_db := 0.0, cooldown := 0.0) -> void:
	if not audio_enabled or not streams.has(key) or voices.is_empty():
		return
	var now := Time.get_ticks_msec()
	if last_played.has(key) and float(now - int(last_played[key])) < cooldown * 1000.0:
		return
	last_played[key] = now
	var voice := voices[next_voice]
	next_voice = (next_voice + 1) % voices.size()
	voice.stop()
	voice.stream = streams[key]
	voice.volume_db = sfx_volume_db + offset_db
	voice.play()

func start_laser() -> void:
	if not audio_enabled or laser == null:
		return
	laser.stream = streams.get("laser")
	laser.volume_db = sfx_volume_db - 3.0
	laser.play()

func stop_laser() -> void:
	if laser != null:
		laser.stop()

func enemy_shatter() -> void:
	play_sfx(["shatter_1", "shatter_2", "shatter_3"].pick_random(), -5.0, 0.08)

func _exit_tree() -> void:
	if music != null:
		music.stop()
		music.stream = null
	if laser != null:
		laser.stop()
		laser.stream = null
	for voice in voices:
		voice.stop()
		voice.stream = null
