extends Node
## Audio autoload. All sounds and music are synthesized procedurally in GDScript,
## so the project ships no copyrighted audio assets.

const SFX_RATE := 22050
const MUSIC_RATE := 16000

var _cache: Dictionary = {}
var _music_players: Array[AudioStreamPlayer] = []
var _music_index := 0
var _current_music := ""
var _amb_players: Dictionary = {}
var _amb_targets: Dictionary = {}

# Music definitions: chords are MIDI note numbers, tempo in beats per minute.
const MUSIC_TRACKS := {
	"planning": {"bpm": 70, "wave": "pad", "gain": 0.20, "chords": [[45, 52, 57, 60], [41, 48, 53, 57], [43, 50, 55, 59], [40, 47, 52, 55]]},
	"tension": {"bpm": 84, "wave": "pulse", "gain": 0.22, "chords": [[45, 52, 57, 60], [44, 51, 56, 59], [43, 50, 55, 58], [42, 49, 54, 57]]},
	"escape": {"bpm": 132, "wave": "drive", "gain": 0.24, "chords": [[45, 52, 57, 60], [45, 52, 57, 60], [41, 48, 53, 56], [43, 50, 55, 58]]},
	"sea": {"bpm": 108, "wave": "epic", "gain": 0.25, "chords": [[38, 50, 57, 62], [36, 48, 55, 60], [41, 53, 60, 65], [43, 55, 62, 67]]},
	"victory": {"bpm": 96, "wave": "fanfare", "gain": 0.26, "chords": [[48, 55, 60, 64], [53, 57, 60, 65], [55, 59, 62, 67], [48, 55, 60, 64]]},
	"defeat": {"bpm": 60, "wave": "sad", "gain": 0.24, "chords": [[45, 52, 57, 60], [44, 51, 56, 59], [42, 49, 54, 57], [45, 51, 56, 58]]},
}

const AMBIENCE_TRACKS := {
	"ocean": {"type": "ocean", "gain": 0.32},
	"rain": {"type": "rain", "gain": 0.18},
	"wind": {"type": "wind", "gain": 0.14},
	"buzz": {"type": "buzz", "gain": 0.07},
}


func _ready() -> void:
	_ensure_buses()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		add_child(p)
		_music_players.append(p)
	Settings.apply_audio()


