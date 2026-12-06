class_name LaughEnvelope
extends RefCounted
## Builds the close-up laugh of the Carnival Window mannequin as one stream, shaped
## sample by sample: the recording (pitch and speed untouched) is played [member repeats]
## times back to back from [member clip_start] every [member period] seconds, under a
## volume envelope that starts restrained, escalates quickly and holds full intensity,
## then stops dead at [member cut_at] (a 6 ms raised-cosine edge on a zero crossing, so
## there is no click and no tail). The source file is never changed.
##
## Times are seconds on the built stream's own clock (0 = its first sample).
##
##   level (dB)
##     0 |                       ______________
##       |                      /              |
##   mid |   ________ ________ /                |
## floor |__/                                    |  cut
##       0        escalate_at  peak_time   cut_at

## Default shape for carnival_mannequin_laugh.wav (0.61 s: a short "ha" at 0.03-0.15 s,
## a dip, the main sustained burst 0.20-0.48 s, decay to silence by 0.53 s).
const LAUGH_DEFAULTS := {
	"repeats": 3, "clip_start": 0.02, "period": 0.47, "floor_db": -11.0, "mid_db": -8.0,
	"escalate_at": -1.0, "escalate_time": 0.15, "cut_at": -1.0, "ceiling_db": -1.0,
}
## The experimental horn (carnival_mannequin_horn.wav: full blast 0.05-0.37 s, then decay).
const HORN_DEFAULTS := {
	"repeats": 1, "clip_start": 0.02, "period": 0.0, "floor_db": -9.0, "mid_db": -9.0,
	"escalate_at": 0.08, "escalate_time": 0.05, "cut_at": 0.34, "ceiling_db": -1.0,
}
const EDGE_SECONDS := 0.006

var repeats := 3
var clip_start := 0.02
var period := 0.47
var floor_db := -11.0
var mid_db := -8.0
## < 0: derived from the recording (the main burst of the next-to-last repeat).
var escalate_at := -1.0
var escalate_time := 0.15
## < 0: derived (just before the last repeat's natural decay).
var cut_at := -1.0
var ceiling_db := -1.0

## Results of [method build].
var stream: AudioStreamWAV
var peak_time := 0.0          ## full intensity is reached here
var cut_time := 0.0           ## the sound stops here (the stream ends EDGE_SECONDS later)


func _init(params := {}) -> void:
	for k in params:
		set(k, params[k])


## Shapes [param src] (16-bit PCM). Returns false (and leaves [member stream] null) when
## the source cannot be read.
func build(src: AudioStream) -> bool:
	var pcm := _samples(src)
	if pcm.is_empty():
		return false
	var rate := float((src as AudioStreamWAV).mix_rate)
	var reps := maxi(repeats, 1)
	var per := period if period > 0.0 else pcm.size() / rate
	var esc := escalate_at
	if esc < 0.0:
		esc = 0.18 if reps < 2 else (reps - 2) * per + 0.18
	var cut := cut_at
	if cut < 0.0:
		cut = (reps - 1) * per + 0.46
	# end on a zero crossing near the planned cut (within 4 ms), then a short cosine edge
	var start_i := int(clip_start * rate)
	var n_cut := int(cut * rate)
	var mixed := PackedFloat32Array()
	mixed.resize(n_cut + int(0.01 * rate))
	for k in reps:
		var off := int(k * per * rate)
		for i in range(start_i, pcm.size()):
			var j := off + i - start_i
			if j >= mixed.size():
				break
			mixed[j] += pcm[i]
	n_cut = _zero_crossing(mixed, n_cut, int(0.004 * rate))
	var edge := int(EDGE_SECONDS * rate)
	var total := n_cut + edge
	var out := PackedFloat32Array()
	out.resize(total)
	var peak := 0.0
	for j in total:
		var t := j / rate
		var g := db_to_linear(_level_db(t, esc))
		if j >= n_cut:
			g *= 0.5 + 0.5 * cos(PI * float(j - n_cut) / edge)
		out[j] = mixed[j] * g
		peak = maxf(peak, absf(out[j]))
	if peak <= 0.0:
		return false
	var norm := db_to_linear(ceiling_db) / peak
	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for j in total:
		bytes.encode_s16(j * 2, clampi(int(round(out[j] * norm * 32767.0)), -32768, 32767))
	stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = int(rate)
	stream.stereo = false
	stream.data = bytes
	peak_time = esc + escalate_time
	cut_time = n_cut / rate
	return true


## The envelope level (dB, 0 = full) at [param t] seconds.
func _level_db(t: float, esc: float) -> float:
	if t < esc:
		# restrained, creeping up a little towards the escalation
		return lerpf(floor_db, mid_db, smoothstep(0.0, maxf(esc, 0.001), t))
	if t < esc + escalate_time:
		var k := (t - esc) / maxf(escalate_time, 0.001)
		return lerpf(mid_db, 0.0, k * k * (3.0 - 2.0 * k))
	return 0.0


static func _zero_crossing(a: PackedFloat32Array, at: int, radius: int) -> int:
	var best := at
	var best_d := radius + 1
	for j in range(maxi(at - radius, 1), mini(at + radius, a.size())):
		if (a[j - 1] <= 0.0) != (a[j] <= 0.0) and absi(j - at) < best_d:
			best = j
			best_d = absi(j - at)
	return best


## Mono float samples of a 16-bit PCM stream (empty when it is not one).
static func _samples(src: AudioStream) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var w := src as AudioStreamWAV
	if w == null or w.format != AudioStreamWAV.FORMAT_16_BITS:
		if src != null:
			push_warning("LaughEnvelope: %s is not 16-bit PCM (check its import: compress/mode=0)" % src.resource_path)
		return out
	var data := w.data
	var ch := 2 if w.stereo else 1
	var frames := data.size() / (2 * ch)
	out.resize(frames)
	for i in frames:
		var s := 0.0
		for c in ch:
			s += data.decode_s16((i * ch + c) * 2) / 32768.0
		out[i] = s / ch
	return out
