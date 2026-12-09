class_name SteamAudioLifecycle
extends RefCounted
## Central Steam Audio lifecycle for swapping environments while the game runs (R001.1).
##
## Root cause of the R001 crash (phonon.dll, Embree [code]range.h[/code]: "_ext_end >=
## range<Ty>::_end"): Nexus Resonance attaches an acoustic mesh to the Steam Audio scene when
## a [code]ResonanceGeometry[/code] / [code]ResonanceDynamicGeometry[/code] node enters the
## tree (and detaches it when it leaves), and every such change immediately wakes its
## simulation worker, which commits the scene (rebuilding Embree's ray-tracing hierarchy) on
## its own thread, whether or not [code]ResonanceRuntime[/code] is ticking. An environment
## registers many meshes in one frame (the ward: 123 static + 6 door leaves) and frees them
## all in one frame, so the main thread keeps attaching or detaching meshes while the worker
## builds: Embree's primitive count changes under its builder. A debug-assert phonon build
## aborts on that assertion; a release build crashes in the builder (reproduced headless).
## The old single-level game only ever did this once, at start, before the worker had work.
##
## While the hub owns a lifecycle ([member current]), acoustic geometry never enters the tree
## directly: shared components hand it to [method attach] (and scene-authored geometry is
## taken out by [method prepare]); [method flush] then registers it one mesh at a time with
## the simulation tick suspended, waiting for the worker's commit after each, and merges an
## environment's static geometry into one mesh per acoustic material (7 commits instead of
## 123 for the ward). [method release_environment] detaches it the same way before the
## environment is freed. Memory modules take no part in any of this. Without a lifecycle
## (the old single-level scene) [method attach] adds the geometry immediately, as before.

## How long the worker's timings must stay unchanged before it counts as idle (s).
const IDLE_WINDOW := 0.3
## Upper bound on waiting for the worker to go idle (s).
const MAX_WAIT := 3.0
## Upper bound on waiting for one commit after a geometry change (s).
const COMMIT_WAIT := 0.6
const GEOMETRY_CLASSES := ["ResonanceGeometry", "ResonanceDynamicGeometry", "ResonanceStaticGeometry"]

## The hub's lifecycle while it exists; null otherwise (immediate registration).
static var current: SteamAudioLifecycle

var runtime: Node
var suspended := false
var _server: Object
var _queue: Array = []          # [parent Node3D, geometry Node3D] not yet in the tree
var _owned: Dictionary = {}     # environment instance id -> Array of registered geometry nodes


func _init(resonance_runtime: Node) -> void:
	runtime = resonance_runtime
	if Engine.has_singleton("ResonanceServer"):
		_server = Engine.get_singleton("ResonanceServer")


func active() -> bool:
	return runtime != null and is_instance_valid(runtime) and _server != null \
		and bool(_server.call("is_initialized"))


static func is_geometry(n: Node) -> bool:
	return GEOMETRY_CLASSES.has(n.get_class())


## Shared components add acoustic geometry through this ([HospitalRoom], [Door]).
static func attach(parent: Node3D, geometry: Node3D) -> void:
	if current == null:
		parent.add_child(geometry)
	else:
		current._queue.append([parent, geometry])


## Takes scene-authored acoustic geometry out of [param env] before it enters the tree.
func prepare(env: Node) -> void:
	for n in env.find_children("*", "", true, false):
		if is_geometry(n) and n.get_parent():
			var parent := n.get_parent() as Node3D
			parent.remove_child(n)
			_queue.append([parent, n])


## Stops the simulation tick and returns once the worker thread is idle.
func suspend(tree: SceneTree) -> void:
	if suspended:
		return
	suspended = true
	if not active():
		return
	runtime.process_mode = Node.PROCESS_MODE_DISABLED
	# (playing sources still wake the worker for light direct passes; only reflection
	# passes and commits matter here)
	var last := _heavy_snapshot()
	var stable_since := Time.get_ticks_msec()
	var start := stable_since
	while true:
		await tree.process_frame
		var now := Time.get_ticks_msec()
		var snap := _heavy_snapshot()
		if snap != last:
			last = snap
			stable_since = now
		elif now - stable_since >= int(IDLE_WINDOW * 1000.0):
			return
		if now - start >= int(MAX_WAIT * 1000.0):
			push_warning("SteamAudioLifecycle: simulation worker still busy after %.1f s" % MAX_WAIT)
			return


