extends Node
## 暖燈雙人小館程序化柔和音效（Autoload: CozyAudio）
## 免外部音檔，使用 AudioStreamGenerator 即時合成溫暖木質／銅鈴／愛心音效。

const SAMPLE_RATE := 22050.0

var muted: bool = false
var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _active_notes: Array[Dictionary] = []


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = SAMPLE_RATE
	gen.buffer_length = 0.15
	_player.stream = gen
	_player.volume_db = -6.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

	# 自動監聽 EventBus 播放柔和回饋音效
	EventBus.order_served.connect(func(_c, _r, _p, _t): play_coin())
	EventBus.player_emoted.connect(func(_pid, _eid): play_heart())
	EventBus.perk_selected.connect(func(_pid): play_perk())
	EventBus.furniture_changed.connect(func(_a, _d): play_place())
	EventBus.day_phase_changed.connect(func(ph, _d):
		if ph == "OPEN" or ph == "SUMMARY":
			play_ding())


func toggle_mute() -> bool:
	muted = not muted
	return muted


func play_pickup() -> void:
	_add_tone(440.0, 580.0, 0.08, 0.14)


func play_place() -> void:
	_add_tone(340.0, 240.0, 0.08, 0.14)


func play_ding() -> void:
	_add_tone(880.0, 880.0, 0.32, 0.14)
	_add_tone(1320.0, 1320.0, 0.38, 0.1, 0.06)


func play_coin() -> void:
	_add_tone(987.0, 987.0, 0.14, 0.14)
	_add_tone(1318.0, 1318.0, 0.24, 0.14, 0.08)


func play_heart() -> void:
	_add_tone(523.25, 659.25, 0.15, 0.13)
	_add_tone(659.25, 783.99, 0.2, 0.13, 0.09)


func play_perk() -> void:
	var notes := [523.25, 659.25, 783.99, 1046.5]
	for i in range(notes.size()):
		_add_tone(notes[i], notes[i], 0.24, 0.13, float(i) * 0.085)


func _add_tone(f0: float, f1: float, dur: float, amp: float, delay: float = 0.0) -> void:
	if muted:
		return
	_active_notes.append({
		"f0": f0,
		"f1": f1,
		"dur": dur,
		"amp": amp,
		"delay": delay,
		"t": 0.0,
		"phase": 0.0,
	})


func _process(_delta: float) -> void:
	if _playback == null:
		return
	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var dt := 1.0 / SAMPLE_RATE
	for _i in range(frames):
		var sample := 0.0
		if not muted and not _active_notes.is_empty():
			for n_idx in range(_active_notes.size() - 1, -1, -1):
				var n: Dictionary = _active_notes[n_idx]
				if float(n["delay"]) > 0.0:
					n["delay"] = float(n["delay"]) - dt
					continue
				var t := float(n["t"])
				var dur := float(n["dur"])
				if t >= dur:
					_active_notes.remove_at(n_idx)
					continue
				var k := t / dur
				var freq := lerpf(float(n["f0"]), float(n["f1"]), k)
				var env := minf(1.0, t / 0.015) * (1.0 - k)
				var ph := float(n["phase"]) + TAU * freq * dt
				n["phase"] = ph
				n["t"] = t + dt
				sample += sin(ph) * float(n["amp"]) * env
		sample = clampf(sample, -0.7, 0.7)
		_playback.push_frame(Vector2(sample, sample))
