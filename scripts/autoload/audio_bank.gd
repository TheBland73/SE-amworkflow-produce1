extends Node
## Loads the four WAV sound effects and plays them with the Tuning gains.
## A small RIFF/PCM parser is used so the WAVs work in headless/export runs
## without depending on editor-generated .import metadata.

const SOUND_PATHS := {
	"hit": "res://audio/hit.wav",
	"hurt": "res://audio/hurt.wav",
	"skill": "res://audio/skill.wav",
	"pickup": "res://audio/pickup.wav",
}

const GAIN_KEYS := {
	"hit": "sfx_hit_gain_db",
	"hurt": "sfx_hurt_gain_db",
}

var streams: Dictionary = {}
var players: Dictionary = {}
var gains_db: Dictionary = {}


func _ready() -> void:
	_load_all()


func _load_all() -> void:
	for sound in SOUND_PATHS.keys():
		var path: String = SOUND_PATHS[sound]
		var stream: AudioStream = _load_stream(path)
		if stream == null:
			continue
		streams[sound] = stream
		var gain: float = _gain_for(sound)
		gains_db[sound] = gain
		var player := AudioStreamPlayer.new()
		player.name = "Player_" + str(sound)
		player.stream = stream
		player.volume_db = gain
		add_child(player)
		players[sound] = player


func play(sound: String) -> bool:
	if not players.has(sound):
		return false
	var player: AudioStreamPlayer = players[sound]
	player.volume_db = float(gains_db.get(sound, 0.0))
	if player.playing:
		player.stop()
	player.play()
	return true


func get_stream(sound: String) -> AudioStream:
	if streams.has(sound):
		return streams[sound]
	return null


func get_gain_db(sound: String) -> float:
	return float(gains_db.get(sound, 0.0))


func has_sound(sound: String) -> bool:
	return streams.has(sound)


func _gain_for(sound: String) -> float:
	if not GAIN_KEYS.has(sound):
		return 0.0
	var key: String = GAIN_KEYS[sound]
	return float(Tuning.get_value(key, 0.0))


func _load_stream(path: String) -> AudioStream:
	if FileAccess.file_exists(path):
		var parsed: AudioStreamWAV = _parse_wav(path)
		if parsed != null:
			return parsed
	if ResourceLoader.exists(path):
		var resource: Resource = load(path)
		if resource is AudioStream:
			return resource
	return null


func _parse_wav(path: String) -> AudioStreamWAV:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 44:
		return null
	if bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return null
	if bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var offset := 12
	var fmt_found := false
	var format_tag := 0
	var channels := 0
	var sample_rate := 0
	var bits := 0
	var data: PackedByteArray = PackedByteArray()
	while offset + 8 <= bytes.size():
		var chunk_id := bytes.slice(offset, offset + 4).get_string_from_ascii()
		var chunk_size := int(bytes.decode_u32(offset + 4))
		var body := offset + 8
		if chunk_id == "fmt " and body + 16 <= bytes.size():
			format_tag = int(bytes.decode_u16(body))
			channels = int(bytes.decode_u16(body + 2))
			sample_rate = int(bytes.decode_u32(body + 4))
			bits = int(bytes.decode_u16(body + 14))
			fmt_found = true
		elif chunk_id == "data":
			var end := mini(body + chunk_size, bytes.size())
			data = bytes.slice(body, end)
			break
		offset = body + chunk_size
		if chunk_size % 2 == 1:
			offset += 1
	if not fmt_found or data.is_empty():
		return null
	if format_tag != 1 or bits != 16 or (channels != 1 and channels != 2) or sample_rate <= 0:
		return null
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.stereo = channels == 2
	stream.mix_rate = sample_rate
	stream.data = data
	return stream
