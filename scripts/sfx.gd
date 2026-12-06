extends Node
## Prozedurale Klänge und Musik (Autoload "Sfx"): Alle Sounds werden beim Start synthetisiert,
## die Musik entsteht live je Nährmedium aus Drone, Bass und Arpeggio.

const RATE := 22050
const POOL := 14

var sounds := {}
var players: Array = []
var last_play := {}
var next_player := 0
var sfx_on := true
var music_on := true
var music_mute := false  # Endboss: Stille, nur der Herzschlag
var m_gain := 1.0
var sfx_db := -6.0

# Musik
var music_player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var medium := ""
var intensity := 0.0
var target_intensity := 0.0
var m_time := 0.0
var m_phase := [0.0, 0.0, 0.0, 0.0]
var arp_phase := 0.0
var arp_env := 0.0
var arp_freq := 220.0
var arp_step := 0
var bass_env := 0.0
var beat_t := 0.0
var lp := 0.0
var m_rng := RandomNumberGenerator.new()

## Grundton (Hz), Tonleiter (Halbtöne), Tempo (Schläge/s) je Medium
const MEDIA := {
	"menu": {"root": 110.0, "scale": [0, 3, 7, 10, 12, 15], "bpm": 70.0, "bright": 0.4},
	"lab": {"root": 98.0, "scale": [0, 4, 7, 11, 12, 14], "bpm": 60.0, "bright": 0.35},
	"ursuppe": {"root": 110.0, "scale": [0, 2, 3, 7, 9, 12], "bpm": 96.0, "bright": 0.5},
	"schlot": {"root": 82.4, "scale": [0, 1, 5, 7, 8, 12], "bpm": 112.0, "bright": 0.65},
	"eis": {"root": 130.8, "scale": [0, 2, 4, 7, 11, 14], "bpm": 84.0, "bright": 0.8},
	"saeure": {"root": 92.5, "scale": [0, 3, 6, 7, 10, 13], "bpm": 104.0, "bright": 0.55},
	"blut": {"root": 87.3, "scale": [0, 3, 5, 7, 8, 12], "bpm": 120.0, "bright": 0.45},
	"kern": {"root": 73.4, "scale": [0, 2, 3, 6, 7, 11, 12], "bpm": 100.0, "bright": 0.7},
	"gefaess": {"root": 65.4, "scale": [0, 1, 5, 7, 8, 12], "bpm": 80.0, "bright": 0.3},
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	m_rng.randomize()
	_build_sounds()
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.volume_db = sfx_db
		add_child(p)
		players.append(p)
	music_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.25
	music_player.stream = gen
	music_player.volume_db = -10.0
	add_child(music_player)
	music_player.play()
	playback = music_player.get_stream_playback()
	set_medium("menu")


# ------------------------------------------------------------------ Effekte

func play(name: String, vol: float = 0.0, pitch_var: float = 0.08) -> void:
	if not sfx_on or not sounds.has(name):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(last_play.get(name, -1.0)) < 0.035:
		return
	last_play[name] = now
	var p: AudioStreamPlayer = players[next_player]
	next_player = (next_player + 1) % POOL
	p.stream = sounds[name]
	p.volume_db = sfx_db + vol
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


## Allgemeiner Synth: Tonhöhe gleitet f0→f1, Wellenform, Rauschanteil, Hüllkurve.
func _synth(dur: float, f0: float, f1: float, wave: String, noise: float, attack: float = 0.005, curve: float = 2.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var lpn := 0.0
	for i in n:
		var k := float(i) / n
		var f := lerpf(f0, f1, k)
		ph += f / RATE
		var x := 0.0
		match wave:
			"sine":
				x = sin(ph * TAU)
			"square":
				x = 0.6 if fmod(ph, 1.0) < 0.5 else -0.6
			"saw":
				x = (fmod(ph, 1.0) * 2.0 - 1.0) * 0.7
			"tri":
				x = (absf(fmod(ph, 1.0) * 4.0 - 2.0) - 1.0)
		lpn = lerpf(lpn, randf_range(-1.0, 1.0), 0.35)
		x = x * (1.0 - noise) + lpn * noise * 1.6
		var env := minf(1.0, float(i) / maxf(1.0, attack * RATE)) * pow(1.0 - k, curve)
		out[i] = x * env * 0.8
	return out


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, gb: float = 1.0) -> PackedFloat32Array:
	var n := maxi(a.size(), b.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = (a[i] if i < a.size() else 0.0) + (b[i] if i < b.size() else 0.0) * gb
	return out


func _build_sounds() -> void:
	sounds["shoot"] = _wav(_synth(0.09, 950.0, 380.0, "square", 0.1, 0.002, 2.5))
	sounds["bite"] = _wav(_mix(_synth(0.12, 180.0, 70.0, "sine", 0.2), _synth(0.06, 0.0, 0.0, "sine", 1.0), 0.6))
	sounds["hit"] = _wav(_synth(0.06, 400.0, 200.0, "tri", 0.7, 0.001, 3.0))
	sounds["hurt"] = _wav(_synth(0.2, 220.0, 90.0, "saw", 0.3, 0.002, 1.5))
	sounds["kill"] = _wav(_mix(_synth(0.28, 300.0, 50.0, "sine", 0.4, 0.002, 1.6), _synth(0.15, 900.0, 200.0, "tri", 0.5), 0.4))
	sounds["pickup"] = _wav(_synth(0.08, 1100.0, 1900.0, "sine", 0.0, 0.002, 1.5))
	sounds["dash"] = _wav(_synth(0.22, 200.0, 700.0, "sine", 0.85, 0.04, 1.2))
	sounds["boom"] = _wav(_mix(_synth(0.55, 90.0, 35.0, "sine", 0.2, 0.002, 1.4), _synth(0.4, 0.0, 0.0, "sine", 1.0, 0.002, 2.0), 0.8))
	sounds["pulse"] = _wav(_synth(0.25, 1400.0, 300.0, "square", 0.3, 0.002, 1.3))
	sounds["ui"] = _wav(_synth(0.04, 1500.0, 1200.0, "sine", 0.0, 0.001, 2.0))
	sounds["break"] = _wav(_synth(0.18, 600.0, 120.0, "saw", 0.65, 0.001, 2.2))
	sounds["warn"] = _wav(_synth(0.16, 700.0, 700.0, "square", 0.0, 0.004, 0.8))
	sounds["mine"] = _wav(_synth(0.07, 1800.0, 1800.0, "sine", 0.0, 0.001, 1.0))
	var lvl := PackedFloat32Array()
	for f in [523.0, 659.0, 784.0, 1046.0]:
		lvl.append_array(_synth(0.1, f, f, "tri", 0.0, 0.003, 1.2))
	sounds["level"] = _wav(lvl)
	sounds["engulf"] = _wav(_synth(0.35, 260.0, 90.0, "sine", 0.35, 0.03, 1.0))
	# Herzschlag: dumpfes Lub-Dub
	var heart := _synth(0.16, 75.0, 42.0, "sine", 0.08, 0.004, 1.6)
	var gap := PackedFloat32Array()
	gap.resize(int(RATE * 0.12))
	heart.append_array(gap)
	heart.append_array(_synth(0.13, 62.0, 38.0, "sine", 0.06, 0.004, 1.8))
	sounds["heart"] = _wav(heart)
	sounds["crack"] = _wav(_synth(0.09, 2600.0, 700.0, "saw", 0.9, 0.001, 3.0))
	sounds["click"] = _wav(_mix(_synth(0.03, 3200.0, 2200.0, "square", 0.4, 0.001, 2.0), _synth(0.06, 900.0, 500.0, "tri", 0.3), 0.5))
	sounds["scrape"] = _wav(_synth(1.0, 320.0, 110.0, "saw", 0.85, 0.08, 0.7))


# ------------------------------------------------------------------ Musik

func set_medium(id: String) -> void:
	if not MEDIA.has(id):
		id = "ursuppe"
	medium = id


func set_intensity(v: float) -> void:
	target_intensity = clampf(v, 0.0, 1.0)


func toggle_music() -> bool:
	music_on = not music_on
	return music_on


func toggle_sfx() -> bool:
	sfx_on = not sfx_on
	return sfx_on


func _process(delta: float) -> void:
	if playback == null:
		return
	intensity = lerpf(intensity, target_intensity, 1.0 - exp(-1.5 * delta))
	var frames := playback.get_frames_available()
	if frames <= 0:
		return
	var md: Dictionary = MEDIA[medium]
	var root: float = md["root"]
	var sc: Array = md["scale"]
	var beat_len: float = 60.0 / float(md["bpm"]) / 2.0
	var bright: float = md["bright"]
	var buf := PackedVector2Array()
	buf.resize(frames)
	var dt := 1.0 / RATE
	var vol := 1.0 if music_on else 0.0
	m_gain = move_toward(m_gain, 0.0 if music_mute else 1.0, frames / float(RATE) * 0.8)
	vol *= m_gain
	for i in frames:
		m_time += dt
		beat_t += dt
		if beat_t >= beat_len:
			beat_t -= beat_len
			arp_step += 1
			if m_rng.randf() < 0.55 + intensity * 0.4:
				var deg: int = sc[m_rng.randi() % sc.size()]
				var oct := 2.0 if m_rng.randf() < 0.7 else 4.0
				arp_freq = root * oct * pow(2.0, deg / 12.0)
				arp_env = 1.0
			if arp_step % 4 == 0:
				bass_env = 1.0
		# Drone: Grundton und Quinte, langsam schwebend
		m_phase[0] += root / RATE
		m_phase[1] += root * 1.5 * (1.0 + sin(m_time * 0.3) * 0.002) / RATE
		m_phase[2] += root * 0.5 / RATE
		arp_phase += arp_freq / RATE
		var drone := sin(m_phase[0] * TAU) * 0.22 + sin(m_phase[1] * TAU) * 0.13
		drone *= 0.7 + sin(m_time * 0.25) * 0.3
		var bass := sin(m_phase[2] * TAU) * bass_env * (0.25 + intensity * 0.35)
		bass_env *= 0.99985
		var tri := absf(fmod(arp_phase, 1.0) * 4.0 - 2.0) - 1.0
		var arp := (tri * (1.0 - bright) + sin(arp_phase * TAU) * bright) * arp_env * (0.12 + intensity * 0.18)
		arp_env *= 0.99975
		var s := drone + bass + arp
		lp = lerpf(lp, s, 0.25 + bright * 0.3)
		var v := lp * 0.5 * vol
		buf[i] = Vector2(v, v)
	playback.push_buffer(buf)
