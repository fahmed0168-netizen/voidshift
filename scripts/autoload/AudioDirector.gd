extends Node
# Sound routing for VOIDSHIFT. Owns bus setup, stream loading and two pools of
# players so gameplay code never allocates audio nodes at runtime.
# All streams are original, synthesized for this project (see LICENSE-ASSETS.md).

const STREAM_DIR := "res://assets/audio/"
const POOL_2D := 12
const POOL_3D := 24

var _streams = {}
var _pool_2d = []
var _pool_3d = []
var _idx_2d = 0
var _idx_3d = 0
var _ambient_a: AudioStreamPlayer
var _ambient_b: AudioStreamPlayer
var _ambient_current = ""
# Two layers under the event sounds: a bed that never stops, and a tension layer
# whose volume follows how close the crew is to trouble. Neither is music.
var _bed: AudioStreamPlayer
var _bed_b: AudioStreamPlayer
var _tension: AudioStreamPlayer
var _layers_started = false
var _tension_db = -60.0
var _tension_target = -60.0

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	_ensure_bus("SFX")
	_ensure_bus("Ambient")
	_load_streams()
	for i in range(POOL_2D):
		var p = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool_2d.append(p)
	for i in range(POOL_3D):
		var p3 = AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.unit_size = 6.0
		p3.max_distance = 45.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3)
		_pool_3d.append(p3)
	_ambient_a = AudioStreamPlayer.new()
	_ambient_a.bus = "Ambient"
	_ambient_a.volume_db = -80.0
	add_child(_ambient_a)
	_ambient_b = AudioStreamPlayer.new()
	_ambient_b.bus = "Ambient"
	_ambient_b.volume_db = -80.0
	add_child(_ambient_b)
	_bed = AudioStreamPlayer.new()
	_bed.bus = "Ambient"
	_bed.volume_db = -80.0
	add_child(_bed)
	_bed_b = AudioStreamPlayer.new()
	_bed_b.bus = "Ambient"
	_bed_b.volume_db = -80.0
	add_child(_bed_b)
	_tension = AudioStreamPlayer.new()
	_tension.bus = "Ambient"
	_tension.volume_db = -60.0
	add_child(_tension)

func stream_for(key: String):
	return _streams.get(key, null)

func _loop_stream(key: String):
	var s = _streams.get(key, null)
	if s == null:
		return null
	if s is AudioStreamSample:
		s.loop_mode = AudioStreamSample.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	return s

# The bed runs for the whole session once started; the tension layer sits under
# it and is raised by set_tension().
func start_layers() -> void:
	if _layers_started:
		return
	var bed = _loop_stream("amb_bed")
	if bed == null:
		return
	_bed.stream = bed
	_bed.volume_db = -15.0
	_bed.play()
	# A second bed at a different length, so the pair never repeats together.
	var bed_b = _loop_stream("amb_bed_b")
	if bed_b != null:
		_bed_b.stream = bed_b
		_bed_b.volume_db = -18.0
		_bed_b.play()
	var ten = _loop_stream("amb_tension_layer")
	if ten != null:
		_tension.stream = ten
		_tension.volume_db = -60.0
		_tension.play()
	_layers_started = true

# t: 0 = calm, 1 = the crew is in trouble. Volume only, no new streams.
func set_tension(t: float) -> void:
	_tension_target = -34.0 + 26.0 * clamp(t, 0.0, 1.0)

func _process(delta: float) -> void:
	if not _layers_started:
		return
	if abs(_tension_db - _tension_target) > 0.05:
		_tension_db = lerp(_tension_db, _tension_target, clamp(delta * 1.6, 0.0, 1.0))
		_tension.volume_db = _tension_db

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var idx = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")

func _load_streams() -> void:
	var dir = Directory.new()
	if dir.open(STREAM_DIR) != OK:
		push_warning("VOIDSHIFT: audio folder missing")
		return
	dir.list_dir_begin(true, true)
	var f = dir.get_next()
	while f != "":
		var base = f
		if base.ends_with(".import"):
			base = base.substr(0, base.length() - 7)
		if base.ends_with(".wav"):
			var key = base.substr(0, base.length() - 4)
			var path = STREAM_DIR + base
			if ResourceLoader.exists(path):
				var s = load(path)
				if s != null:
					_streams[key] = s
		f = dir.get_next()
	dir.list_dir_end()

func has_sound(key: String) -> bool:
	return _streams.has(key)

func sound_count() -> int:
	return _streams.size()

func play(key: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not _streams.has(key):
		return
	var p: AudioStreamPlayer = _pool_2d[_idx_2d]
	_idx_2d = (_idx_2d + 1) % POOL_2D
	p.stream = _streams[key]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()

func play_at(key: String, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0, unit_size: float = 6.0) -> void:
	if not _streams.has(key):
		return
	var p: AudioStreamPlayer3D = _pool_3d[_idx_3d]
	_idx_3d = (_idx_3d + 1) % POOL_3D
	p.stream = _streams[key]
	p.global_transform.origin = pos
	p.unit_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = unit_size
	p.play()

func set_ambient(key: String, fade_time: float = 2.5, volume_db: float = -8.0) -> void:
	if _ambient_current == key:
		return
	_ambient_current = key
	var outgoing: AudioStreamPlayer = null
	var incoming: AudioStreamPlayer = null
	if _ambient_a.playing and _ambient_b.playing:
		outgoing = _ambient_a if _ambient_a.volume_db < _ambient_b.volume_db else _ambient_b
		incoming = _ambient_b if outgoing == _ambient_a else _ambient_a
	elif _ambient_a.playing:
		outgoing = _ambient_a
		incoming = _ambient_b
	else:
		incoming = _ambient_a
		outgoing = _ambient_b if _ambient_b.playing else null
	if not _streams.has(key):
		if outgoing != null:
			var t0 = Tween.new()
			add_child(t0)
			t0.interpolate_property(outgoing, "volume_db", outgoing.volume_db, -80.0, fade_time, Tween.TRANS_SINE, Tween.EASE_IN)
			t0.start()
			yield(t0, "tween_all_completed")
			outgoing.stop()
			t0.queue_free()
		return
	var stream = _streams[key]
	if stream is AudioStreamSample:
		stream.loop_mode = AudioStreamSample.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	incoming.stream = stream
	incoming.volume_db = -80.0
	incoming.play()
	var t = Tween.new()
	add_child(t)
	t.interpolate_property(incoming, "volume_db", -80.0, volume_db, fade_time, Tween.TRANS_SINE, Tween.EASE_OUT)
	if outgoing != null:
		t.interpolate_property(outgoing, "volume_db", outgoing.volume_db, -80.0, fade_time, Tween.TRANS_SINE, Tween.EASE_IN)
	t.start()
	yield(t, "tween_all_completed")
	if outgoing != null:
		outgoing.stop()
	t.queue_free()

func stop_ambient() -> void:
	_ambient_current = ""
	_ambient_a.stop()
	_ambient_b.stop()
