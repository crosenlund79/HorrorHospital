class_name MannequinBrain
extends RefCounted
## Decisions of the mannequin, free of scene access so they can be tested: where to go
## next, how long to stay, and whether a movement caught by the player's gaze is allowed
## to finish (a "settle") or freezes on the spot.
##
## Rules:
## - It never moves while directly observed, except to finish the last small fraction of
##   a movement at the moment it comes into view (probabilistic, at most once per look).
## - Destinations are chosen at random among resting places that are not in view, not
##   close to the player and not recently used. A mild bias towards the player's
##   surroundings grows slowly over time; it never chases.

## Largest leftover movement that may still settle in view.
const SETTLE_MAX_FRACTION := 0.42
const SETTLE_MAX_ANGLE_DEG := 38.0
const SETTLE_MAX_DISTANCE := 0.16
const SETTLE_DURATION := Vector2(0.12, 0.45)
const MIN_ANCHOR_DISTANCE_TO_PLAYER := 2.2
const RECENT_MEMORY := 3
## Seconds until the bias towards the player reaches its (mild) maximum.
const ESCALATION_TIME := 900.0
const MAX_BIAS := 2.5

var settle_chance := 0.5
## Chance that it stays on when its rest is over (see [method stays_anyway]).
var stay_chance := 0.25
var primed_settle_chance := 0.7
var rng := RandomNumberGenerator.new()
var elapsed := 0.0
var recent: PackedStringArray = []


func _init(seed_value := -1) -> void:
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value


func escalation() -> float:
	return clampf(elapsed / ESCALATION_TIME, 0.0, 1.0)


## Whether a movement with this much left (fraction of its duration, and size of what
## remains) may finish when the player catches it.
func can_settle(remaining_fraction: float, extent: Vector2) -> bool:
	return remaining_fraction > 0.0 and remaining_fraction <= SETTLE_MAX_FRACTION \
			and extent.x <= SETTLE_MAX_ANGLE_DEG and extent.y <= SETTLE_MAX_DISTANCE


func should_settle(remaining_fraction: float, extent: Vector2, primed := false) -> bool:
	if primed:
		return extent.x <= SETTLE_MAX_ANGLE_DEG and extent.y <= SETTLE_MAX_DISTANCE \
				and rng.randf() < primed_settle_chance
	return can_settle(remaining_fraction, extent) and rng.randf() < settle_chance


## Duration of the visible finish of a movement.
func settle_duration(remaining_fraction: float, full_duration: float) -> float:
	var natural := remaining_fraction * full_duration
	return clampf(natural * rng.randf_range(0.6, 1.1), SETTLE_DURATION.x, SETTLE_DURATION.y)


## Seconds to rest at a place before moving on (Operation 005: much longer and more
## irregular than before; three mannequins should rarely move close together).
func dwell_time() -> float:
	var t := rng.randf_range(45.0, 130.0) * lerpf(1.0, 0.8, escalation())
	var r := rng.randf()
	if r < 0.3:
		t += rng.randf_range(60.0, 180.0)  # it simply stays
	elif r < 0.42:
		t *= 0.45  # now and then sooner than expected
	return t


## Whether, when its rest is over, it decides to stay a while longer instead of moving.
func stays_anyway() -> bool:
	return rng.randf() < stay_chance


## Picks the next resting place. `candidates` holds anchor dictionaries (see MannequinNav)
## with an extra bool "visible" (in the player's view right now). Returns an index into
## `candidates` or -1 when none is acceptable.
func choose_anchor(candidates: Array, current: String, player_pos: Vector3) -> int:
	var weights: Array[float] = []
	var total := 0.0
	for a in candidates:
		var w := 0.0
		var aname: String = a["name"]
		var pos: Vector3 = a["position"]
		var d := Vector2(pos.x - player_pos.x, pos.z - player_pos.z).length()
		if aname != current and not recent.has(aname) and not bool(a.get("visible", false)) \
				and d >= MIN_ANCHOR_DISTANCE_TO_PLAYER:
			var near := clampf(1.0 - (d - MIN_ANCHOR_DISTANCE_TO_PLAYER) / 10.0, 0.0, 1.0)
			w = 1.0 + escalation() * MAX_BIAS * near
		weights.append(w)
		total += w
	if total <= 0.0:
		return -1
	var r := rng.randf() * total
	for i in range(weights.size()):
		r -= weights[i]
		if r <= 0.0 and weights[i] > 0.0:
			return i
	for i in range(weights.size() - 1, -1, -1):
		if weights[i] > 0.0:
			return i
	return -1


func remember(anchor_name: String) -> void:
	recent.append(anchor_name)
	while recent.size() > RECENT_MEMORY:
		recent.remove_at(0)


## Chance per second, while resting unobserved, to prepare a movement that will only be
## finished when the player next looks.
func prime_rate() -> float:
	return 0.015


## Chance per second, while only seen in a mirror, to make a small movement.
func mirror_perform_rate() -> float:
	return 0.18
