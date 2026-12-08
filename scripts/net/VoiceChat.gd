extends Node
# Proximity voice. The microphone is captured on its own bus with an
# AudioEffectRecord, chopped into ~100 ms frames and sent unreliably to the
# crew; the host relays. Playback volume falls off with the distance between the
# speaker and you, so a crewmate across the facility is a whisper and one
# standing next to you is full volume.

const FRAME_SECONDS := 0.1
const MIN_HEARING := 1.5
const MAX_HEARING := 22.0

var world = null
var frames_sent := 0
var frames_received := 0
var last_volume_db := 0.0
var capture_ok := false
var talking := false
var ptt_override := false
# Set in _ready from the shop: a walkie-talkie carries crew voices at full
# volume no matter how far apart you are.
var radio_boost := false

var _record = null
var _mic = null
var _bus := -1
var _t := 0.0
var _players := {}

func _ready():
	radio_boost = GameState.equipment_count("walkie") > 0
	_setup_capture()
	Net.connect("voice_frame", self, "_on_voice_frame")

func _setup_capture() -> void:
	var idx = AudioServer.get_bus_index("Voice")
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "Voice")
	_bus = idx
	_record = AudioEffectRecord.new()
	_record.format = AudioStreamSample.FORMAT_16_BITS
	AudioServer.add_bus_effect(_bus, _record)
	_mic = AudioStreamPlayer.new()
	_mic.stream = AudioStreamMicrophone.new()
	_mic.bus = "Voice"
	add_child(_mic)
	_mic.play()
	_record.set_recording_active(true)
	capture_ok = _mic.playing

# Distance falloff, in dB. Public so the two-process test can check the curve
# without a microphone.
func falloff_db(dist: float) -> float:
	if dist <= MIN_HEARING:
		return 0.0
	if dist >= MAX_HEARING:
		return -80.0
	var t = (dist - MIN_HEARING) / (MAX_HEARING - MIN_HEARING)
	return linear2db(max(0.001, 1.0 - t))

# What a frame from this distance actually plays at. Public so the tests can
# check the radio without a microphone.
func playback_db(dist: float) -> float:
	if radio_boost:
		return 0.0
	return falloff_db(dist)

func _process(delta):
	if world == null or not Net.active() or not capture_ok:
		return
	_t += delta
	if _t < FRAME_SECONDS:
		return
	_t = 0.0
	if _record == null:
		return
	# Hold V to talk: an open mic in a horror game is a liability, and a crew
	# needs to know when someone is on it.
	if not ptt_override and not Input.is_key_pressed(KEY_V):
		return
	var sample = _record.get_recording()
	if sample == null:
		return
	var data = sample.data
	var frame_bytes = int(AudioServer.get_mix_rate() * FRAME_SECONDS) * 2
	if data.size() < frame_bytes:
		return
	var tail = data.subarray(data.size() - frame_bytes, data.size() - 1)
	frames_sent += 1
	talking = true
	Net.send_voice(tail)

func _speaker_position(id: int) -> Vector3:
	if id == Net.my_id and world != null and world.player != null:
		return world.player.global_transform.origin
	if world != null and world.net_players.has(id) and is_instance_valid(world.net_players[id]):
		return world.net_players[id].global_transform.origin
	return Vector3.ZERO

func _on_voice_frame(id: int, data: PoolByteArray) -> void:
	if world == null or world.player == null:
		return
	if id == Net.my_id:
		return
	var dist: float = world.player.global_transform.origin.distance_to(_speaker_position(id))
	var db = playback_db(dist)
	if db <= -60.0:
		return
	last_volume_db = db
	frames_received += 1
	var p = _player_for(id)
	if p == null:
		return
	var s = AudioStreamSample.new()
	s.format = AudioStreamSample.FORMAT_16_BITS
	s.mix_rate = int(AudioServer.get_mix_rate())
	s.stereo = false
	s.data = data
	p.stream = s
	p.volume_db = db
	p.play()

func _player_for(id: int):
	if _players.has(id) and is_instance_valid(_players[id]):
		return _players[id]
	var p = AudioStreamPlayer.new()
	p.bus = "Master"
	add_child(p)
	_players[id] = p
	return p
