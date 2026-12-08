extends GutTest
## Operation 008 (the Other Presence): the voice processing and the entity's hearing,
## fear and voice in the shipped scene. Basic checks only; the behaviour is tuned by playing.

var _main: Node
var _op: OtherPresence


func before_all() -> void:
	_main = load("res://src/app/main.tscn").instantiate()
	add_child(_main)
	await wait_seconds(1.0)
	_op = OtherPresence.of(get_tree())
	_op._spawn()


func after_all() -> void:
	await _main.shutdown_audio()
	_main.queue_free()
	await wait_process_frames(3)


func test_every_line_resolves_in_every_delivery() -> void:
	for line in OtherPresence.LINES:
		var files: Array = OtherPresence.LINE_FILES[line]
		assert_false(AssetResolver.shared().get_audio_set(files[0]).is_empty(), files[0])
		for t in range(1, 4):
			var n: String = String(files[1]) + OtherPresence.TIER_SUFFIX[t]
			assert_false(AssetResolver.shared().get_audio_set(n).is_empty(), n)


func test_render_adds_static_around_the_voice_and_stays_below_full_scale() -> void:
	var src := PresenceVoiceFX.decode(AssetResolver.shared().get_audio_set("01_Anyone_there_Uneasy")[0])
	assert_gt(src.size(), 1000)
	var rate := PresenceVoiceFX.work_rate()
	for p in 3:
		var params := PresenceVoiceFX.profile(p)
		var out := PresenceVoiceFX.render(src, rate, params, 7)
		var peak := 0.0
		for x in out:
			peak = maxf(peak, absf(x))
		assert_almost_eq(peak, 0.89, 0.02, "peak, profile %d" % p)
		# lead-in and tail of static make the line longer than the speech
		assert_gt(out.size(), src.size() / 2 + int(params["lead_in"] * 0.7 * rate), "length, profile %d" % p)


func test_profiles_get_progressively_stronger() -> void:
	var a := PresenceVoiceFX.profile(PresenceVoiceFX.Profile.HUMAN)
	var b := PresenceVoiceFX.profile(PresenceVoiceFX.Profile.UNSETTLING)
	var c := PresenceVoiceFX.profile(PresenceVoiceFX.Profile.CORRUPTED)
	for k in ["low_cut", "resonance", "distortion", "static", "instability"]:
		assert_true(a[k] < b[k] and b[k] < c[k], k)
	assert_true(a["high_cut"] > b["high_cut"] and b["high_cut"] > c["high_cut"])


func test_hears_by_distance_and_bolts_from_a_sound_beside_it() -> void:
	var nav := _op._nav
	_op.teleport("C2")
	var got := []
	var cb := func(_at, what, _c): got.append(what)
	_op.heard.connect(cb)
	_op.hear(nav.waypoints["C7"] + Vector3.UP, 0.05, "footstep")
	assert_eq(got.size(), 0, "a faint step far away is not heard")
	_op.hear(nav.waypoints["C4"] + Vector3.UP, OtherPresence.LOUDNESS["door"], "door")
	assert_eq(got, ["door"])
	assert_eq(_op.state, OtherPresence.State.LISTEN)
	_op.teleport("C3")
	var before := _op.anxiety
	_op.hear(_op.global_position + Vector3(1.0, 1.0, 0.0), 0.5, "object")
	assert_eq(_op.state, OtherPresence.State.FLEE)
	assert_gt(_op.anxiety, before)
	_op.heard.disconnect(cb)


func test_anxiety_picks_the_delivery() -> void:
	_op.tier_override = -1
	_op.anxiety = 0.1
	assert_eq(_op.tier(), OtherPresence.Tier.CALM)
	_op.anxiety = 0.9
	assert_eq(_op.tier(), OtherPresence.Tier.PANICKED)


func test_a_forced_line_is_spoken_from_where_it_is() -> void:
	_op.teleport("C1")
	var spoken := []
	var cb := func(l, _t): spoken.append(l)
	_op.spoke.connect(cb)
	var t0 := Time.get_ticks_msec()
	# a line of its own still being rendered drops a forced one: let it finish first
	while _op._job >= 0 and Time.get_ticks_msec() - t0 < 8000:
		await wait_process_frames(1)
	_op.say("where_are_you", OtherPresence.Tier.FRIGHTENED)
	t0 = Time.get_ticks_msec()
	# (it may also speak a line of its own first, e.g. frightened by the previous test)
	while not spoken.has("where_are_you") and Time.get_ticks_msec() - t0 < 8000:
		await wait_process_frames(1)
	assert_has(spoken, "where_are_you")
	assert_true(_op._voice.is_playing())
	assert_almost_eq(_op._voice.global_position.y, _op.global_position.y + OtherPresence.HEAD_HEIGHT, 0.01)
	_op.spoke.disconnect(cb)
	_op._voice.stop()
