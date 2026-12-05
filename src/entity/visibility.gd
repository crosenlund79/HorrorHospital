class_name Visibility
extends RefCounted
## Whether points (on the entity) are seen by the player, directly or only via mirrors.
##
## Direct view: the point is inside the displayed camera's view, widened by a peripheral
## margin (and further while the camera is turning, so a fast turn cannot catch motion
## between checks), closer than the near plane, and nothing static blocks the line of
## sight (walls, door leaves, furniture: physics layer HospitalRoom.WORLD_LAYER).
## Mirror view: the reflected path camera -> mirror -> point is unobstructed, the hit
## point lies on the mirror's surface and inside the camera's view. Mirrors never count
## as direct observation.

## Extra half-angle (degrees) around the screen edges counted as seen.
const PERIPHERAL_MARGIN_DEG := 9.0
## Seconds of camera rotation to look ahead when widening the margin while turning.
const TURN_LOOKAHEAD_S := 0.25
const MAX_TURN_MARGIN_DEG := 30.0
## Anything this close to the camera is considered seen.
const NEAR_RADIUS := 0.55


## Angular half-extents (radians) of a camera's view: Vector2(horizontal, vertical).
static func half_fov(cam: Camera3D, aspect: float) -> Vector2:
	var half_v := deg_to_rad(cam.fov) * 0.5
	if cam.keep_aspect == Camera3D.KEEP_WIDTH:
		var half_w := half_v
		return Vector2(half_w, atan(tan(half_w) / maxf(aspect, 0.01)))
	return Vector2(atan(tan(half_v) * aspect), half_v)


## True if `point` lies within the view cone given by `half` (radians) plus `margin_rad`.
static func in_view(eye: Transform3D, half: Vector2, point: Vector3, margin_rad: float) -> bool:
	var local := eye.affine_inverse() * point
	var depth := -local.z
	if depth <= 0.0:
		return false
	var ax := atan2(absf(local.x), depth)
	var ay := atan2(absf(local.y), depth)
	return ax <= half.x + margin_rad and ay <= half.y + margin_rad


## True if nothing on the world layer lies between a and b.
static func line_clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, exclude: Array[RID]) -> bool:
	if space == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(a, b, HospitalRoom.WORLD_LAYER, exclude)
	q.hit_back_faces = true
	return space.intersect_ray(q).is_empty()


## Direct observation of any of `points` from `eye`.
static func any_directly_seen(space: PhysicsDirectSpaceState3D, eye: Transform3D, half: Vector2,
		margin_rad: float, points: PackedVector3Array, exclude: Array[RID]) -> bool:
	var origin := eye.origin
	for p in points:
		if origin.distance_to(p) < NEAR_RADIUS:
			return true
		if in_view(eye, half, p, margin_rad) and line_clear(space, origin, p, exclude):
			return true
	return false


## Reflection of point p in the plane through m with unit normal n.
static func reflect_point(p: Vector3, m: Vector3, n: Vector3) -> Vector3:
	return p - 2.0 * (p - m).dot(n) * n


## Where the eye sees p reflected in a mirror (centre m, unit normal n, half size along
## its local x/y axes ax/ay). Returns the hit point on the mirror or null if none.
static func mirror_hit(eye: Vector3, p: Vector3, m: Vector3, n: Vector3, ax: Vector3, ay: Vector3,
		half_size: Vector2) -> Variant:
	if (eye - m).dot(n) <= 0.0 or (p - m).dot(n) <= 0.0:
		return null
	var pr := reflect_point(p, m, n)
	var d := pr - eye
	var denom := d.dot(n)
	if absf(denom) < 1e-6:
		return null
	var t := (m - eye).dot(n) / denom
	if t <= 0.0 or t >= 1.0:
		return null
	var x := eye + d * t
	var rel := x - m
	if absf(rel.dot(ax)) > half_size.x or absf(rel.dot(ay)) > half_size.y:
		return null
	return x


## Observation of any point through a mirror node (see PlanarMirror.get_plane()).
static func any_seen_in_mirror(space: PhysicsDirectSpaceState3D, eye: Transform3D, half: Vector2,
		margin_rad: float, points: PackedVector3Array, mirror: Dictionary, exclude: Array[RID]) -> bool:
	var origin := eye.origin
	for p in points:
		var hit: Variant = mirror_hit(origin, p, mirror["centre"], mirror["normal"], mirror["axis_x"],
				mirror["axis_y"], mirror["half_size"])
		if hit == null:
			continue
		var x: Vector3 = hit
		if not in_view(eye, half, x, margin_rad):
			continue
		var off: Vector3 = mirror["normal"] * 0.03
		if line_clear(space, origin, x + off, exclude) and line_clear(space, x + off, p, exclude):
			return true
	return false
