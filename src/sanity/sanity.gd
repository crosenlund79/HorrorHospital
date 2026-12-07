class_name Sanity
extends Node
## Operation 011 (C004): a lightweight measure of how well Claire is holding together,
## 0..100. It drains slowly with time, faster in the dark, and drops when something
## happens to her (every [Encounter] that starts, the locked room's hammering, the
## candles). Collectibles ([Collectible]) give a little back. Nothing is ever lost or
## blocked by it: low sanity only colours her perception, gently ([SanityVeil]: a slow,
## breathing narrowing and draining of the picture; now and then a faint whisper close by
## when it is very low) and once she tells herself to breathe.
##
## Every number is in [member cfg] (defaults [constant DEFAULTS]), adjustable in the F10
## developer tools and saved with them to [constant CONFIG_PATH] (section "sanity").

signal changed(value: float)

const GROUP := &"sanity"
const CONFIG_PATH := "user://temptation.cfg"
const DEFAULTS := {
	"enabled": true,
	"start": 78.0,
	"drain_per_min": 0.5,          # always
	"dark_drain_per_min": 1.5,     # extra while no light reaches her
	"encounter_loss": 6.0,         # each encounter that starts
	"effects_below": 55.0,         # the veil starts below this
	"effect_strength": 1.0,        # 0 = no perception effects
	"whispers_below": 28.0,
	"whisper_interval": 55.0,      # mean seconds between whispers while very low
}
const LOW_LINE_BELOW := 25.0

var cfg := DEFAULTS.duplicate()
var value := 78.0
## Developer tools: hold the value where it is.
var frozen := false

var _veil: SanityVeil
var _dark := false
var _check_t := 0.0
var _whisper_t := 30.0
var _low_said := false
var _rng := RandomNumberGenerator.new()


static func of(tree: SceneTree) -> Sanity:
	return tree.get_first_node_in_group(GROUP) as Sanity if tree else null


## Changes sanity by [param amount] (negative: a loss) wherever the system exists.
static func apply(tree: SceneTree, amount: float) -> void:
	var s := of(tree)
	if s:
		s.change(amount)


func _ready() -> void:
	add_to_group(GROUP)
	_rng.randomize()
	load_settings()
	value = float(cfg["start"])
	_veil = SanityVeil.new()
	_veil.name = "SanityVeil"
	add_child(_veil)
	get_tree().node_added.connect(_on_node_added)
	for e in get_tree().get_nodes_in_group(Encounter.GROUP):
		_watch(e)


func _on_node_added(n: Node) -> void:
	if n is Encounter:
		_watch.call_deferred(n)


func _watch(e: Node) -> void:
	if is_instance_valid(e) and e is Encounter and not (e as Encounter).started.is_connected(_on_encounter):
		(e as Encounter).started.connect(_on_encounter)


func _on_encounter() -> void:
	change(-float(cfg["encounter_loss"]))


func change(amount: float) -> void:
	if not bool(cfg["enabled"]) or frozen:
		return
	set_value(value + amount)


func set_value(v: float) -> void:
	value = clampf(v, 0.0, 100.0)
	changed.emit(value)


## How strongly perception is affected, 0..1.
func level() -> float:
	if not bool(cfg["enabled"]):
		return 0.0
	var below := maxf(float(cfg["effects_below"]), 1.0)
	return clampf((below - value) / below, 0.0, 1.0) * float(cfg["effect_strength"])


func is_dark() -> bool:
	return _dark


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var active := player != null and bool(player.get("movement_enabled")) and not get_tree().paused
	if active:
		_check_t -= delta
		if _check_t <= 0.0:
			_check_t = 1.0
			_dark = not _is_lit(player)
		var per_min := float(cfg["drain_per_min"]) + (float(cfg["dark_drain_per_min"]) if _dark else 0.0)
		change(-per_min * delta / 60.0)
		_whispers(delta, player)
		if not _low_said and value < LOW_LINE_BELOW and bool(cfg["enabled"]):
			_low_said = true
			var mono := Monologue.of(get_tree())
			if mono:
				mono.cue("sanity:low")
	if _veil:
		_veil.set_level(level())


func _is_lit(player: Node3D) -> bool:
	var el := Elevator.of(get_tree())
	if el and el.player_inside() and el.power:
		return true
	for w in get_tree().root.find_children("*", "DarknessWatcher", true, false):
		return (w as DarknessWatcher).is_lit_around(player)
	return true


## Very low: now and then a faint whisper just behind her, never during an encounter.
func _whispers(delta: float, player: Node3D) -> void:
	if value >= float(cfg["whispers_below"]) or float(cfg["effect_strength"]) <= 0.0:
		return
	_whisper_t -= delta
	if _whisper_t > 0.0:
		return
	_whisper_t = float(cfg["whisper_interval"]) * _rng.randf_range(0.6, 1.5)
	var ad := AudioDirector.of(get_tree())
	if ad == null or ad.is_encounter_active():
		return
	var back := player.global_basis.z.normalized()
	var side := player.global_basis.x.normalized() * _rng.randf_range(-0.8, 0.8)
	var at := player.global_position + Vector3.UP * 1.55 + back * _rng.randf_range(0.8, 1.6) + side
	ad.play_at("amb_whisper", at, {"volume_db": -41.0, "steam": "close"})


# ---------------------------------------------------------------- settings

func save_settings() -> void:
	var c := ConfigFile.new()
	c.load(CONFIG_PATH)
	for k in cfg:
		c.set_value("sanity", k, cfg[k])
	c.save(CONFIG_PATH)


func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(CONFIG_PATH) != OK:
		return
	for k in DEFAULTS:
		cfg[k] = c.get_value("sanity", k, cfg[k])
