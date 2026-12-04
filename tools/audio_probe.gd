extends SceneTree
## Deterministic audio capture for objective checks (levels, clipping, inter-aural
## differences, backend level matching). It does not and cannot judge perceived quality.
## Usage (Godot's movie writer records the mixed output; extract the audio track):
##   godot --path . --write-movie out.avi --fixed-fps 30 --resolution 320x180 \
##         --script tools/audio_probe.gd -- [steam|native]
## Listener stays at the spawn point. Timeline (seconds), one emitter group at a time:
##   0-1 settle, everything stopped at 1
##   1 glass rain, 6 exterior rain, 11 wind, 16 scratch, 21 thunder (8 s), 29 footsteps
## Each loop group plays for 4 s and is measured over [start+2, start+4], after a newly
## started Steam source has settled.

const GROUPS := [
	["glass", ["RainOnGlass0", "RainOnGlass1"]],
	["outside", ["RainOutside0", "RainOutside1", "RainOutside2", "RainOutside3"]],
	["wind", ["Wind0", "Wind1"]],
]

var _backend := SpatialEmitter.Backend.STEAM_AUDIO


func _init() -> void:
	if "native" in OS.get_cmdline_user_args():
		_backend = SpatialEmitter.Backend.NATIVE
	change_scene_to_file("res://src/app/main.tscn")
	_run()


func _run() -> void:
	await process_frame
	await process_frame
	# Cancel the start-up fade so every measurement window sees the master bus at 0 dB.
	for tw in get_processed_tweens():
		tw.kill()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), 0.0)
	SpatialEmitter.set_global_backend(self, _backend)
	var room := current_scene.get_node("Room")
	var scratches := room.get_node("Soundscape/GlassScratches")
	var storm := room.get_node("Storm")
	(scratches.get("_timer") as Timer).stop()
	(storm.get("_timer") as Timer).stop()
	await create_timer(1.0).timeout
	for e in get_nodes_in_group(SpatialEmitter.GROUP):
		(e as SpatialEmitter).stop()
	for g in GROUPS:
		for n in g[1]:
			(room.get_node("Soundscape/" + n) as SpatialEmitter).play()
		await create_timer(4.0).timeout
		for n in g[1]:
			(room.get_node("Soundscape/" + n) as SpatialEmitter).stop()
		await create_timer(1.0).timeout
	scratches.call("_on_timeout")
	(scratches.get("_timer") as Timer).stop()
	await create_timer(5.0).timeout
	storm.call("strike", 0.8)
	await create_timer(8.0).timeout
	var player := current_scene.get_node("Player")
	for i in range(8):
		player.call("_step")
		await create_timer(0.55).timeout
	await create_timer(1.0).timeout
	current_scene.get_node("ResonanceRuntime").call("prepare_for_shutdown")
	quit()
