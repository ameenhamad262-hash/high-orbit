extends Node
## sfx.gd - sound effects. There are no sound files: every sound is worked out sample by sample when the game starts
## (noise, sine waves, filters and envelopes), then played from a pool of players.
## Real space is silent, so this is "film" sound: things further from the camera are quieter.
## K switches the sound on and off.

const RATE := 22050
const POOL := 32

var streams := {}
var players: Array = []
var engine_player: AudioStreamPlayer
var last_start := {}                   # sound name -> tick it last started (so rapid fire does not pile up)
var muted := false
var _noise := RandomNumberGenerator.new()

# name: [base loudness dB, distance where it starts to get quieter, fewest ticks between two starts, most at once]
const SET := {
	"missile": [-6.0, 1500.0, 2, 5], "boom_s": [-6.0, 2500.0, 2, 6], "boom_m": [-3.0, 4000.0, 3, 5],
	"boom_l": [0.0, 7000.0, 6, 4], "nuke": [3.0, 12000.0, 20, 2], "charge": [-3.0, 3000.0, 30, 1],
	"cannon": [3.0, 6000.0, 30, 2], "rail": [-4.0, 2500.0, 2, 4], "broadside": [-4.0, 2500.0, 4, 4],
	"pd": [-9.0, 1500.0, 15, 2], "laser": [-12.0, 900.0, 4, 3], "shield": [-6.0, 3000.0, 6, 3],
	"plasma": [-8.0, 3000.0, 5, 3], "jump": [-2.0, 15000.0, 8, 3], "door": [-12.0, 900.0, 4, 2],
	"beam": [-4.0, 9000.0, 20, 2], "alarm": [-10.0, 100000.0, 90, 1],
}


func build() -> void:
	_noise.seed = 7
	var t0 := Time.get_ticks_msec()
	streams["missile"] = _wav(_missile())
	streams["boom_s"] = _wav(_boom(1.0, 0.25, 6.0, 55.0, 0.0))
	streams["boom_m"] = _wav(_boom(2.2, 0.12, 2.5, 42.0, 0.004))
	streams["boom_l"] = _wav(_boom(4.5, 0.05, 0.9, 32.0, 0.006))
	streams["nuke"] = _wav(_boom(6.5, 0.035, 0.55, 24.0, 0.01))
	streams["charge"] = _wav(_charge())
	streams["cannon"] = _wav(_cannon())
	streams["rail"] = _wav(_rail())
	streams["broadside"] = _wav(_broadside())
	streams["pd"] = _wav(_pd())
	streams["laser"] = _wav(_laser())
	streams["shield"] = _wav(_shield())
	streams["plasma"] = _wav(_plasma())
	streams["jump"] = _wav(_jump())
	streams["door"] = _wav(_door())
	streams["beam"] = _wav(_beam())
	streams["alarm"] = _wav(_alarm())
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	engine_player = AudioStreamPlayer.new()
	engine_player.stream = _wav(_engine(), true)
	engine_player.volume_db = -20.0
	add_child(engine_player)
	engine_player.play()
	print("Sounds made in ", Time.get_ticks_msec() - t0, " ms")


## play a sound heard from `at` (world space); vol = extra loudness in dB, pitch = playback speed
func play_at(name: String, at: Vector3, vol: float = 0.0, pitch: float = 1.0) -> void:
	if muted or not streams.has(name):
		return
	var s: Array = SET[name]
	if G.tick - last_start.get(name, -999) < s[2]:
		return
	var d: float = at.distance_to(G.cam.global_position)
	var db: float = s[0] + vol - 20.0 * log(maxf(1.0, d / s[1])) / log(10.0)
	if db < -40.0:
		return
	var busy := 0
	var free_p: AudioStreamPlayer = null
	for p: AudioStreamPlayer in players:
		if p.playing:
			if p.stream == streams[name]:
				busy += 1
		elif free_p == null:
			free_p = p
	if busy >= s[3] or free_p == null:
		return
	last_start[name] = G.tick
	free_p.stream = streams[name]
	free_p.volume_db = db
	free_p.pitch_scale = pitch * randf_range(0.94, 1.06)
	free_p.play()


