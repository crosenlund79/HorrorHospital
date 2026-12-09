class_name BrainLoader
extends CanvasLayer
## The transition veil and loading presentation of the Hall of Memories (R001). A black
## veil fades in and out around every scene change; only when loading actually takes a
## noticeable moment does a small stylised brain appear: a web of neural pathways in which
## one electrical impulse travels from node to node, now and then taking another route,
## with a discreet progress line fed by the real loading progress. Nothing waits on it.

const LAYER := 104
## Loading shorter than this never shows the brain.
const SHOW_AFTER := 0.22

var _veil: ColorRect
var _brain: _Brain
var progress := -1.0


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_veil = ColorRect.new()
	_veil.color = Color.BLACK
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.modulate.a = 0.0
	add_child(_veil)
	_brain = _Brain.new()
	_brain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_brain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brain.modulate.a = 0.0
	_brain.loader = self
	add_child(_brain)


func fade_out(seconds := 0.45) -> void:
	var tw := create_tween()
	tw.tween_property(_veil, "modulate:a", 1.0, seconds).set_trans(Tween.TRANS_SINE)
	await tw.finished


func fade_in(seconds := 0.6) -> void:
	hide_brain()
	var tw := create_tween()
	tw.tween_property(_veil, "modulate:a", 0.0, seconds).set_trans(Tween.TRANS_SINE)
	await tw.finished


func set_black() -> void:
	_veil.modulate.a = 1.0


func show_brain() -> void:
	if _brain.modulate.a < 1.0:
		create_tween().tween_property(_brain, "modulate:a", 1.0, 0.25)


func hide_brain() -> void:
	progress = -1.0
	create_tween().tween_property(_brain, "modulate:a", 0.0, 0.2)


func is_brain_visible() -> bool:
	return _brain.modulate.a > 0.01


class _Brain extends Control:
	var loader: BrainLoader
	var nodes: Array[Vector2] = []
	var edges: Array = []            # [a, b]
	var adj: Dictionary = {}         # node -> [edge indices]
	var _rng := RandomNumberGenerator.new()
	var _edge := 0
	var _dir := 1
	var _t := 0.0
	var _trail: Array = []           # [edge, dir, age]
	var _shown := 0.0

	func _ready() -> void:
		_rng.seed = 7
		# nodes inside a brain-like silhouette (two lobes seen from the side), unit space
		var tries := 0
		while nodes.size() < 46 and tries < 4000:
			tries += 1
			var p := Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.7, 0.7))
			if _inside(p) and nodes.all(func(q): return q.distance_to(p) > 0.17):
				nodes.append(p)
		for i in nodes.size():
			var near: Array = []
			for j in nodes.size():
				if i != j:
					near.append([nodes[i].distance_to(nodes[j]), j])
			near.sort_custom(func(a, b): return a[0] < b[0])
			for k in 3:
				var j: int = near[k][1]
				if not edges.any(func(e): return (e[0] == i and e[1] == j) or (e[0] == j and e[1] == i)):
					edges.append([i, j])
		for e in edges.size():
			for n in edges[e]:
				adj[n] = adj.get(n, []) + [e]
		_edge = _rng.randi_range(0, edges.size() - 1)

	static func _inside(p: Vector2) -> bool:
		# a rounded cerebrum with a little cerebellum underneath at the back
		var cere := pow(p.x / 0.95, 2.0) + pow((p.y + 0.06) / 0.58, 2.0) < 1.0 and p.y < 0.42 - 0.25 * absf(p.x)
		var cbl := (p - Vector2(0.48, 0.42)).length() < 0.2
		return cere or cbl

	func _process(delta: float) -> void:
		if modulate.a <= 0.0:
			return
		_t += delta * 2.6
		for tr in _trail:
			tr[2] += delta
		_trail = _trail.filter(func(tr): return tr[2] < 1.3)
		if _t >= 1.0:
			_t = 0.0
			_trail.append([_edge, _dir, 0.0])
			var at: int = edges[_edge][1] if _dir == 1 else edges[_edge][0]
			var options: Array = (adj.get(at, []) as Array).filter(func(e): return e != _edge)
			if options.is_empty():
				options = [_edge]
			# mostly carry on the way it was heading; sometimes another route
			var pick: int = options[0] if options.size() == 1 else options[_rng.randi_range(0, options.size() - 1)]
			if _rng.randf() < 0.65 and options.size() > 1:
				var cur_dir := _point(at) - _point(edges[_edge][0] if _dir == 1 else edges[_edge][1])
				var best := -2.0
				for e in options:
					var other: int = edges[e][1] if edges[e][0] == at else edges[e][0]
					var d := (_point(other) - _point(at)).normalized().dot(cur_dir.normalized())
					if d > best:
						best = d
						pick = e
			_edge = pick
			_dir = 1 if edges[pick][0] == at else -1
		queue_redraw()

	func _point(i: int) -> Vector2:
		var s := minf(size.x, size.y) * 0.16
		return size * Vector2(0.5, 0.46) + nodes[i] * s

	func _draw() -> void:
		var faint := Color(0.42, 0.5, 0.62, 0.16)
		for e in edges:
			draw_line(_point(e[0]), _point(e[1]), faint, 1.4, true)
		for i in nodes.size():
			draw_circle(_point(i), 2.2, Color(0.55, 0.62, 0.75, 0.35))
		var spark := Color(0.75, 0.88, 1.0)
		for tr in _trail:
			var a := 1.0 - float(tr[2]) / 1.3
			var e: Array = edges[tr[0]]
			draw_line(_point(e[0]), _point(e[1]), Color(spark, 0.5 * a * a), 2.2, true)
		var e: Array = edges[_edge]
		var from := _point(e[0] if _dir == 1 else e[1])
		var to := _point(e[1] if _dir == 1 else e[0])
		var head := from.lerp(to, _t)
		draw_line(from, head, Color(spark, 0.9), 2.6, true)
		draw_circle(head, 5.0, Color(spark, 0.35))
		draw_circle(head, 2.6, Color(1, 1, 1, 0.95))
		# discreet progress
		if loader and loader.progress >= 0.0:
			var w := minf(size.x * 0.22, 320.0)
			var y := size.y * 0.78
			var x := (size.x - w) * 0.5
			draw_line(Vector2(x, y), Vector2(x + w, y), Color(1, 1, 1, 0.08), 2.0)
			draw_line(Vector2(x, y), Vector2(x + w * clampf(loader.progress, 0.0, 1.0), y), Color(0.7, 0.82, 1.0, 0.5), 2.0)