## Registers the queued geometry of [param env] (now in the tree), one commit at a time.
## Call between [method suspend] and [method resume].
func flush(tree: SceneTree, env: Node3D) -> void:
	var pending := _queue
	_queue = []
	if env == null or not is_instance_valid(env) or not env.is_inside_tree():
		for e in pending:
			if is_instance_valid(e[1]):
				(e[1] as Node).free()
		return
	var by_material: Dictionary = {}        # material -> Array of MeshInstance3D
	var singles: Array = []                 # [parent, geometry]
	for e in pending:
		var parent: Node3D = e[0]
		var geo: Node3D = e[1]
		if not is_instance_valid(geo):
			continue
		if not is_instance_valid(parent) or not parent.is_inside_tree():
			geo.free()
			continue
		var mergeable := parent is MeshInstance3D and not bool(geo.get("dynamic")) \
			and geo.get("geometry_override") == null and geo.get("mesh_asset") == null \
			and geo.get("material") != null
		if mergeable:
			var mat: Resource = geo.get("material")
			if not by_material.has(mat):
				by_material[mat] = []
			by_material[mat].append(parent)
			geo.free()
		else:
			singles.append(e)
	var owned: Array = _owned.get(env.get_instance_id(), [])
	var to_env := env.global_transform.affine_inverse()
	for mat in by_material:
		var mesh := _merge(by_material[mat], to_env)
		if mesh == null:
			continue
		var geo: Node3D = ClassDB.instantiate("ResonanceGeometry")
		geo.name = "Acoustic_" + (mat.resource_path.get_file().get_basename() if mat.resource_path != "" else "material")
		geo.set("geometry_override", mesh)
		geo.set("material", mat)
		singles.append([env, geo])
	for e in singles:
		var before := _worker_snapshot()
		(e[0] as Node).add_child(e[1])
		owned.append(e[1])
		await _commit(tree, before)
	_owned[env.get_instance_id()] = owned


## Detaches [param env]'s acoustic geometry one commit at a time, releases its Steam Audio
## sources and frees it. Call between [method suspend] and [method resume].
func release_environment(tree: SceneTree, env: Node) -> void:
	if env == null or not is_instance_valid(env):
		return
	var geos: Array = _owned.get(env.get_instance_id(), [])
	_owned.erase(env.get_instance_id())
	for n in env.find_children("*", "", true, false):
		if is_geometry(n) and not geos.has(n):
			geos.append(n)
	geos.reverse()
	for g in geos:
		if is_instance_valid(g) and g.get_parent():
			var before := _worker_snapshot()
			g.get_parent().remove_child(g)
			g.queue_free()
			await _commit(tree, before)
	SpatialEmitter.release_all_steam(env)
	await tree.physics_frame
	await tree.physics_frame
	if env.get_parent():
		env.get_parent().remove_child(env)
	env.queue_free()
	await tree.process_frame
	await tree.process_frame


## Restarts the tick: the next worker pass simulates the new environment.
func resume(tree: SceneTree) -> void:
	if not suspended:
		return
	await tree.process_frame
	suspended = false
	if runtime and is_instance_valid(runtime):
		runtime.process_mode = Node.PROCESS_MODE_INHERIT


func pending() -> int:
	return _queue.size()


## Number of acoustic geometry nodes registered for [param env] through [method flush].
func registered(env: Node) -> int:
	return _owned.get(env.get_instance_id(), []).size() if env else 0


## Waits until the worker has committed the geometry change made after [param before] was
## taken: a pass that reports a commit, or two completed passes (the first may have been in
## flight already), or [constant COMMIT_WAIT].
func _commit(tree: SceneTree, before: String) -> void:
	if not active():
		return
	var start := Time.get_ticks_msec()
	var last := before
	var passes := 0
	while Time.get_ticks_msec() - start < int(COMMIT_WAIT * 1000.0):
		await tree.process_frame
		var t: Dictionary = _server.call("get_simulation_worker_timing")
		if int(t.get("us_scene_graph_commit", 0)) > 0 or int(t.get("us_simulator_commit", 0)) > 0:
			return
		var s := str(t)
		if s != last:
			last = s
			passes += 1
			if passes >= 2:
				return


## One triangle mesh, in [param to_env] space, of every surface of [param meshes]; drops
## non-finite and degenerate triangles.
static func _merge(meshes: Array, to_env: Transform3D) -> ArrayMesh:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	for mi in meshes:
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		var xf: Transform3D = to_env * (mi as MeshInstance3D).global_transform
		for s in m.get_surface_count():
			if m is ArrayMesh and (m as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr := m.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ind: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if ind.is_empty():
				ind.resize(v.size())
				for i in v.size():
					ind[i] = i
			var base := verts.size()
			for p in v:
				verts.append(xf * p)
			for t in range(0, ind.size() - 2, 3):
				var a := verts[base + ind[t]]
				var b := verts[base + ind[t + 1]]
				var c := verts[base + ind[t + 2]]
				if not (a.is_finite() and b.is_finite() and c.is_finite()):
					continue
				if (b - a).cross(c - a).length_squared() < 1e-12:
					continue
				idx.append(base + ind[t])
				idx.append(base + ind[t + 1])
				idx.append(base + ind[t + 2])
	if idx.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func _heavy_snapshot() -> String:
	if _server == null:
		return ""
	var t: Dictionary = _server.call("get_simulation_worker_timing")
	return "%s|%s|%s|%s" % [t.get("reflection_passes"), t.get("us_scene_graph_commit"),
		t.get("us_simulator_commit"), t.get("us_dynamic_instanced_apply")]


func _worker_snapshot() -> String:
	return str(_server.call("get_simulation_worker_timing")) if _server else ""