## the engine hum follows the throttle and the distance to the stern of the ship we command (silent when it is dead)
func step() -> void:
	var war = G.war
	var d: float = war.lw(Vector3(0, 0, -520)).distance_to(G.cam.global_position)
	var db: float = -21.0 + 9.0 * war.thrust_vis - 20.0 * log(maxf(1.0, d / (1800.0 * war.ks))) / log(10.0)
	if war.variant == 1:
		db += 3.0
	engine_player.volume_db = -80.0 if muted or not war.alive or not war.present else db
	engine_player.pitch_scale = (0.85 + 0.35 * war.thrust_vis) * (0.75 if war.variant == 1 else 1.0)


func toggle() -> void:
	muted = not muted
	if muted:
		for p: AudioStreamPlayer in players:
			p.stop()
	G.main.say("Sound off" if muted else "Sound on")


# ================================================================= making the sounds
func _wav(s: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(s.size() * 2)
	for i in s.size():
		data.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w


func _n() -> float:
	return _noise.randf() * 2.0 - 1.0


## explosion: low-passed noise (lp = how dark), a falling low thump, and crackles (sparse loud clicks)
func _boom(dur: float, lp: float, decay: float, thump: float, crackle: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	var y2 := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		y += lp * (_n() - y)
		y2 += lp * 0.5 * (y - y2)
		var env := (1.0 - exp(-t * 60.0)) * exp(-t * decay)
		ph += TAU * thump * (1.0 + 1.5 * exp(-t * 4.0)) / RATE
		var low := sin(ph) * exp(-t * decay * 1.6)
		var c := 0.0
		if crackle > 0.0 and _noise.randf() < crackle * exp(-t * 1.5):
			c = _n() * 0.6
		out[i] = (y2 * 3.2 * env + low * 0.6 + c) * 0.8
	return out


func _missile() -> PackedFloat32Array:              # a rushing whoosh with a thump at the start
	var dur := 1.4
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var cut := 0.35 * exp(-t * 1.6) + 0.04
		y += cut * (_n() - y)
		ph += TAU * 70.0 / RATE
		var env := minf(1.0, t / 0.04) * exp(-t * 2.2)
		out[i] = y * 1.8 * env + sin(ph) * exp(-t * 14.0) * 0.7
	return out


func _charge() -> PackedFloat32Array:               # a rising whine with a throb that speeds up (100 frames)
	var dur := 100.0 / 60.0
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / dur
		var f := 70.0 + 560.0 * pow(k, 1.6)
		ph += TAU * f / RATE
		var trem := 1.0 + 0.35 * sin(TAU * (6.0 + 24.0 * k) * t)
		y += 0.3 * (_n() - y)
		var tone := sin(ph) + 0.45 * sin(ph * 2.0) + 0.2 * sin(ph * 3.0)
		out[i] = (tone * 0.32 * trem + y * 0.12 * k) * (0.15 + 0.85 * k) * minf(1.0, (dur - t) / 0.03)
	return out


## the hull ringing after a heavy gun fires: a few out-of-tune partials of a big steel structure
func _clang(t: float, f: float, decay: float) -> float:
	return (sin(TAU * f * t) * 0.5 + sin(TAU * f * 1.53 * t) * 0.3 + sin(TAU * f * 2.37 * t) * 0.2
		+ sin(TAU * f * 3.11 * t) * 0.12) * exp(-t * decay)


func _cannon() -> PackedFloat32Array:               # the main gun: a huge thump, a sharp crack, the hull ringing, a long rumble
	var dur := 3.6
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var lo := 0.0
	var rum := 0.0
	var rum2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 30.0 + 120.0 * exp(-t * 7.0)
		ph += TAU * f / RATE
		var x := _n()
		lo += 0.25 * (x - lo)
		rum += 0.03 * (x - rum)
		rum2 += 0.5 * (rum - rum2) * 0.1
		var crack := (x - lo) * exp(-t * 32.0)
		out[i] = (sin(ph) * exp(-t * 2.2) * 0.95 + crack * 0.8 + _clang(t, 61.0, 2.8) * 0.35
			+ rum * 2.8 * (1.0 - exp(-t * 18.0)) * exp(-t * 0.9) + rum2 * 6.0 * exp(-t * 0.7))
	return out


func _rail() -> PackedFloat32Array:                 # an electric crack falling in pitch, with a metallic ring
	var dur := 0.75
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var ring := 0.0
	var lo := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * (300.0 + 2200.0 * exp(-t * 14.0)) / RATE
		ring += TAU * 930.0 / RATE
		var x := _n()
		lo += 0.4 * (x - lo)
		out[i] = (sin(ph) * exp(-t * 8.0) * 0.5 + (x - lo) * exp(-t * 22.0) * 0.6 + sin(ring) * exp(-t * 5.0) * 0.12
			+ sin(TAU * (42.0 + 40.0 * exp(-t * 10.0)) * t) * exp(-t * 6.0) * 0.6 + _clang(t, 88.0, 5.0) * 0.2)
	return out


func _broadside() -> PackedFloat32Array:            # two barrels, 70 ms apart: a deep blast each, the mount ringing, a roll
	var dur := 1.8
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for shot in 2:
		var t0 := shot * 0.07
		var ph := 0.0
		var y := 0.0
		var lo := 0.0
		for i in n:
			var t := float(i) / RATE - t0
			if t < 0.0:
				continue
			ph += TAU * (38.0 + 85.0 * exp(-t * 11.0)) / RATE
			var x := _n()
			y += 0.12 * (x - y)
			lo += 0.35 * (x - lo)
			out[i] += (sin(ph) * exp(-t * 5.5) * 0.75 + (x - lo) * exp(-t * 40.0) * 0.55 + y * 2.4 * exp(-t * 3.2)
				+ _clang(t, 118.0, 7.0) * 0.18) * (1.0 if shot == 0 else 0.8)
	var r := 0.0
	for i in n:                                     # the low roll that follows, like distant thunder
		var t := float(i) / RATE
		r += 0.02 * (_n() - r)
		out[i] = out[i] * 0.62 + r * 4.0 * (1.0 - exp(-t * 6.0)) * exp(-t * 1.6)
	return out


## a quarter-second burst of the point-defence rotary guns: 70 rounds a second blur into a hard growl, each round a
## low punch with a crack on top, over the whine of the barrels spinning (played back to back while they fire)
func _pd() -> PackedFloat32Array:
	var dur := 0.3
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lo := 0.0
	var body := 0.0
	var rate := 70.0
	for i in n:
		var t := float(i) / RATE
		var k := fmod(t * rate, 1.0) / rate               # time since the last round
		var x := _n()
		lo += 0.45 * (x - lo)
		body += 0.08 * (x - body)
		var round_ := sin(TAU * (95.0 + 260.0 * exp(-k * 160.0)) * k) * exp(-k * 120.0) * 0.8
		var crack := (x - lo) * exp(-k * 420.0) * 0.55
		var whine := sin(TAU * 410.0 * t + sin(TAU * 7.0 * t) * 2.0) * 0.05
		var edge := minf(1.0, t / 0.01) * minf(1.0, (dur - t) / 0.03)
		out[i] = (round_ + crack + body * 2.2 * exp(-k * 60.0) + whine) * edge * 0.8
	return out


func _laser() -> PackedFloat32Array:                # a heavy laser: a hard electric snap, a sizzle, and a deep hum falling away
	var dur := 0.55
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var hp := 0.0
	var lo := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * (520.0 - 380.0 * minf(1.0, t / 0.25)) / RATE
		hp += TAU * (70.0 + 30.0 * exp(-t * 8.0)) / RATE
		var x := _n()
		lo += 0.6 * (x - lo)
		var sizzle := (x - lo) * (0.5 + 0.5 * sin(TAU * 90.0 * t)) * exp(-t * 9.0)
		out[i] = (sin(ph) * 0.25 * exp(-t * 7.0) + sizzle * 0.45 + sin(hp) * 0.5 * exp(-t * 5.0)
			+ x * exp(-t * 300.0) * 0.6) * minf(1.0, t / 0.002)
	return out


func _shield() -> PackedFloat32Array:               # a shimmering hum: several tones that wobble, fading
	var dur := 1.0
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var fs := [310.0, 467.0, 702.0, 1050.0]
	var ph := [0.0, 0.0, 0.0, 0.0]
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for k in 4:
			ph[k] += TAU * fs[k] * (1.0 + 0.02 * sin(TAU * (5.0 + k) * t)) / RATE
			s += sin(ph[k]) / (k + 1.5)
		y += 0.5 * (_n() - y)
		out[i] = (s * 0.45 + y * 0.15 * exp(-t * 10.0)) * exp(-t * 3.5) * minf(1.0, t / 0.01)
	return out


func _plasma() -> PackedFloat32Array:               # alien plasma leaving its ship: a wobbling, bubbling whoosh
	var dur := 0.9
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 160.0 + 90.0 * sin(TAU * 13.0 * t) + 220.0 * exp(-t * 5.0)
		ph += TAU * f / RATE
		y += 0.12 * (_n() - y)
		out[i] = (sin(ph) * 0.5 + y * 1.5) * minf(1.0, t / 0.05) * exp(-t * 3.2)
	return out


func _jump() -> PackedFloat32Array:                 # dropping out of hyperspace: a rising rush, then a deep boom
	var dur := 2.6
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		y += (0.02 + 0.2 * clampf(t / 0.6, 0.0, 1.0)) * (_n() - y)
		var swell := pow(clampf(t / 0.6, 0.0, 1.0), 2.0) if t < 0.6 else exp(-(t - 0.6) * 2.5)
		var bt := maxf(0.0, t - 0.6)
		ph += TAU * (28.0 + 60.0 * exp(-bt * 3.0)) / RATE
		var boom := sin(ph) * exp(-bt * 1.8) if t >= 0.6 else 0.0
		out[i] = y * 2.2 * swell + boom * 0.8
	return out


func _door() -> PackedFloat32Array:                 # blast doors unlocking: two heavy clunks
	var dur := 0.4
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += 0.25 * (_n() - y)
		var a := exp(-t * 35.0) + 0.7 * exp(-maxf(0.0, t - 0.14) * 35.0) * (1.0 if t >= 0.14 else 0.0)
		out[i] = (y * 1.5 + sin(TAU * 170.0 * t) * 0.5) * a
	return out


## the alien beam: a deep, tearing roar - a buzzing saw tone that wavers, with crackling noise riding on it
func _beam() -> PackedFloat32Array:
	var dur := 1.9
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	var y := 0.0
	var lo := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 58.0 + 6.0 * sin(TAU * 7.0 * t) + 25.0 * exp(-t * 6.0)
		ph += f / RATE
		ph2 += f * 1.51 / RATE
		var saw := 2.0 * (ph - floorf(ph)) - 1.0
		var saw2 := 2.0 * (ph2 - floorf(ph2)) - 1.0
		var x := _n()
		lo += 0.08 * (x - lo)
		y += 0.5 * (x - y)
		var crackle := (x - y) * (1.0 if _noise.randf() < 0.08 else 0.2)
		var env := minf(1.0, t / 0.06) * minf(1.0, (dur - t) / 0.4)
		out[i] = (saw * 0.35 + saw2 * 0.18 + lo * 1.8 + crackle * 0.25) * env * 0.8
	return out


## a ship's alarm: two tones, high and low, three times
func _alarm() -> PackedFloat32Array:
	var dur := 1.5
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var part := fmod(t, 0.5)
		var f := 880.0 if part < 0.25 else 660.0
		ph += TAU * f / RATE
		var sq := clampf(sin(ph) * 3.0, -1.0, 1.0)
		var env := minf(1.0, part / 0.01) * minf(1.0, (0.25 - fmod(part, 0.25)) / 0.02)
		out[i] = sq * 0.32 * env
	return out


## the engines: a deep rumble made of many low tones; each one fits a whole number of times into 2 seconds,
## so the sound loops without a click
func _engine() -> PackedFloat32Array:
	var dur := 2.0
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var parts: Array = []
	for k in 14:
		parts.append([(40.0 + _noise.randf() * 150.0) * 2.0, _noise.randf() * TAU, 1.0 / (1.0 + k * 0.25)])
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for p in parts:
			s += sin(TAU * floor(p[0]) * 0.5 * t + p[1]) * p[2]
		s *= 1.0 + 0.2 * sin(TAU * 1.5 * t)
		out[i] = s * 0.09
	return out


func shut_down() -> void:                        # stop everything so nothing is left playing when the game closes
	for p: AudioStreamPlayer in players:
		p.stop()
		p.stream = null
	engine_player.stop()
	engine_player.stream = null
	streams.clear()
