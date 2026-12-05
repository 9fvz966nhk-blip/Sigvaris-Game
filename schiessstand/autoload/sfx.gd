extends Node
## Soundeffekte (Autoload "Sfx"). Alle Klänge werden beim Start per Code
## erzeugt (Rauschen, Sinus, Hüllkurven, Nachhall), es gibt keine Audiodateien.
## Reagiert nur auf die Signale aus Game.

## Gesamtlautstärke in dB.
@export var master_db: float = -4.0

const RATE: int = 22050

var _players: Dictionary = {}
var _last_played: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1234
	_add("shot", _make_laser(), 8, -8.0)
	_add("explosion", _make_explosion(), 6, 0.0)
	_add("wood", _make_wood(), 6, -6.0)
	_add("casing", _make_casing(), 6, -16.0)
	_add("target_hit", _make_target_hit(), 4, -6.0)
	_add("target_pop", _make_click(), 4, -14.0)
	_add("mag_out", _make_mag_out(), 2, -8.0)
	_add("mag_in", _make_mag_in(), 2, -6.0)
	_add("mag_drop", _make_casing_low(), 2, -12.0)
	Game.bullet_fired.connect(func(_o: Vector2, _d: Vector2) -> void: play("shot", 0.06))
	Game.explosion_requested.connect(func(_p: Vector2) -> void: play("explosion", 0.12, 0.05))
	Game.splinters_requested.connect(func(_p: Vector2, _s: Vector2, _c: int, _d: float) -> void: play("wood", 0.12, 0.06))
	Game.target_hit.connect(func(_p: Vector2) -> void: play("target_hit", 0.08))
	Game.target_popped.connect(func(_p: Vector2) -> void: play("target_pop", 0.1))
	Game.reload_started.connect(func() -> void: play("mag_out", 0.05))
	Game.mag_dropped.connect(func(_p: Vector2) -> void: play("mag_drop", 0.1))
	Game.reload_finished.connect(func() -> void: play("mag_in", 0.05))


func _add(sound_name: String, stream: AudioStreamWAV, polyphony: int, volume_db: float) -> void:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = stream
	p.max_polyphony = polyphony
	p.volume_db = volume_db + master_db
	add_child(p)
	_players[sound_name] = p


## Spielt einen Klang mit leicht zufälliger Tonhöhe. min_gap verhindert,
## dass sehr viele gleiche Klänge im selben Moment starten.
func play(sound_name: String, pitch_jitter: float = 0.08, min_gap: float = 0.0) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if min_gap > 0.0 and now - float(_last_played.get(sound_name, -10.0)) < min_gap:
		return
	_last_played[sound_name] = now
	var p: AudioStreamPlayer = _players[sound_name]
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


# --- Klangerzeugung --------------------------------------------------------

func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	# Auf 0.9 normalisieren und als 16 Bit speichern
	var peak: float = 0.0001
	for v: float in samples:
		peak = maxf(peak, absf(v))
	var gain: float = 0.9 / peak
	var data: PackedByteArray = PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


func _noise() -> float:
	return _rng.randf_range(-1.0, 1.0)


## Einfacher Nachhall: drei rückgekoppelte Verzögerungen (Kammfilter).
func _reverb(dry: PackedFloat32Array, tail_seconds: float, mix: float) -> PackedFloat32Array:
	var n: int = dry.size() + int(tail_seconds * RATE)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for i: int in dry.size():
		out[i] = dry[i]
	var delays: PackedInt32Array = PackedInt32Array([int(0.0297 * RATE), int(0.0371 * RATE), int(0.0411 * RATE), int(0.0437 * RATE)])
	var wet: PackedFloat32Array = PackedFloat32Array()
	wet.resize(n)
	for d: int in delays:
		var buf: PackedFloat32Array = PackedFloat32Array()
		buf.resize(n)
		for i: int in n:
			var x: float = out[i] if i < dry.size() else 0.0
			var fb: float = buf[i - d] if i >= d else 0.0
			buf[i] = x + fb * 0.78
			wet[i] += buf[i] * 0.25
	# Nachhall etwas dumpfer machen (Tiefpass)
	var lp: float = 0.0
	for i: int in n:
		lp += (wet[i] - lp) * 0.35
		out[i] = out[i] + lp * mix
	return out


## Laserschuss: schneller Frequenz-Sturz mit Obertönen und etwas Zischen
func _make_laser() -> AudioStreamWAV:
	var n: int = int(0.22 * RATE)
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(n)
	var phase: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		var f: float = 300.0 + 2200.0 * exp(-t * 22.0)
		phase += TAU * f / RATE
		var env: float = minf(t / 0.002, 1.0) * exp(-t * 16.0)
		var tone: float = sin(phase) + 0.45 * sin(phase * 2.0) + 0.2 * signf(sin(phase * 0.5))
		s[i] = (tone + _noise() * 0.15 * exp(-t * 60.0)) * env
	return _to_wav(_reverb(s, 0.2, 0.2))


func _make_shot() -> AudioStreamWAV:
	var n: int = int(0.32 * RATE)
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(n)
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		var crack: float = _noise() * exp(-t * 55.0)
		lp += (_noise() - lp) * 0.2
		var body: float = lp * exp(-t * 14.0) * 0.8
		var thump: float = sin(TAU * (140.0 - t * 200.0) * t) * exp(-t * 30.0) * 0.9
		s[i] = crack + body + thump
	return _to_wav(_reverb(s, 0.25, 0.25))


