class_name MixamoRetarget
extends RefCounted
## Operation 006: bakes a Mixamo clip (assets/animations/*.fbx, "mixamorig_" skeleton,
## T-pose) into an [Animation] for Claire's MPFB skeleton (UE-style bone names, A-pose),
## for the replay actor of the staff quarters' projection.
##
## Each mapped bone takes the source bone's rotation relative to its own rest, in model
## space, after the target's rest direction has been turned onto the source's rest
## direction (a per-bone rest correction): target = delta * C * target_rest. Unmapped
## bones (fingers, the root) keep their rest. The hips' horizontal root motion is removed
## (the actor is moved by the recording); their bob and sway are kept, scaled to Claire's
## height. Both skeletons face +Z with the character's left on +X.

## mixamo bone -> [MPFB bone, mixamo child for its rest direction, MPFB child]
const MAP := {
	"Hips": ["pelvis", "Spine", "spine_01"],
	"Spine": ["spine_01", "Spine1", "spine_02"],
	"Spine1": ["spine_02", "Spine2", "spine_03"],
	"Spine2": ["spine_03", "Neck", "neck_01"],
	"Neck": ["neck_01", "Head", "head"],
	"Head": ["head", "HeadTop_End", ""],
	"LeftShoulder": ["clavicle_l", "LeftArm", "upperarm_l"],
	"LeftArm": ["upperarm_l", "LeftForeArm", "lowerarm_l"],
	"LeftForeArm": ["lowerarm_l", "LeftHand", "hand_l"],
	"LeftHand": ["hand_l", "LeftHandMiddle1", "middle_01_l"],
	"RightShoulder": ["clavicle_r", "RightArm", "upperarm_r"],
	"RightArm": ["upperarm_r", "RightForeArm", "lowerarm_r"],
	"RightForeArm": ["lowerarm_r", "RightHand", "hand_r"],
	"RightHand": ["hand_r", "RightHandMiddle1", "middle_01_r"],
	"LeftUpLeg": ["thigh_l", "LeftLeg", "calf_l"],
	"LeftLeg": ["calf_l", "LeftFoot", "foot_l"],
	"LeftFoot": ["foot_l", "LeftToeBase", "ball_l"],
	"LeftToeBase": ["ball_l", "LeftToe_End", ""],
	"RightUpLeg": ["thigh_r", "RightLeg", "calf_r"],
	"RightLeg": ["calf_r", "RightFoot", "foot_r"],
	"RightFoot": ["foot_r", "RightToeBase", "ball_r"],
	"RightToeBase": ["ball_r", "RightToe_End", ""],
}
const PREFIX := "mixamorig_"


## Bakes [param fbx] onto [param target]. [param track_prefix] is the path from the
## AnimationPlayer's root node to the target skeleton. Returns null if the clip or the
## skeletons do not fit. [param loop] makes it a looping clip.
static func bake(fbx: PackedScene, target: Skeleton3D, track_prefix: String, fps := 30.0, loop := true) -> Animation:
	if fbx == null or target == null:
		return null
	var src_root := fbx.instantiate() as Node3D
	var src := src_root.find_children("*", "Skeleton3D", true, false)
	var players := src_root.find_children("*", "AnimationPlayer", true, false)
	if src.is_empty() or players.is_empty():
		src_root.free()
		return null
	var ss := src[0] as Skeleton3D
	var ap := players[0] as AnimationPlayer
	var clip := ap.get_animation(ap.get_animation_list()[0])
	var out := _bake(clip, ss, target, track_prefix, fps, loop)
	src_root.free()
	return out


static func _dir(sk: Skeleton3D, i: int, child: String) -> Vector3:
	var g := sk.get_bone_global_rest(i)
	var c := sk.find_bone(child) if child != "" else -1
	if c >= 0:
		var d := sk.get_bone_global_rest(c).origin - g.origin
		if d.length() > 0.0001:
			return d.normalized()
	return g.basis.y.normalized()


