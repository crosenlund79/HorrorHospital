class_name ChildrensWing
extends RefCounted
## Operation 012: shared facts about the children's ward (world space; the wing lies west
## of the ward corridor's doorway at x -8.19).

## The whole wing (plus the threshold), for "is the player in the wing".
const AREA := AABB(Vector3(-24.4, -0.5, -7.0), Vector3(16.3, 4.0, 12.0))
## Room rectangles (x0, x1, z0, z1).
const ROOMS := {
	"Corridor": Rect2(-24.0, -1.1, 15.62, 2.2), "Dorm": Rect2(-16.9, -6.6, 8.52, 5.35),
	"Obs": Rect2(-19.4, -6.6, 2.35, 5.35), "Play": Rect2(-24.0, -6.6, 4.45, 5.35),
	"Bath": Rect2(-12.3, 1.25, 3.92, 3.35), "Side1": Rect2(-15.2, 1.25, 2.75, 3.35),
	"Side2": Rect2(-18.1, 1.25, 2.75, 3.35), "Side3": Rect2(-21.0, 1.25, 2.75, 3.35),
	"Store": Rect2(-24.0, 1.25, 2.85, 3.35),
}


static func contains(p: Vector3) -> bool:
	return AREA.has_point(p + Vector3(0, 0.5, 0))


## The room [param p] stands in ("" outside the wing).
static func room_at(p: Vector3) -> String:
	for r in ROOMS:
		if (ROOMS[r] as Rect2).has_point(Vector2(p.x, p.z)):
			return r
	return ""


static func player(tree: SceneTree) -> FirstPersonPlayer:
	return tree.get_first_node_in_group(&"player") as FirstPersonPlayer


static func player_inside(tree: SceneTree) -> bool:
	var p := player(tree)
	return p != null and contains(p.global_position)


## True while something else holds the stage (an encounter, Claire speaking).
static func busy(tree: SceneTree) -> bool:
	var ad := AudioDirector.of(tree)
	if ad and ad.is_encounter_active():
		return true
	var m := Monologue.of(tree)
	return m != null and m.is_speaking()