func _make_explosion() -> AudioStreamWAV:
	var n: int = int(2.2 * RATE)
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(n)
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		var attack: float = minf(t / 0.004, 1.0)
		# Tiefpass, der mit der Zeit dumpfer wird
		var cutoff: float = lerpf(0.5, 0.03, minf(t / 1.2, 1.0))
		lp1 += (_noise() - lp1) * cutoff
		lp2 += (lp1 - lp2) * cutoff
		var rumble: float = lp2 * exp(-t * 2.0) * 2.2
		var crack: float = _noise() * exp(-t * 18.0) * 0.6
		var boom: float = sin(TAU * (65.0 - t * 30.0) * t) * exp(-t * 3.5) * 0.9
		s[i] = (rumble + crack + boom) * attack
	return _to_wav(_reverb(s, 1.4, 0.45))


func _make_wood() -> AudioStreamWAV:
	var n: int = int(0.22 * RATE)
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(n)
	# Mehrere kurze Knackser hintereinander
	var cracks: Array[float] = [0.0, 0.018, 0.041, 0.07, 0.11]
	var bp_lo: float = 0.0
	var bp_hi: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		var v: float = 0.0
		for c: float in cracks:
			if t >= c:
				v += _noise() * exp(-(t - c) * 140.0)
		# Bandpass um 1–2 kHz: Hochpass aus zwei Tiefpässen
		bp_lo += (v - bp_lo) * 0.45
		bp_hi += (bp_lo - bp_hi) * 0.08
		var knock: float = sin(TAU * 190.0 * t) * exp(-t * 35.0) * 0.6
		s[i] = (bp_lo - bp_hi) + knock
	return _to_wav(s)


func _make_casing() -> AudioStreamWAV:
	var n: int = int(0.35 * RATE)
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(n)
	var freqs: Array[float] = [3150.0, 4720.0, 6080.0, 7900.0]
	for i: int in n:
		var t: float = float(i) / RATE
		var v: float = 0.0
		for k: int in freqs.size():
			v += sin(TAU * freqs[k] * t) * exp(-t * (14.0 + k * 9.0)) / float(k + 1)
		# zweiter, leiserer Aufprall
		if t > 0.09:
			var t2: float = t - 0.09
			v += sin(TAU * 3300.0 * t2) * exp(-t2 * 30.0) * 0.4
		s[i] = v
	return _to_wav(s)


func _make_target_hit() -> AudioStreamWAV:
	var n: int = int(0.2 * RATE)
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(n)
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		lp += (_noise() - lp) * 0.25
		s[i] = lp * exp(-t * 35.0) * 1.5 + sin(TAU * 95.0 * t) * exp(-t * 25.0)
	return _to_wav(s)


func _make_click() -> AudioStreamWAV:
	var n: int = int(0.12 * RATE)
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var v: float = _noise() * exp(-t * 300.0)
		if t > 0.05:
			v += _noise() * exp(-(t - 0.05) * 250.0) * 0.7
		v += sin(TAU * 620.0 * t) * exp(-t * 60.0) * 0.4
		s[i] = v
	return _to_wav(s)


## Magazin entriegeln: metallisches Klicken
func _make_mag_out() -> AudioStreamWAV:
	var n: int = int(0.15 * RATE)
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var v: float = _noise() * exp(-t * 400.0) + sin(TAU * 2400.0 * t) * exp(-t * 80.0) * 0.5
		if t > 0.06:
			var t2: float = t - 0.06
			v += _noise() * exp(-t2 * 300.0) * 0.6 + sin(TAU * 1800.0 * t2) * exp(-t2 * 60.0) * 0.3
		s[i] = v
	return _to_wav(s)


## Magazin einsetzen und durchladen: Klack, dann Ratsch-Klack
func _make_mag_in() -> AudioStreamWAV:
	var n: int = int(0.45 * RATE)
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(n)
	var lp: float = 0.0
	for i: int in n:
		var t: float = float(i) / RATE
		var v: float = _noise() * exp(-t * 250.0) + sin(TAU * 900.0 * t) * exp(-t * 50.0) * 0.6
		if t > 0.18 and t < 0.3:
			lp += (_noise() - lp) * 0.6
			v += lp * 0.35 * sin((t - 0.18) / 0.12 * PI)
		if t > 0.3:
			var t2: float = t - 0.3
			v += _noise() * exp(-t2 * 300.0) * 1.2 + sin(TAU * 1500.0 * t2) * exp(-t2 * 45.0) * 0.6
		s[i] = v
	return _to_wav(s)


## Leeres Magazin fällt auf Beton: dumpfer, tiefer als eine Hülse
func _make_casing_low() -> AudioStreamWAV:
	var n: int = int(0.3 * RATE)
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(n)
	for i: int in n:
		var t: float = float(i) / RATE
		var v: float = sin(TAU * 1100.0 * t) * exp(-t * 25.0) + sin(TAU * 1730.0 * t) * exp(-t * 35.0) * 0.5 + _noise() * exp(-t * 120.0) * 0.5
		if t > 0.11:
			var t2: float = t - 0.11
			v += sin(TAU * 1150.0 * t2) * exp(-t2 * 40.0) * 0.4
		s[i] = v
	return _to_wav(s)
