extends Node

var muted := false
var music_enabled := true
var music_player: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
var sounds: Dictionary = {}
var voice := 0

func _exit_tree() -> void:
	for player in voices:
		player.stop()
		player.stream = null
	if music_player != null:
		music_player.stop()
		music_player.stream = null
	sounds.clear()

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 8:
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -15
	add_child(music_player)
	music_player.stream = _music()
	for key in ["shoot", "charge", "jump", "wall_jump", "dash", "pickup", "absorb", "hurt", "explode", "death", "victory", "level_up", "checkpoint", "select", "heal", "shield", "boss_shoot"]:
		var hz := 500.0
		var end := 180.0
		var duration := 0.09
		match key:
			"pickup", "select": hz = 900; end = 1300; duration = 0.045
			"jump", "wall_jump": hz = 220; end = 700; duration = 0.13
			"dash": hz = 180; end = 80; duration = 0.18
			"charge", "explode", "boss_shoot": hz = 125; end = 35; duration = 0.22
			"hurt", "death": hz = 170; end = 45; duration = 0.3
			"absorb", "heal", "level_up", "checkpoint", "victory": hz = 440; end = 1320; duration = 0.3
			"shield": hz = 1200; end = 750; duration = 0.06
		sounds[key] = _tone(hz, end, duration)

func play(kind: String) -> void:
	if muted or voices.is_empty() or not sounds.has(kind):
		return
	voices[voice].stream = sounds[kind]
	voices[voice].volume_db = -19 if kind in ["pickup", "shoot"] else -13
	voices[voice].play()
	voice = (voice + 1) % voices.size()

func sync() -> void:
	if music_player == null:
		return
	if muted or not music_enabled:
		music_player.stop()
	elif not music_player.playing:
		music_player.play()

func _tone(start: float, end: float, duration: float) -> AudioStreamWAV:
	var count := int(16000 * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase += lerpf(start, end, t) / 16000.0
		var value := (1.0 if fmod(phase, 1.0) < 0.35 else -1.0) * (1.0 - t) * minf(1, t * 45)
		bytes.encode_s16(i * 2, int(value * 14000))
	return _wav(bytes)

func _music() -> AudioStreamWAV:
	# Original four-bar pulse melody, triangle bass and a quiet noise hi-hat.
	var melody := [64, 0, 67, 71, 74, 71, 67, 62, 64, 67, 76, 74, 71, 67, 62, 0, 60, 64, 67, 72, 71, 67, 64, 60, 62, 66, 69, 74, 71, 69, 66, 62]
	var bass := [40, 40, 36, 38]
	var beat := 0.145
	var count := int(16000 * beat * melody.size())
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in count:
		var t := float(i) / 16000
		var step := mini(int(t / beat), 31)
		var local := fmod(t, beat) / beat
		var note: int = melody[step]
		var freq := 440.0 * pow(2, (note - 69) / 12.0)
		var lead := (1.0 if fmod(t * freq, 1.0) < 0.25 else -1.0) * (1 - local) * 0.22 if note else 0.0
		var bass_freq := 440.0 * pow(2, (bass[step / 8] - 69) / 12.0)
		var low := (absf(fmod(t * bass_freq, 1) * 4 - 2) - 1) * 0.35
		var hat := rng.randf_range(-1, 1) * pow(1 - local, 14) * 0.12
		bytes.encode_s16(i * 2, int((lead + low + hat) * 22000))
	var wav := _wav(bytes)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav

func _wav(bytes: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 16000
	stream.data = bytes
	return stream
