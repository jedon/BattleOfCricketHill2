extends Node
## Lightweight sound pool adapted from Kenney Starter Kit FPS / KidsCanCode.

var num_players: int = 12
var bus: String = "Master"

var available: Array = []
var queue: Array = []


func _ready() -> void:
	for i in num_players:
		var p := AudioStreamPlayer.new()
		add_child(p)
		available.append(p)
		p.volume_db = -8.0
		p.finished.connect(_on_stream_finished.bind(p))
		p.bus = bus


func _on_stream_finished(stream: AudioStreamPlayer) -> void:
	available.append(stream)


func play(sound_path: String) -> void:
	if sound_path.is_empty():
		return
	var sounds := sound_path.split(",")
	var pick := sounds[randi() % sounds.size()].strip_edges()
	if not pick.begins_with("res://"):
		pick = "res://" + pick
	queue.append(pick)


func _process(_delta: float) -> void:
	if queue.is_empty() or available.is_empty():
		return
	var player: AudioStreamPlayer = available.pop_front()
	player.stream = load(queue.pop_front())
	player.pitch_scale = randf_range(0.92, 1.08)
	player.play()