func _ensure_buses() -> void:
	for bus_name in ["Music", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


# ---------------------------------------------------------------- public API

func play_sfx(sfx_name: String, pos = null, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := _get_sfx(sfx_name)
	if stream == null:
		return
	if pos == null:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.stream = stream
		p.volume_db = volume_db
		p.pitch_scale = pitch
		add_child(p)
		p.finished.connect(p.queue_free)
		p.play()
	else:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.stream = stream
		p3.volume_db = volume_db
		p3.pitch_scale = pitch
		p3.max_distance = 42.0
		p3.unit_size = 6.0
		p3.attenuation_filter_cutoff_hz = 8000.0
		get_tree().current_scene.add_child(p3) if get_tree().current_scene != null else add_child(p3)
		p3.global_position = pos
		p3.finished.connect(p3.queue_free)
		p3.play()


func play_music(track: String) -> void:
	if track == _current_music:
		return
	_current_music = track
	_music_index = 1 - _music_index
	if track == "" or not MUSIC_TRACKS.has(track):
		for p in _music_players:
			p.stop()
		return
	var stream := _get_music(track)
	if stream == null:
		return
	var active := _music_players[_music_index]
	active.stream = stream
	active.volume_db = -4.0
	active.play()
	_music_players[1 - _music_index].stop()


func stop_music() -> void:
	play_music("")


func current_music() -> String:
	return _current_music


func set_ambience(track: String, enabled: bool) -> void:
	if not AMBIENCE_TRACKS.has(track):
		return
	if enabled:
		if not _amb_players.has(track):
			var stream := _get_ambience(track)
			if stream == null:
				return
			var p := AudioStreamPlayer.new()
			p.bus = "Ambience"
			p.stream = stream
			p.volume_db = -60.0
			add_child(p)
			p.play()
			_amb_players[track] = p
		_amb_targets[track] = float(AMBIENCE_TRACKS[track]["gain"]) * 28.0
	else:
		_amb_targets[track] = -60.0


func stop_all_ambience() -> void:
	for track in _amb_players.keys():
		_amb_targets[track] = -60.0


func _process(delta: float) -> void:
	for track in _amb_players.keys():
		var p: AudioStreamPlayer = _amb_players[track]
		var target: float = _amb_targets.get(track, -60.0)
		p.volume_db = move_toward(p.volume_db, target, delta * 40.0)
		if target <= -59.0 and p.volume_db <= -59.0 and p.playing:
			p.stop()
			p.queue_free()
			_amb_players.erase(track)


func play_ui_click() -> void:
	play_sfx("click", null, -6.0)


## Public accessor so looping players (siren, engine) can reuse the synthesized streams.
func get_sfx(sfx_name: String) -> AudioStreamWAV:
	return _get_sfx(sfx_name)


# ---------------------------------------------------------------- synthesis

func _get_sfx(sfx_name: String) -> AudioStreamWAV:
	if _cache.has(sfx_name):
		return _cache[sfx_name]
	var stream: AudioStreamWAV = null
	match sfx_name:
		"click":
			stream = _synth_blip(880.0, 0.05, 0.35)
		"footstep":
			stream = _synth_noise(0.11, 0.35, 0.38, 0.2, 520.0)
		"run_step":
			stream = _synth_noise(0.12, 0.55, 0.5, 0.15, 700.0)
		"guard_step":
			stream = _synth_noise(0.14, 0.6, 0.42, 0.2, 380.0)
		"door_open":
			stream = _synth_creak(0.55, 120.0, 260.0, 0.5)
		"door_close":
			stream = _synth_noise(0.22, 0.7, 0.28, 0.1, 180.0)
		"door_locked":
			stream = _synth_knock(0.32, 0.5)
		"pickup":
			stream = _synth_blip(520.0, 0.12, 0.32)
		"drop":
			stream = _synth_noise(0.16, 0.6, 0.24, 0.12, 240.0)
		"whistle":
			stream = _synth_whistle(0.7, 0.45)
		"alarm":
			stream = _synth_alarm(2.0, 0.32)
		"hit":
			stream = _synth_noise(0.25, 0.9, 0.3, 0.08, 160.0)
		"splash":
			stream = _synth_noise(0.5, 0.6, 0.4, 0.3, 900.0)
		"bolt_cut":
			stream = _synth_knock(0.45, 0.6)
		"revive":
			stream = _synth_blip(660.0, 0.3, 0.3)
		"bail":
			stream = _synth_noise(0.35, 0.5, 0.38, 0.4, 600.0)
		"wrench":
			stream = _synth_knock(0.3, 0.45)
		"impact":
			stream = _synth_noise(0.4, 1.0, 0.34, 0.08, 120.0)
		"thunder":
			stream = _synth_thunder(2.4, 0.4)
		"engine":
			stream = _synth_engine(1.0, 0.3)
		"discovery":
			stream = _synth_arp([523.0, 659.0, 784.0, 1046.0], 0.12, 0.3)
		"notify":
			stream = _synth_blip(740.0, 0.16, 0.25)
		"win":
			stream = _synth_arp([523.0, 659.0, 784.0, 1046.0, 1318.0], 0.16, 0.34)
		"lose":
			stream = _synth_arp([392.0, 330.0, 262.0, 196.0], 0.22, 0.34)
		_:
			push_warning("مؤثر صوتي غير معروف: %s" % sfx_name)
	if stream != null:
		_cache[sfx_name] = stream
	return stream


func _get_music(track: String) -> AudioStreamWAV:
	var key := "music_" + track
	if _cache.has(key):
		return _cache[key]
	var stream := _synth_music(track, MUSIC_TRACKS[track])
	_cache[key] = stream
	return stream


func _get_ambience(track: String) -> AudioStreamWAV:
	var key := "amb_" + track
	if _cache.has(key):
		return _cache[key]
	var def: Dictionary = AMBIENCE_TRACKS[track]
	var stream: AudioStreamWAV = null
	match def["type"]:
		"ocean":
			stream = _synth_ocean(6.0, 0.5)
		"rain":
			stream = _synth_noise(2.0, 0.5, 0.45, 0.9, 0.0)
		"wind":
			stream = _synth_wind(4.0, 0.4)
		"buzz":
			stream = _synth_buzz(1.0, 0.25)
	if stream != null:
		_cache[key] = stream
	return stream


func _wav_from(samples: PackedFloat32Array, rate: int, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v: int = int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _synth_blip(freq: float, dur: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / SFX_RATE
		var env := (1.0 - float(i) / n)
		s[i] = sin(TAU * freq * t) * env * gain + sin(TAU * freq * 2.0 * t) * env * env * gain * 0.3
	return _wav_from(s, SFX_RATE, false)


func _synth_arp(freqs: Array, step: float, gain: float) -> AudioStreamWAV:
	var total := step * freqs.size() + 0.25
	var n := int(total * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / SFX_RATE
		var idx := mini(int(t / step), freqs.size() - 1)
		var lt := t - idx * step
		var env := exp(-lt * 5.0) * (1.0 - float(i) / n * 0.3)
		var f: float = freqs[idx]
		s[i] = (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t)) * env * gain
	return _wav_from(s, SFX_RATE, false)


func _synth_noise(dur: float, gain: float, cutoff: float, decay: float, tone_hz: float) -> AudioStreamWAV:
	var n := int(dur * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(dur * 1000.0 + gain * 97.0 + tone_hz)
	var lp := 0.0
	for i in n:
		var t := float(i) / SFX_RATE
		var env := exp(-t / maxf(decay, 0.01)) * (1.0 - float(i) / n * 0.2)
		var white := rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * cutoff
		var v := lp * env
		if tone_hz > 0.0:
			v += sin(TAU * tone_hz * t) * env * 0.5
		s[i] = v * gain
	return _wav_from(s, SFX_RATE, false)


func _synth_knock(dur: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / SFX_RATE
		var v := 0.0
		for k in 3:
			var kt := t - k * dur * 0.28
			if kt >= 0.0:
				v += (sin(TAU * (190.0 - k * 30.0) * kt) + 0.5 * sin(TAU * 640.0 * kt)) * exp(-kt * 38.0)
		s[i] = v * gain * 0.5
	return _wav_from(s, SFX_RATE, false)


func _synth_creak(dur: float, f0: float, f1: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var phase := 0.0
	for i in n:
		var t := float(i) / SFX_RATE
		var k := t / dur
		var f := lerpf(f0, f1, k) + sin(TAU * 23.0 * t) * 18.0
		phase += TAU * f / SFX_RATE
		var env := sin(PI * k)
		var raw := sin(phase) + 0.5 * sin(phase * 2.01) + 0.3 * rng.randf_range(-1.0, 1.0)
		s[i] = clampf(raw * 0.4, -1.0, 1.0) * env * gain
	return _wav_from(s, SFX_RATE, false)


func _synth_whistle(dur: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / SFX_RATE
		var k := t / dur
		var f := 2300.0 + sin(k * TAU) * 260.0 + rng_jitter(t) * 40.0
		phase += TAU * f / SFX_RATE
		var env := minf(k * 20.0, 1.0) * (1.0 - k * 0.4)
		s[i] = (sin(phase) + 0.2 * sin(phase * 2.0)) * env * gain
	return _wav_from(s, SFX_RATE, false)


func rng_jitter(t: float) -> float:
	return sin(t * 63.0) * 0.5 + sin(t * 141.0) * 0.5


func _synth_alarm(dur: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / SFX_RATE
		var k := t / dur
		var f := 620.0 + 240.0 * absf(sin(PI * k * 4.0))
		phase += TAU * f / SFX_RATE
		var v := signf(sin(phase)) * 0.5 + sin(phase) * 0.5
		s[i] = v * gain * 0.8
	return _wav_from(s, SFX_RATE, true)


func _synth_thunder(dur: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp := 0.0
	for i in n:
		var t := float(i) / SFX_RATE
		var k := t / dur
		var white := rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.03
		var env := minf(k * 40.0, 1.0) * exp(-k * 3.0) * (0.7 + 0.3 * sin(t * 17.0))
		s[i] = clampf(lp * 5.0, -1.0, 1.0) * env * gain
	return _wav_from(s, SFX_RATE, false)


func _synth_engine(dur: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / SFX_RATE
		var ph := fmod(t / dur, 1.0)
		var v := 0.0
		for h in range(1, 7):
			v += sin(TAU * 58.0 * h * t + sin(TAU * 12.0 * t) * 1.8) / float(h)
		v += sin(TAU * 29.0 * t) * 0.8
		s[i] = tanh(v * 0.6) * gain * (0.85 + 0.15 * sin(TAU * ph))
	return _wav_from(s, SFX_RATE, true)


func _synth_ocean(dur: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 888
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / SFX_RATE
		var k := t / dur
		var swell := 0.45 + 0.55 * (0.5 + 0.5 * sin(TAU * k * 2.0 - 1.2))
		var white := rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * (0.02 + 0.05 * swell)
		lp2 += (lp - lp2) * 0.2
		s[i] = clampf(lp2 * 4.0, -1.0, 1.0) * swell * gain
	# force loop seam to match
	for i in 400:
		var a := float(i) / 400.0
		s[n - 1 - i] = lerpf(s[n - 1 - i], s[400 - i] if 400 - i < n else 0.0, a)
	return _wav_from(s, SFX_RATE, true)


func _synth_wind(dur: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 999
	var lp := 0.0
	for i in n:
		var t := float(i) / SFX_RATE
		var k := t / dur
		var white := rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * (0.015 + 0.02 * (0.5 + 0.5 * sin(TAU * k)))
		var env := 0.6 + 0.4 * sin(TAU * k * 2.0 + 0.7)
		s[i] = clampf(lp * 6.0, -1.0, 1.0) * env * gain
	return _wav_from(s, SFX_RATE, true)


func _synth_buzz(dur: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SFX_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / SFX_RATE
		var v := sin(TAU * 120.0 * t) + 0.5 * sin(TAU * 240.0 * t) + 0.25 * signf(sin(TAU * 60.0 * t))
		s[i] = v * 0.33 * gain
	return _wav_from(s, SFX_RATE, true)


func _note_hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


func _synth_music(track: String, def: Dictionary) -> AudioStreamWAV:
	var bpm: float = float(def["bpm"])
	var chords: Array = def["chords"]
	var style: String = def["wave"]
	var gain: float = float(def["gain"])
	var beats_per_chord := 4.0
	var beat_len := 60.0 / bpm
	var chord_len := beat_len * beats_per_chord
	var total := chord_len * chords.size()
	var n := int(total * MUSIC_RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(track)

	# Pre-compute per-chord frequencies.
	var chord_freqs: Array = []
	for chord in chords:
		var arr: Array = []
		for m in chord:
			arr.append(_note_hz(float(m)))
		chord_freqs.append(arr)

	var noise_lp := 0.0
	for i in n:
		var t := float(i) / MUSIC_RATE
		var chord_idx := int(t / chord_len) % chords.size()
		var ct := fmod(t, chord_len) / chord_len
		var freqs: Array = chord_freqs[chord_idx]
		var beat_t := fmod(t, beat_len)
		var beat_idx := int(t / beat_len) % 4
		var v := 0.0
		# Pad layer (always present)
		var pad_env := minf(ct * 8.0, 1.0) * minf((1.0 - ct) * 8.0, 1.0)
		for f in freqs:
			var ff: float = f
			v += sin(TAU * ff * t + sin(TAU * 0.3 * t)) * pad_env * 0.28
			v += sin(TAU * ff * 2.0 * t) * pad_env * 0.06
		match style:
			"pad":
				v += sin(TAU * freqs[0] * 0.5 * t) * pad_env * 0.5
			"pulse":
				var pe := exp(-beat_t * 9.0)
				v += sin(TAU * freqs[0] * 0.5 * t) * 0.55 * pad_env
				v += sin(TAU * freqs[2] * 2.0 * t) * pe * 0.22
			"drive":
				# eighth-note bass ostinato
				var eighth := int(t / (beat_len * 0.5))
				var et := fmod(t, beat_len * 0.5)
				var bass_mul: float = [1.0, 1.0, 1.5, 1.0, 1.0, 2.0, 1.5, 1.0][eighth % 8]
				var be := exp(-et * 7.0)
				v += (sin(TAU * freqs[0] * 0.5 * bass_mul * t) + 0.4 * signf(sin(TAU * freqs[0] * 0.5 * bass_mul * t))) * be * 0.5
				v += sin(TAU * freqs[2] * 2.0 * t) * exp(-saw_fract(t * bpm / 60.0 * 2.0) * 6.0) * 0.22
				noise_lp += (rng.randf_range(-1.0, 1.0) - noise_lp) * 0.25
				v += noise_lp * exp(-fmod(t, beat_len) * 22.0) * 0.5
			"epic":
				v += sin(TAU * freqs[0] * 0.5 * t) * 0.55 * pad_env
				var pe2 := exp(-beat_t * 5.0)
				v += sin(TAU * freqs[3] * 1.5 * t) * pe2 * 0.16
				v += sin(TAU * freqs[1] * 0.5 * t) * (0.5 + 0.5 * sin(TAU * 4.0 * t / chord_len)) * 0.3
			"fanfare":
				var sq_env := exp(-beat_t * 3.0)
				v += (sin(TAU * freqs[3] * t) + 0.5 * sin(TAU * freqs[3] * 1.5 * t)) * sq_env * 0.35
				v += sin(TAU * freqs[0] * 0.5 * t) * 0.6 * pad_env
			"sad":
				v += sin(TAU * freqs[0] * 0.5 * t) * 0.6 * pad_env
				v += sin(TAU * freqs[2] * 0.5 * t) * (0.5 + 0.5 * sin(TAU * t / chord_len * 2.0)) * 0.3
		s[i] = tanh(v * gain * 2.2) * 0.62
	# Smooth seam so loops do not click.
	for i in 600:
		var a := float(i) / 600.0
		s[n - 1 - i] = lerpf(s[n - 1 - i], s[i], a)
	return _wav_from(s, MUSIC_RATE, true)


func saw_fract(x: float) -> float:
	return x - floor(x)
