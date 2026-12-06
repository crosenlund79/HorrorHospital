extends GutTest
## LaughEnvelope (Carnival Window): the close-up laugh is built from the unmodified
## recording with a restrained start, an escalation that peaks before the end, a
## full-intensity hold and a dead stop without a click, never above its ceiling.
## Whether it sounds right is for playtesting.

const SRC := "carnival_mannequin_laugh"


func _source() -> AudioStreamWAV:
	var set := AssetResolver.shared().get_audio_set(SRC)
	return set[0] as AudioStreamWAV if not set.is_empty() else null


func _peak(e: LaughEnvelope, t0: float, t1: float) -> float:
	var d := e.stream.data
	var rate := float(e.stream.mix_rate)
	var p := 0.0
	for i in range(int(t0 * rate), mini(int(t1 * rate), d.size() / 2)):
		p = maxf(p, absf(d.decode_s16(i * 2) / 32768.0))
	return p


func test_source_is_readable_pcm() -> void:
	var src := _source()
	assert_not_null(src, "the laugh is delivered")
	if src:
		assert_eq(src.format, AudioStreamWAV.FORMAT_16_BITS, "imported uncompressed (compress/mode=0)")


func test_default_envelope_peaks_before_the_cut_and_stops_cleanly() -> void:
	var src := _source()
	if src == null:
		pending("laugh not delivered")
		return
	var e := LaughEnvelope.new(LaughEnvelope.LAUGH_DEFAULTS)
	assert_true(e.build(src))
	assert_almost_eq(e.peak_time, 0.8, 0.001)
	assert_almost_eq(e.cut_time, 1.4, 0.005, "cut on a zero crossing near the planned time")
	assert_lt(e.peak_time + 0.4, e.cut_time, "a full-intensity hold before the cut")
	assert_almost_eq(e.stream.get_length(), e.cut_time + LaughEnvelope.EDGE_SECONDS, 0.002, "no tail after the cut")
	var ceiling := db_to_linear(e.ceiling_db)
	assert_lt(_peak(e, 0.0, 2.0), ceiling + 0.001, "never above the ceiling")
	assert_lt(_peak(e, 0.0, 0.5), _peak(e, e.peak_time, e.cut_time) * 0.6, "restrained before the escalation")
	var last := absf(e.stream.data.decode_s16(e.stream.data.size() - 2) / 32768.0)
	assert_lt(last, 0.01, "the last sample is (near) silent: no click")


func test_single_take_and_horn_variants_build() -> void:
	var src := _source()
	if src == null:
		pending("laugh not delivered")
		return
	var one := LaughEnvelope.new({"repeats": 1})
	assert_true(one.build(src))
	assert_lt(one.peak_time, one.cut_time)
	var horn_set := AssetResolver.shared().get_audio_set("carnival_mannequin_horn")
	if not horn_set.is_empty():
		var h := LaughEnvelope.new(LaughEnvelope.HORN_DEFAULTS)
		assert_true(h.build(horn_set[0]))
		assert_lt(h.peak_time, h.cut_time)
