## 아르켄 3D 후보 비교 렌더 (이슈 #33). 게임 밖 도구.
## 쓰는 법: godot --path . --rendering-driver opengl3 --script tools/model/render_model.gd -- <모형.glb> <출력폴더> [돌림각도]
## 출력: 정면·좌측·후면·우측(전신) + 게임 카메라(쿼터뷰, 기존 영웅 넷 옆) 2장
extends SceneTree

const H := 1.8

func _norm(n: Node3D, h: float) -> void:
	var ab := _aabb(n)
	if ab.size.y <= 0.0:
		return
	var s := h / ab.size.y
	n.scale = Vector3.ONE * s
	ab = _aabb(n)
	n.position -= Vector3(ab.get_center().x, ab.position.y, ab.get_center().z)

func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out

func _load_glb(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		push_error("glb load failed " + path)
		return null
	var sc := doc.generate_scene(st) as Node3D
	# 리깅된 모형(Meshy 등)은 뼈를 떼고 기본 자세 그대로 그린다 (정지 화면용)
	for m in sc.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.skin != null:
			mi.skin = null
			mi.skeleton = NodePath()
	return sc

func _kay(file: String, keep: Array) -> Node3D:
	var ps: PackedScene = load("res://assets/models/chars/%s.glb" % file)
	var n := ps.instantiate() as Node3D
	for ba in n.find_children("*", "BoneAttachment3D", true, false):
		for c in ba.get_children():
			var nm := String(c.name)
			if c is Node3D and not (nm.contains("Helmet") or nm.contains("Hat") or nm.contains("Cape")):   # 게임(model_actor.gd)과 같은 규칙
				(c as Node3D).visible = keep.has(nm)
	var ap := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.has_animation("Idle"):
		ap.play("Idle")
		ap.seek(0.3, true)
	return n

func _shot(vp: SubViewport, path: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(path)
	print("shot ", path)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var glb: String = a[0]
	var out: String = a[1]
	var yaw0: float = float(a[2]) if a.size() > 2 else 0.0
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.size = Vector2i(900, 1200)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.17, 0.17, 0.19)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 200, 0)
	fill.light_energy = 0.5
	vp.add_child(fill)
	var pivot := Node3D.new()
	vp.add_child(pivot)
	var m := _load_glb(glb)
	pivot.add_child(m)
	await process_frame
	_norm(m, H)
	pivot.rotation_degrees.y = yaw0
	var ab := _aabb(m)
	print("aabb ", ab, " tris? meshes=", m.find_children("*", "MeshInstance3D", true, false).size())
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.15
	cam.position = Vector3(0, 0.95, 8)
	vp.add_child(cam)
	cam.current = true
	var names := ["1_front", "2_left", "3_back", "4_right"]
	for i in 4:
		pivot.rotation_degrees.y = yaw0 + [0.0, -90.0, 180.0, 90.0][i]
		await _shot(vp, out + "/" + names[i] + ".png")
	# 게임 카메라: 기존 영웅 넷 옆에 세우기
	pivot.rotation_degrees.y = yaw0
	pivot.position = Vector3(0, 0, 0)
	var line := ["Knight", "Barbarian", "Rogue_Hooded", "Mage"]
	var keeps := [["1H_Sword", "Round_Shield"], ["1H_Axe", "Barbarian_Round_Shield"], ["Knife", "Knife_Offhand"], ["2H_Staff"]]
	var right := Vector3(cos(deg_to_rad(45.0)), 0, -sin(deg_to_rad(45.0)))   # 카메라 오른쪽
	for k in line.size():
		var n := _kay(line[k], keeps[k])
		vp.add_child(n)
		await process_frame
		_norm(n, [1.8, 1.85, 1.72, 1.8][k])
		n.position += right * (-1.5 * (4 - k))
		n.rotation_degrees.y = 45.0
	pivot.rotation_degrees.y = yaw0 + 45.0
	vp.size = Vector2i(1600, 900)
	cam.rotation_degrees = Vector3(-42, 45, 0)   # 게임과 같은 각도 (CAM_YAW 45)
	cam.size = 6.0
	cam.position = right * -3.0 + Vector3(0, 0.8, 0) + cam.basis.z * 30.0
	await _shot(vp, out + "/5_game_close.png")
	cam.size = 12.5
	await _shot(vp, out + "/6_game_real.png")
	quit()