static func _bake(clip: Animation, ss: Skeleton3D, ts: Skeleton3D, prefix: String, fps: float, loop: bool) -> Animation:
	var n_src := ss.get_bone_count()
	# source tracks by bone
	var rot_track := {}
	var hips_pos := -1
	for t in clip.get_track_count():
		var path := String(clip.track_get_path(t))
		var bone_name := path.get_slice(":", 1)
		var i := ss.find_bone(bone_name)
		if i < 0:
			continue
		if clip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			rot_track[i] = t
		elif clip.track_get_type(t) == Animation.TYPE_POSITION_3D and bone_name == PREFIX + "Hips":
			hips_pos = t
	# pairs and rest corrections
	var t_of := {}       # target bone index -> source bone index
	var corr := {}       # target bone index -> Quaternion C
	for key in MAP:
		var si := ss.find_bone(PREFIX + key)
		var row: Array = MAP[key]
		var ti := ts.find_bone(String(row[0]))
		if si < 0 or ti < 0:
			continue
		t_of[ti] = si
		var sd := _dir(ss, si, PREFIX + String(row[1]) if String(row[1]) != "" else "")
		var td := _dir(ts, ti, String(row[2]))
		corr[ti] = Quaternion(td, sd) if td.dot(sd) > -0.999 else Quaternion(Vector3.UP, PI)
	if not t_of.has(ts.find_bone("pelvis")):
		return null
	var s_rest_g := []
	for i in n_src:
		s_rest_g.append(ss.get_bone_global_rest(i).basis.get_rotation_quaternion())
	var n_t := ts.get_bone_count()
	var t_rest_g := []
	var t_rest_l := []
	for i in n_t:
		t_rest_g.append(ts.get_bone_global_rest(i).basis.get_rotation_quaternion())
		t_rest_l.append(ts.get_bone_rest(i).basis.get_rotation_quaternion())
	var anim := Animation.new()
	anim.length = clip.length
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var out_track := {}
	for ti in t_of:
		var tr := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tr, NodePath("%s:%s" % [prefix, ts.get_bone_name(ti)]))
		out_track[ti] = tr
	var pelvis := ts.find_bone("pelvis")
	var pos_tr := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(pos_tr, NodePath("%s:pelvis" % prefix))
	var s_hips := ss.find_bone(PREFIX + "Hips")
	var s_hips_rest := ss.get_bone_rest(s_hips).origin
	var scale := ts.get_bone_global_rest(pelvis).origin.y / maxf(ss.get_bone_global_rest(s_hips).origin.y, 0.01)
	var p0 := clip.position_track_interpolate(hips_pos, 0.0) if hips_pos >= 0 else s_hips_rest
	var p1 := clip.position_track_interpolate(hips_pos, clip.length) if hips_pos >= 0 else s_hips_rest
	var frames := maxi(int(ceil(clip.length * fps)), 1)
	for f in frames + 1:
		var time := minf(f / fps, clip.length)
		# source model-space rotations, parents first
		var sg := []
		sg.resize(n_src)
		for i in n_src:
			var lq: Quaternion = clip.rotation_track_interpolate(rot_track[i], time) if rot_track.has(i) \
					else ss.get_bone_rest(i).basis.get_rotation_quaternion()
			var par := ss.get_bone_parent(i)
			sg[i] = (sg[par] as Quaternion) * lq if par >= 0 else lq
		var tg := []
		tg.resize(n_t)
		for i in n_t:
			var par := ts.get_bone_parent(i)
			var g: Quaternion
			if t_of.has(i):
				var si: int = t_of[i]
				var delta: Quaternion = (sg[si] as Quaternion) * (s_rest_g[si] as Quaternion).inverse()
				g = (delta * (corr[i] as Quaternion) * (t_rest_g[i] as Quaternion)).normalized()
			else:
				g = ((tg[par] as Quaternion) * (t_rest_l[i] as Quaternion)) if par >= 0 else t_rest_l[i]
			tg[i] = g
			if out_track.has(i):
				var local: Quaternion = ((tg[par] as Quaternion).inverse() * g) if par >= 0 else g
				anim.rotation_track_insert_key(out_track[i], time, local.normalized())
		# the hips: bob and sway, no travel
		var hp := clip.position_track_interpolate(hips_pos, time) if hips_pos >= 0 else s_hips_rest
		var travel := p0.lerp(p1, time / maxf(clip.length, 0.001))
		var off := Vector3(hp.x - s_hips_rest.x, hp.y - s_hips_rest.y, hp.z - travel.z) * scale
		var parent_rest := ts.get_bone_global_rest(ts.get_bone_parent(pelvis)) if ts.get_bone_parent(pelvis) >= 0 else Transform3D()
		var rest_local := ts.get_bone_rest(pelvis).origin
		anim.position_track_insert_key(pos_tr, time, rest_local + parent_rest.basis.inverse() * off)
	return anim


## Metres per second the clip covers at normal speed on the target (its root motion,
## scaled to the target's hip height); 0 for a clip that stays in place.
static func clip_speed(fbx: PackedScene, target: Skeleton3D) -> float:
	var root := fbx.instantiate() as Node3D
	var ss := root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := root.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var clip := ap.get_animation(ap.get_animation_list()[0])
	var v := 0.0
	for t in clip.get_track_count():
		if clip.track_get_type(t) == Animation.TYPE_POSITION_3D and String(clip.track_get_path(t)).ends_with(PREFIX + "Hips"):
			var d := clip.position_track_interpolate(t, clip.length) - clip.position_track_interpolate(t, 0.0)
			var scale := target.get_bone_global_rest(target.find_bone("pelvis")).origin.y / \
					maxf(ss.get_bone_global_rest(ss.find_bone(PREFIX + "Hips")).origin.y, 0.01)
			v = Vector2(d.x, d.z).length() * scale / maxf(clip.length, 0.001)
	root.free()
	return v
