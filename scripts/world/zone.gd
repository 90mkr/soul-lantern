class_name Zone
extends Node3D
## 지역(마을·들판·미궁)의 공통 바탕.
## 충돌은 물리 엔진 대신 1m 칸 격자로 직접 계산한다 → 단순하고, 나중에 서버에서도 같은 계산을 할 수 있다.

var main: Node
var zone_id := ""
var title := ""
var floor_no := 0
var gw := 40
var gh := 40
var blocked := PackedByteArray()
var spawn := Vector3.ZERO
var monsters: Array = []
var interactables: Array = []   # {pos, radius, label, action}
var labels: Array = []          # {pos, text, color}
var traps: Array = []           # Trap (함정)
var ambushes: Array = []        # {pos, n, done} 매복 지점: 가까이 가면 몬스터가 땅에서 튀어나와 덮친다
var allow_auto := false
var is_dark := false
var cam_bias := Vector3.ZERO    # 카메라를 캐릭터에서 이만큼 비켜 잡는다 (갈림길: 두 길이 한 화면에 들어오게)
var calm := false               # 쉬어 가는 곳(갈림길·상인 방 등): 랜턴 기름이 줄지 않고 몬스터가 몰려오지 않는다
var env_cfg := {}
var seen := PackedByteArray()   # 미니맵: 한 번이라도 본 칸
var seen_ver := 0
var seen_log := PackedInt32Array()  # 새로 본 칸 순서대로 (미니맵이 바뀐 칸만 고쳐 그리게)

## 지금 시야(각도별 거리)에 들어온 칸을 「본 칸」으로 표시
func reveal(dists: PackedFloat32Array, from: Vector3) -> void:
	if seen.size() != gw * gh:
		seen.resize(gw * gh)
		seen.fill(0)
	var n := dists.size()
	var changed := false
	for i in n:
		var a := TAU * float(i) / float(n)
		var sx := sin(a)
		var sz := cos(a)
		var d := 0.0
		var lim := dists[i] + 0.6
		while d <= lim:
			var x := int(from.x + sx * d)
			var zc := int(from.z + sz * d)
			if x >= 0 and zc >= 0 and x < gw and zc < gh and seen[zc * gw + x] == 0:
				_see(x, zc)
				changed = true
				# 바닥을 보면 그 바닥을 둘러싼 벽·기둥도 함께 드러난다 (모서리가 이빨 빠진 듯 비지 않게)
				if blocked[zc * gw + x] == 0:
					for dz in range(-1, 2):
						for dx in range(-1, 2):
							var nx := x + dx
							var nz := zc + dz
							if nx >= 0 and nz >= 0 and nx < gw and nz < gh and seen[nz * gw + nx] == 0 and blocked[nz * gw + nx] != 0:
								_see(nx, nz)
			d += 0.5
	if changed:
		seen_ver += 1

func _see(x: int, z: int) -> void:
	var c := z * gw + x
	seen[c] = 1
	seen_log.append(c)
	if not fog_on:
		return
	var fi := fog_idx[c]
	if fi >= 0:
		var ch := fog_cell_chunk[c]
		var cmm: MultiMesh = fog_chunks[ch]
		cmm.set_instance_transform(fi, Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), Vector3(x + 0.5, -5.0, z + 0.5)))
		fog_idx[c] = -1
		fog_left[ch] -= 1
		# 덩어리 하나를 다 봤으면 그 덩어리는 아예 그리지 않는다 (렉 줄이기)
		if fog_left[ch] <= 0:
			(fog_nodes[ch] as Node3D).visible = false
	if fog_decor.has(c):
		for nd in fog_decor[c]:
			if is_instance_valid(nd):
				(nd as Node3D).visible = true
		fog_decor.erase(c)

# ───────── 안 가 본 곳 가리기 (덕코프식): 직접 보거나 그 자리에 가 본 곳만 지형이 드러난다 ─────────
## 안 본 바닥은 얇은 어둠 판으로, 안 본 벽·기둥은 벽 높이의 어둠 기둥으로 덮는다. 장식·횃불·불빛도 그 칸을 볼 때까지 숨긴다.
var fog_on := false
# 황혼의 안개 방 (미궁 특성 「황혼의 안개」)
var dusk_rooms: Array = []     # Rect2i
var torches: Array = []        # 켜진 횃불 위치 (빛이 닿는 곳은 멀리서도 살짝 보인다)

## 칸 여러 개를 본 것으로 (횃불 빛)
func see_cells(cells: PackedInt32Array) -> void:
	if seen.size() != gw * gh:
		return
	for c in cells:
		if seen[c] == 0:
			_see(c % gw, c / gw)
			seen_ver += 1
var dusk_woke: Array = []      # 방마다 혼령이 이미 깨어났는가

## 이 위치가 황혼의 안개 방 안이면 그 방 번호, 아니면 -1
func dusk_at(p: Vector3) -> int:
	var c := Vector2i(int(floor(p.x)), int(floor(p.z)))
	for i in dusk_rooms.size():
		if (dusk_rooms[i] as Rect2i).has_point(c):
			return i
	return -1
var fog_mm: MultiMesh            # (옛 이름 호환용: 첫 덩어리)
var fog_idx := PackedInt32Array()      # 칸 → 덩어리 안 번호
var fog_cell_chunk := PackedInt32Array()
var fog_chunks: Array = []             # 덩어리별 MultiMesh
var fog_nodes: Array = []              # 덩어리별 MultiMeshInstance3D
var fog_left := PackedInt32Array()     # 덩어리별 아직 안 본 칸 수
var fog_total := 0
var fog_decor: Dictionary = {}
var fog_tall := false

func build_fog(wall_h: float, skip: Array = []) -> void:
	fog_on = true
	if seen.size() != gw * gh:
		seen.resize(gw * gh)
		seen.fill(0)
	fog_idx.resize(gw * gh)
	fog_idx.fill(-1)
	var cells: Array[Vector2i] = []
	for z in gh:
		for x in gw:
			var draw := not is_blocked(x, z)
			if not draw:
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						if not is_blocked(x + dx, z + dz):
							draw = true
			if draw:
				cells.append(Vector2i(x, z))
	fog_cell_chunk.resize(gw * gh)
	fog_cell_chunk.fill(-1)
	fog_total = cells.size()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(env_cfg.get("bg", Color(0.05, 0.06, 0.08)))   # 맵 바깥 허공과 같은 빛깔
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 1.0, 1.0)
	# 화면에 보이는 덩어리만 그리도록 맵을 CHUNK 칸 단위로 나눈다
	var groups := {}
	for c in cells:
		var key := Vector2i(c.x / CHUNK, c.y / CHUNK)
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(c)
	var mi: MultiMeshInstance3D = null
	for key in groups:
		var list: Array = groups[key]
		var cmm := MultiMesh.new()
		cmm.transform_format = MultiMesh.TRANSFORM_3D
		cmm.mesh = bm
		cmm.instance_count = list.size()
		var ch := fog_chunks.size()
		var left := 0
		for i in list.size():
			var c: Vector2i = list[i]
			var h := wall_h + 0.06 if (is_blocked(c.x, c.y) or fog_tall) else 0.16
			var ci := c.y * gw + c.x
			if seen[ci] != 0:
				cmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), Vector3(c.x + 0.5, -5.0, c.y + 0.5)))
				continue
			cmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(1.02, h, 1.02)), Vector3(c.x + 0.5, h * 0.5 - 0.03, c.y + 0.5)))
			fog_idx[ci] = i
			fog_cell_chunk[ci] = ch
			left += 1
		mi = MultiMeshInstance3D.new()
		mi.multimesh = cmm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = m
		mi.visible = left > 0
		add_child(mi)
		fog_chunks.append(cmm)
		fog_nodes.append(mi)
		fog_left.append(left)
	if not fog_chunks.is_empty():
		fog_mm = fog_chunks[0]
	_fade_far_lights(self)
	# 장식·횃불·불빛: 그 칸을 볼 때까지 숨긴다 (탈출구·상자·함정 같은 것은 원래대로 시야에 들어올 때만 보인다)
	for ch in get_children():
		if not (ch is Node3D) or ch == mi or ch is MultiMeshInstance3D or ch is Monster or ch is Trap or skip.has(ch):
			continue
		var p := (ch as Node3D).position
		var cx := clampi(int(floor(p.x)), 0, gw - 1)
		var cz := clampi(int(floor(p.z)), 0, gh - 1)
		var ci := cz * gw + cx
		if seen[ci] != 0:
			continue
		(ch as Node3D).visible = false
		if not fog_decor.has(ci):
			fog_decor[ci] = []
		(fog_decor[ci] as Array).append(ch)

func build() -> void:
	pass

func init_grid(w: int, h: int, fill: bool) -> void:
	gw = w
	gh = h
	blocked.resize(w * h)
	blocked.fill(1 if fill else 0)

func set_block(x: int, z: int, v: bool) -> void:
	if x >= 0 and z >= 0 and x < gw and z < gh:
		blocked[z * gw + x] = 1 if v else 0

func block_rect(x0: int, z0: int, x1: int, z1: int, v := true) -> void:
	for z in range(z0, z1):
		for x in range(x0, x1):
			set_block(x, z, v)

func is_blocked(x: int, z: int) -> bool:
	if x < 0 or z < 0 or x >= gw or z >= gh:
		return true
	return blocked[z * gw + x] != 0

func can_stand(p: Vector3, r: float) -> bool:
	r = minf(r, 0.49)
	for dx: float in [-r, r]:
		for dz: float in [-r, r]:
			if is_blocked(int(floor(p.x + dx)), int(floor(p.z + dz))):
				return false
	return true

func slide(p: Vector3, motion: Vector3, r: float) -> Vector3:
	var q := p + Vector3(motion.x, 0, 0)
	if can_stand(q, r):
		p = q
	q = p + Vector3(0, 0, motion.z)
	if can_stand(q, r):
		p = q
	return p

func random_open(min_dist_from_spawn := 0.0, tries := 200) -> Vector3:
	for i in tries:
		var x := randi_range(1, gw - 2)
		var z := randi_range(1, gh - 2)
		var p := Vector3(x + 0.5, 0, z + 0.5)
		if not is_blocked(x, z) and can_stand(p, 0.45) and p.distance_to(spawn) >= min_dist_from_spawn:
			return p
	return spawn

func add_interact(pos: Vector3, radius: float, label: String, action: Callable) -> Dictionary:
	var it := {"pos": pos, "radius": radius, "label": label, "action": action}
	interactables.append(it)
	return it

## size: 글자 크기 / far: 멀리서도, 안 쳐다봐도 항상 보이는 이름표 (갈림길 표지) / sub: 그 아래 작은 글
func add_label(pos: Vector3, text: String, color := Color(0.85, 0.9, 1.0), size := 17, far := false, sub := "") -> void:
	labels.append({"pos": pos, "text": text, "color": color, "size": size, "far": far, "sub": sub})

func put(mi: Node3D, pos: Vector3) -> Node3D:
	mi.position = pos
	add_child(mi)
	return mi

func ground(c: Color, tex_name := "grass") -> void:
	if Art.tex("tex/earth"):
		tex_name = "earth"
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(gw + 60, gh + 60)
	mi.mesh = pm
	mi.material_override = Art.tex_mat(tex_name, Color(0.86, 0.84, 0.84) if tex_name == "earth" else Color(0.8, 0.9, 0.78), 6.0 if tex_name == "earth" else 4.0) if Art.tex("tex/" + tex_name) else Art.mat(c)
	put(mi, Vector3(gw * 0.5, 0, gh * 0.5))

## 길·광장. 가장자리에 얇은 테두리를 둘러 깔끔하게 보이게 한다.
func patch(x0: float, z0: float, x1: float, z1: float, c: Color, tex_name := "dirt") -> void:
	var b := Art.box(Vector3(x1 - x0, 0.04, z1 - z0), c)
	if Art.tex("tex/flag"):
		b.material_override = Art.tex_mat("flag", Color(1, 1, 1), 6.0)
		put(b, Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5))
		return
	if Art.tex("tex/" + tex_name):
		b.material_override = Art.tex_mat(tex_name, Color(0.92, 0.9, 0.88), 4.0)
	put(b, Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5))
	put(Art.box(Vector3(x1 - x0 + 0.24, 0.03, z1 - z0 + 0.24), c.darkened(0.25)), Vector3((x0 + x1) * 0.5, -0.004, (z0 + z1) * 0.5))

func lamp(pos: Vector3, with_light := false) -> void:
	if has_models():
		model("grave/post_lantern", pos, 0.85, 45.0 + 90.0 * float(_hash(pos) % 4))
		set_block(int(pos.x), int(pos.z), true)
		return
	if prop("lantern", pos, 2.3, 0.3):
		set_block(int(pos.x), int(pos.z), true)
		return
	put(Art.box(Vector3(0.3, 0.16, 0.3), Color(0.5, 0.5, 0.54)), pos + Vector3(0, 0.08, 0))
	put(Art.box(Vector3(0.1, 1.6, 0.1), Color(0.28, 0.26, 0.26)), pos + Vector3(0, 0.8, 0))
	put(Art.box(Vector3(0.34, 0.06, 0.34), Color(0.28, 0.26, 0.26)), pos + Vector3(0, 1.62, 0))
	put(Art.box(Vector3(0.24, 0.3, 0.24), Color(0.55, 0.85, 1.0), 3.0), pos + Vector3(0, 1.8, 0))
	put(Art.box(Vector3(0.34, 0.08, 0.34), Color(0.28, 0.26, 0.26)), pos + Vector3(0, 1.98, 0))
	set_block(int(pos.x), int(pos.z), true)
	if with_light and is_dark:
		var l := OmniLight3D.new()
		l.light_color = Color(0.55, 0.8, 1.0)
		l.light_energy = 1.4
		l.omni_range = 6.0
		put(l, pos + Vector3(0, 1.8, 0))

# ───────── 입체 모형 (공개 무료 모형 묶음 KayKit, CC0) ─────────
static var _model_cache: Dictionary = {}

static func has_models() -> bool:
	return ResourceLoader.exists("res://assets/models/grave/crypt.gltf")

static func _node_aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var stack := [[n, xf]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var node: Node = e[0]
		var t: Transform3D = e[1]
		if node is Node3D:
			t = t * (node as Node3D).transform
		if node is MeshInstance3D:
			var a: AABB = t * (node as MeshInstance3D).get_aabb()
			if first:
				out = a
				first = false
			else:
				out = out.merge(a)
		for c in node.get_children():
			stack.append([c, t])
	return out

## 모형을 놓는다. path 예: "grave/crypt", "village/barrel". center=true면 모형의 가운데를 pos에 맞춘다.
func model(path: String, pos: Vector3, s := 1.0, rot_deg := 0.0, center := false, scale3 := Vector3.ZERO) -> Node3D:
	var full := "res://assets/models/" + path + ".gltf"
	if not ResourceLoader.exists(full):
		full = "res://assets/models/" + path + ".glb"
	if not _model_cache.has(full):
		_model_cache[full] = load(full) if ResourceLoader.exists(full) else null
	var ps: PackedScene = _model_cache[full]
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	var holder := Node3D.new()
	holder.add_child(inst)
	if center:
		var a := _node_aabb(inst, Transform3D())
		inst.position = -Vector3(a.position.x + a.size.x * 0.5, a.position.y, a.position.z + a.size.z * 0.5)
	holder.scale = scale3 if scale3 != Vector3.ZERO else Vector3(s, s, s)
	holder.rotation.y = deg_to_rad(rot_deg)
	put(holder, pos)
	return holder

## 모형 파일에서 첫 번째 모양(메시)과 그 위치 변환을 꺼낸다 (같은 모양을 수천 개 깔 때 씀)
static var _mesh_cache: Dictionary = {}
static func model_mesh(path: String) -> Array:
	if _mesh_cache.has(path):
		return _mesh_cache[path]
	var out: Array = []
	var full := "res://assets/models/" + path
	if ResourceLoader.exists(full):
		var inst: Node3D = (load(full) as PackedScene).instantiate()
		var stack := [[inst, Transform3D()]]
		while not stack.is_empty() and out.is_empty():
			var e: Array = stack.pop_front()
			var n: Node = e[0]
			var t: Transform3D = e[1]
			if n is Node3D and n != inst:
				t = t * (n as Node3D).transform
			if n is MeshInstance3D:
				out = [(n as MeshInstance3D).mesh, t]
				break
			for c in n.get_children():
				stack.append([c, t])
		inst.free()
	_mesh_cache[path] = out
	return out

## 같은 모형을 여러 칸에 한꺼번에 깐다
func multi_model(path: String, xforms: Array) -> void:
	var mm_data := model_mesh(path)
	if mm_data.is_empty() or xforms.is_empty():
		return
	var base: Transform3D = mm_data[1]
	# 화면에 보이는 덩어리만 그리도록 CHUNK 칸 단위로 나눠 깐다 (한 덩어리로 깔면 맵 전체를 매번 그려 렉이 생긴다)
	for list: Array in chunk_xforms(xforms):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mm_data[0]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, (list[i] as Transform3D) * base)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		add_child(mi)

const CHUNK := 12

## 위치(칸)를 CHUNK 칸 덩어리별로 묶는다
func chunk_xforms(xforms: Array) -> Array:
	var groups := {}
	for t: Transform3D in xforms:
		var key := Vector2i(int(floor(t.origin.x)) / CHUNK, int(floor(t.origin.z)) / CHUNK)
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(t)
	return groups.values()

func _hash(pos: Vector3) -> int:
	return absi(int(pos.x * 7.3) * 31 + int(pos.z * 5.1) * 17)

## 그림 소품(세워 놓는 그림). 그림이 없으면 false를 돌려주고, 부르는 쪽이 상자 모형으로 대신 그린다.
func prop(pname: String, pos: Vector3, height: float, shadow_r := 0.6, flip := false) -> bool:
	var t := Art.tex("props/" + pname)
	if t == null:
		return false
	if shadow_r > 0.0:
		var sh := Art.fan(shadow_r, 360.0, Color(0.05, 0.04, 0.08, 0.26))
		sh.scale = Vector3(1.0, 1.0, 2.4)
		sh.rotation.y = deg_to_rad(-35.0)
		put(sh, pos + Vector3(-shadow_r * 0.75, 0.035, -shadow_r * 1.05))
	var sp := Sprite3D.new()
	sp.texture = t
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sp.shaded = false
	sp.flip_h = flip
	sp.pixel_size = height / float(t.get_height())
	sp.offset = Vector2(0, t.get_height() * 0.5)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(sp, pos)
	return true

## 둥근 잎의 나무
func tree(pos: Vector3, h := 3.0, tone := 0.0) -> void:
	if has_models():
		var k := _hash(pos) % 5
		var names := ["grave/tree_pine_orange_medium", "grave/tree_pine_yellow_medium", "grave/tree_pine_orange_small", "village/tree_single_A", "village/tree_single_B"]
		var sc := h / 4.6 if k < 2 else (h / 3.4 if k == 2 else h * 1.25)
		model(names[k], pos + Vector3(0, 0.3 * sc if k < 3 else 0.3, 0), sc, float(_hash(pos) % 360))
		set_block(int(pos.x), int(pos.z), true)
		return
	if prop("tree", pos, h * 1.5, h * 0.3, tone > 0.5):
		set_block(int(pos.x), int(pos.z), true)
		return
	var g := Color(0.36, 0.62, 0.3).lerp(Color(0.25, 0.5, 0.33), tone)
	put(Art.cyl(0.16, h * 0.5, Color(0.5, 0.36, 0.24), 0.0, 0.12), pos + Vector3(0, h * 0.25, 0))
	put(Art.ball(h * 0.36, g.darkened(0.12), 0.85), pos + Vector3(0, h * 0.55, 0))
	put(Art.ball(h * 0.28, g, 0.9), pos + Vector3(h * 0.12, h * 0.78, 0.05))
	put(Art.ball(h * 0.2, g.lightened(0.14), 0.9), pos + Vector3(-h * 0.1, h * 0.92, 0.1))
	set_block(int(pos.x), int(pos.z), true)

func dead_tree(pos: Vector3, h := 3.0) -> void:
	if has_models():
		model("grave/tree_dead_medium" if _hash(pos) % 2 == 0 else "grave/tree_dead_small", pos + Vector3(0, 0.25, 0), h / 3.6, float(_hash(pos) % 360))
		set_block(int(pos.x), int(pos.z), true)
		return
	if prop("pillar", pos, 2.2, 0.5, int(pos.z) % 2 == 0):
		set_block(int(pos.x), int(pos.z), true)
		return
	var c := Color(0.45, 0.36, 0.3)
	put(Art.box(Vector3(0.26, h, 0.26), c), pos + Vector3(0, h * 0.5, 0))
	var b1 := Art.box(Vector3(1.2, 0.13, 0.13), c)
	b1.rotation.z = 0.5
	put(b1, pos + Vector3(0.5, h * 0.75, 0))
	var b2 := Art.box(Vector3(0.9, 0.11, 0.11), c)
	b2.rotation.z = -0.6
	put(b2, pos + Vector3(-0.4, h * 0.6, 0.05))
	set_block(int(pos.x), int(pos.z), true)

func bush(pos: Vector3, s := 1.0) -> void:
	if has_models():
		var rn := ["village/rock_single_C", "village/rock_single_E", "village/rock_single_B", "grave/pumpkin_orange"]
		var k := _hash(pos) % 4
		model(rn[k], pos, (3.2 if k < 3 else 0.55) * s, float(_hash(pos) % 360))
		return
	if prop("bush", pos, 1.1 * s, 0.35 * s, s > 1.0):
		return
	put(Art.ball(0.42 * s, Color(0.33, 0.58, 0.3), 0.75), pos + Vector3(0, 0.26 * s, 0))
	put(Art.ball(0.3 * s, Color(0.42, 0.68, 0.34), 0.75), pos + Vector3(0.3 * s, 0.2 * s, 0.12))

func flowers(pos: Vector3, c: Color, n := 5) -> void:
	if has_models():
		for i in n:
			var o := Vector3(sin(i * 2.4) * 0.5, 0, cos(i * 1.7) * 0.45)
			put(Art.box(Vector3(0.04, 0.22, 0.04), Color(0.3, 0.5, 0.26)), pos + o + Vector3(0, 0.11, 0))
			put(Art.ball(0.08, c.lightened(0.12 * (i % 2))), pos + o + Vector3(0, 0.26, 0))
		return
	if Art.tex("props/bush"):
		prop("bush", pos, 0.7, 0.25, int(pos.x) % 2 == 0)
		return
	for i in n:
		var o := Vector3(sin(i * 2.4) * 0.45, 0, cos(i * 1.7) * 0.4)
		put(Art.box(Vector3(0.04, 0.2, 0.04), Color(0.3, 0.55, 0.28)), pos + o + Vector3(0, 0.1, 0))
		put(Art.box(Vector3(0.13, 0.1, 0.13), c.lightened(0.15 * (i % 2))), pos + o + Vector3(0, 0.24, 0))

func fence(x0: float, z0: float, x1: float, z1: float) -> void:
	if has_models():
		var fa := Vector3(x0, 0, z0)
		var fb := Vector3(x1, 0, z1)
		var flen := fa.distance_to(fb)
		var cnt := maxi(1, int(round(flen / 2.3)))
		var seg := flen / cnt
		var horiz := absf(x1 - x0) > absf(z1 - z0)
		for i in cnt:
			var mid2 := fa.lerp(fb, (float(i) + 0.5) / cnt)
			model("village/fence_wood_straight", mid2, 1.0, 90.0 if horiz else 0.0, true, Vector3(2.0, 2.0, seg / 1.15))
		return
	var wood := Color(0.62, 0.46, 0.3)
	var a := Vector3(x0, 0, z0)
	var b := Vector3(x1, 0, z1)
	var n := maxi(1, int(a.distance_to(b) / 1.0))
	for i in n + 1:
		put(Art.box(Vector3(0.12, 0.7, 0.12), wood.darkened(0.1)), a.lerp(b, float(i) / n) + Vector3(0, 0.35, 0))
	var mid := (a + b) * 0.5
	var horizontal := absf(x1 - x0) > absf(z1 - z0)
	for y: float in [0.28, 0.54]:
		var size := Vector3(a.distance_to(b), 0.07, 0.06) if horizontal else Vector3(0.06, 0.07, a.distance_to(b))
		put(Art.box(size, wood), mid + Vector3(0, y, 0))

func barrel(pos: Vector3) -> void:
	if has_models():
		model("village/barrel", pos, 4.6, float(_hash(pos) % 360))
		model("village/crate_A_big", pos + Vector3(0.95, 0, 0.2), 4.2, 20.0)
		model("village/crate_B_small", pos + Vector3(0.75, 0.88, 0.25), 4.2, 50.0)
		model("village/sack", pos + Vector3(0.1, 0, 0.9), 5.0, 70.0)
		set_block(int(pos.x), int(pos.z), true)
		return
	if prop("crates", pos, 1.5, 0.6, int(pos.x) % 2 == 0):
		set_block(int(pos.x), int(pos.z), true)
		return
	put(Art.cyl(0.3, 0.7, Color(0.6, 0.42, 0.26)), pos + Vector3(0, 0.35, 0))
	put(Art.cyl(0.31, 0.06, Color(0.35, 0.35, 0.38)), pos + Vector3(0, 0.56, 0))
	put(Art.cyl(0.31, 0.06, Color(0.35, 0.35, 0.38)), pos + Vector3(0, 0.16, 0))
	set_block(int(pos.x), int(pos.z), true)

func tombstone(pos: Vector3) -> void:
	if has_models():
		var gn := ["grave/gravestone", "grave/gravemarker_A", "grave/gravemarker_B", "grave/grave_A", "grave/grave_B"]
		var k := _hash(pos) % 5
		model(gn[k], pos, 0.62 if k < 3 else 0.5, -45.0 + float(_hash(pos) % 30))
		set_block(int(pos.x), int(pos.z), true)
		return
	if prop("grave", pos, 1.15, 0.3, randf() < 0.5):
		set_block(int(pos.x), int(pos.z), true)
		return
	var c := Color(0.72, 0.73, 0.76).darkened(randf() * 0.12)
	var t := Art.box(Vector3(0.5, 0.75, 0.16), c)
	t.rotation.z = randf_range(-0.08, 0.08)
	put(t, pos + Vector3(0, 0.36, 0))
	put(Art.box(Vector3(0.64, 0.12, 0.3), c.darkened(0.15)), pos + Vector3(0, 0.06, 0))
	set_block(int(pos.x), int(pos.z), true)

## 집: 돌 기단 + 회벽 + 나무 기둥 + 색 지붕
func house(x0: int, z0: int, x1: int, z1: int, wall: Color, roof: Color, h := 2.4, mname := "", mrot := 0.0) -> void:
	var w := float(x1 - x0)
	var d := float(z1 - z0)
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	if has_models():
		var hn := ["village/building_home_A_blue", "village/building_home_B_red", "village/building_home_A_red", "village/building_home_B_blue", "village/building_home_A_yellow", "village/building_home_B_green"]
		var pick := mname if mname != "" else String(hn[absi(x0 * 3 + z0) % hn.size()])
		var base_w := 0.85
		if pick.contains("blacksmith") or pick.contains("tavern"):
			base_w = 1.3
		elif pick.contains("market"):
			base_w = 1.8
		elif pick.contains("barracks"):
			base_w = 1.5
		model(pick, Vector3(cx, 0, cz), (minf(w, d) - 0.6) / base_w, mrot, true)
		block_rect(x0, z0, x1, z1)
		return
	if prop("house2" if (x0 + z0) % 2 == 1 and Art.tex("props/house2") else "house", Vector3(x1 - 1.0, 0, z1 - 1.0), maxf(w, d) * 1.5, w * 0.42):
		block_rect(x0, z0, x1, z1)
		return
	var wood := Color(0.42, 0.29, 0.2)
	var bw := w - 0.6
	var bd := d - 0.6
	put(Art.box(Vector3(bw + 0.16, 0.4, bd + 0.16), Color(0.62, 0.62, 0.66)), Vector3(cx, 0.2, cz))
	put(Art.box(Vector3(bw, h, bd), wall), Vector3(cx, 0.4 + h * 0.5, cz))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			put(Art.box(Vector3(0.16, h, 0.16), wood), Vector3(cx + sx * bw * 0.5, 0.4 + h * 0.5, cz + sz * bd * 0.5))
	put(Art.box(Vector3(bw + 0.1, 0.14, bd + 0.1), wood), Vector3(cx, 0.4 + h, cz))
	put(Art.prism(Vector3(w + 0.2, 1.7, d + 0.2), roof), Vector3(cx, 0.4 + h + 0.92, cz))
	put(Art.box(Vector3(0.22, 0.16, d + 0.3), roof.darkened(0.25)), Vector3(cx, 0.4 + h + 1.78, cz))
	put(Art.box(Vector3(0.5, 1.0, 0.5), Color(0.66, 0.6, 0.56)), Vector3(cx + w * 0.25, 0.4 + h + 1.3, cz - d * 0.2))
	# 문과 창 (남쪽 면)
	var fz := cz + bd * 0.5
	put(Art.box(Vector3(1.1, 1.7, 0.1), wood), Vector3(cx, 0.4 + 0.85, fz + 0.03))
	put(Art.box(Vector3(0.84, 1.5, 0.1), Color(0.6, 0.42, 0.26)), Vector3(cx, 0.4 + 0.75, fz + 0.07))
	put(Art.box(Vector3(0.1, 0.1, 0.06), Color(0.9, 0.78, 0.35)), Vector3(cx + 0.28, 1.15, fz + 0.13))
	for sx2: float in [-1.0, 1.0]:
		if bw < 4.0 and sx2 > 0.0:
			continue
		put(Art.box(Vector3(0.86, 0.8, 0.08), wood), Vector3(cx + sx2 * bw * 0.31, 0.4 + h * 0.6, fz + 0.03))
		put(Art.box(Vector3(0.66, 0.6, 0.08), Color(0.62, 0.82, 0.95)), Vector3(cx + sx2 * bw * 0.31, 0.4 + h * 0.6, fz + 0.06))
		put(Art.box(Vector3(0.9, 0.16, 0.26), Color(0.5, 0.36, 0.24)), Vector3(cx + sx2 * bw * 0.31, 0.4 + h * 0.6 - 0.48, fz + 0.14))
		put(Art.box(Vector3(0.7, 0.14, 0.16), Color(0.9, 0.4, 0.45)), Vector3(cx + sx2 * bw * 0.31, 0.4 + h * 0.6 - 0.36, fz + 0.14))
	put(Art.box(Vector3(1.4, 0.12, 0.6), Color(0.7, 0.7, 0.73)), Vector3(cx, 0.06, fz + 0.35))
	block_rect(x0, z0, x1, z1)

const NPC_SPRITES := {"사제": "npc_priest", "대장장이": "npc_smith", "상인": "npc_merchant", "학자": "npc_scholar", "창고지기": "npc_keeper", "교관": "npc_instructor", "문지기": "npc_gatekeeper", "떠돌이 상인": "npc_merchant", "영혼 제련사 모르칸": "npc_morkan"}

func npc(pos: Vector3, npc_name: String, cfg: Dictionary, face := 0.0) -> Humanoid:
	var h: Humanoid
	var sname: String = NPC_SPRITES.get(npc_name, "")
	if sname != "" and ModelActor.available(sname):
		var ma := ModelActor.new()
		ma.rotation.y = PI * 0.25 + face * 0.5
		put(ma, pos)
		ma.setup_model(sname)
		ma.set_lit(is_dark)
		add_label(pos + Vector3(0, 2.05, 0), npc_name, Color(0.98, 0.9, 0.62))
		set_block(int(pos.x), int(pos.z), true)
		return ma
	if sname != "" and SpriteActor.available(sname):
		var sa := SpriteActor.new()
		sa.setup_sprite(sname)
		h = sa
		face = PI * 0.25 if pos.x < gw * 0.5 else -PI * 0.75
		pos += Vector3(0.001, 0, 0)
	else:
		h = Humanoid.new()
		h.setup(cfg)
	if h is SpriteActor:
		(h as SpriteActor).set_lit(is_dark)
	h.rotation.y = face
	put(h, pos)
	add_label(pos + Vector3(0, 1.75, 0), npc_name, Color(0.98, 0.9, 0.62))
	set_block(int(pos.x), int(pos.z), true)
	return h

func portal_visual(pos: Vector3, c: Color) -> Array:
	var ring := Art.cyl(1.0, 0.06, Color(c.r, c.g, c.b, 0.55), 2.0)
	put(ring, pos + Vector3(0, 0.05, 0))
	var beam := Art.cyl(0.5, 2.6, Color(c.r, c.g, c.b, 0.22), 2.0)
	put(beam, pos + Vector3(0, 1.3, 0))
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 1.6
	l.omni_range = 5.0
	put(l, pos + Vector3(0, 1.2, 0))
	return [ring, beam, l]

# ───────── 출격 맵 공통: 탈출구 · 보물 상자 ─────────
## 탈출구: 여기로 나가야 주운 것이 내 것이 된다
var exit_count := 0
func add_exit(pos: Vector3) -> void:
	exit_count += 1
	var nodes: Array = portal_visual(pos, Color(1.0, 0.82, 0.45))
	if has_models():
		nodes.append(model("grave/lantern_standing", pos + Vector3(-1.3, 0, -0.4), 0.9))
		nodes.append(model("grave/lantern_standing", pos + Vector3(1.3, 0, -0.4), 0.9))
	add_label(pos + Vector3(0, 3.0, 0), "탈출구", Color(1.0, 0.86, 0.5))
	var it := add_interact(pos, 2.2, "탈출하기 (주운 것 챙겨 마을로)", Callable(main, "ask_extract"))
	it["nodes"] = nodes   # 시야에 들어올 때만 보인다

## 내려가는 길: 더 깊은 층으로 이어진다 (탈출구와 달리 푸른 빛). 탈출구처럼 시야에 들어올 때만 보인다
func add_descent(pos: Vector3, label: String, prompt: String, action: Callable, hide := true) -> Dictionary:
	var nodes: Array = []
	for i in 4:
		nodes.append(put(Art.box(Vector3(1.9, 0.14, 0.45), Color(0.2, 0.21, 0.26).darkened(i * 0.2)), pos + Vector3(0, 0.03 - i * 0.008, -0.7 + i * 0.45)))
	nodes.append(put(Art.box(Vector3(2.3, 0.05, 2.3), Color(0.45, 0.7, 1.0, 0.28), 1.5), pos + Vector3(0, 0.04, 0)))
	nodes.append(put(Art.cyl(0.5, 2.4, Color(0.45, 0.7, 1.0, 0.16), 2.0), pos + Vector3(0, 1.2, 0)))
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 0.7, 1.0)
	l.light_energy = 1.4
	l.omni_range = 5.0
	nodes.append(put(l, pos + Vector3(0, 1.4, 0)))
	if has_models():
		nodes.append(model("grave/lantern_standing", pos + Vector3(-1.4, 0, -0.5), 0.9))
	add_label(pos + Vector3(0, 3.0, 0), label, Color(0.65, 0.82, 1.0))
	var it := add_interact(pos, 2.2, prompt, action)
	it["descent"] = true
	if hide:
		it["nodes"] = nodes
	return it

## 보물 상자: 등급마다 모양이 다르다. 0 나무 상자(일반) / 1 고급 상자 / 2 희귀 상자(금빛)
const CHEST_NAMES := ["나무 상자", "고급 상자", "희귀 상자"]
const CHEST_COLORS := [Color(0.85, 0.8, 0.7, 0.7), Color(0.45, 0.9, 0.55, 0.7), Color(0.45, 0.68, 1.0, 0.8)]
func add_chest(pos: Vector3, tier := 0) -> void:
	var nodes: Array = []
	var body: Node3D = null
	if ResourceLoader.exists("res://assets/models/dungeon/chest.glb"):
		# 모든 등급이 보물 상자 모양. 등급은 크기·빛깔·빛으로 구분한다
		var rot := 45.0 + float(_hash(pos) % 3) * 20.0
		body = model("dungeon/chest_gold" if tier >= 2 else "dungeon/chest", pos, [0.5, 0.56, 0.64][tier], rot)
		nodes.append(body)
	else:
		nodes.append(put(Art.box(Vector3(0.9, 0.6, 0.6), [Color(0.5, 0.35, 0.2), Color(0.3, 0.5, 0.3), Color(0.3, 0.4, 0.7)][tier]), pos + Vector3(0, 0.3, 0)))
	if tier >= 1:
		# 좋은 상자는 등급 빛이 돈다
		var l := OmniLight3D.new()
		l.light_color = CHEST_COLORS[tier]
		l.light_energy = 1.2 if tier == 1 else 1.9
		l.omni_range = 2.8 if tier == 1 else 3.8
		nodes.append(put(l, pos + Vector3(0, 0.9, 0)))
		var ring := Art.arc(0.85, 0.07, 360.0, CHEST_COLORS[tier])
		nodes.append(put(ring, pos + Vector3(0, 0.04, 0)))
	set_block(int(pos.x), int(pos.z), true)
	var it := add_interact(pos, 1.9, "%s 열기" % CHEST_NAMES[tier], Callable())
	it["nodes"] = nodes   # 시야에 들어올 때만 보인다
	it["chest"] = true
	it["tier"] = tier
	it["body"] = body
	it["action"] = _open_chest.bind(it, pos)

const CHEST_OPEN_SEC := 2.5
func _open_chest(it: Dictionary, pos: Vector3) -> void:
	# 처음 열 때만 시간이 걸린다(기본 2.5초). 그동안 움직이거나 맞으면 끊긴다. 한 번 연 상자는 바로 열린다
	if it.has("items"):
		main.hud.show_loot(it["items"], int(it["tier"]))
		return
	main.start_channel(maxf(0.8, CHEST_OPEN_SEC - 0.3 * float(Game.skill("hands"))), "%s 여는 중…" % CHEST_NAMES[int(it["tier"])], _chest_opened.bind(it, pos))

func _chest_opened(it: Dictionary, pos: Vector3) -> void:
	if not it.has("items"):
		it["items"] = main.roll_chest(pos, int(it["tier"]))
		it["label"] = "%s 다시 보기" % CHEST_NAMES[int(it["tier"])]
		# 한 번 연 상자는 뚜껑이 열린 채로 남는다
		var body: Node3D = it.get("body")
		if body != null and is_instance_valid(body):
			var lid := _find_lid(body)
			if lid:
				lid.rotation.x = deg_to_rad(-105.0)
	main.hud.show_loot(it["items"], int(it["tier"]))

func _find_lid(n: Node) -> Node3D:
	if n is Node3D and String(n.name).to_lower().ends_with("lid"):
		return n as Node3D
	for c in n.get_children():
		var r := _find_lid(c)
		if r:
			return r
	return null

## 함정 놓기
func add_trap(kind: String, pos: Vector3, dir := Vector3(0, 0, 1)) -> void:
	var tr := Trap.new()
	add_child(tr)
	tr.setup(main, self, kind, pos, dir)
	traps.append(tr)

## 매복 지점: 금 간 바닥과 뼛조각이 눈에 띄는 단서다
func add_ambush(pos: Vector3, n: int) -> void:
	var nodes: Array = []
	var crack := Art.fan(0.8, 360.0, Color(0.03, 0.02, 0.04, 0.55))
	crack.scale = Vector3(1.0, 1.0, 0.7)
	crack.rotation.y = float(_hash(pos) % 6)
	nodes.append(put(crack, pos + Vector3(0, 0.035, 0)))
	if has_models():
		nodes.append(model("grave/skull", pos + Vector3(0.3, 0.02, 0.2), 0.4, float(_hash(pos) % 360)))
	ambushes.append({"pos": pos, "n": n, "done": false, "nodes": nodes})

# ───────── 길 찾기 (마우스로 찍어 이동) ─────────
func line_clear(a: Vector3, b: Vector3, r: float) -> bool:
	var d := b - a
	d.y = 0
	var n := int(ceil(d.length() / 0.25))
	for i in range(1, n + 1):
		if not can_stand(a + d * (float(i) / float(n)), r):
			return false
	return true

func nearest_open(p: Vector3, from: Vector3) -> Vector3:
	var gx := int(floor(p.x))
	var gz := int(floor(p.z))
	if not is_blocked(gx, gz):
		return p
	var best := Vector3.INF
	var bd := 1e9
	for dz in range(-4, 5):
		for dx in range(-4, 5):
			if not is_blocked(gx + dx, gz + dz):
				var c := Vector3(gx + dx + 0.5, 0, gz + dz + 0.5)
				var sc := c.distance_to(p) + c.distance_to(from) * 0.05
				if sc < bd:
					bd = sc
					best = c
	return best

func find_path(from: Vector3, to: Vector3, r: float) -> Array:
	var goal := nearest_open(to, from)
	if goal == Vector3.INF:
		return []
	if not can_stand(goal, r):
		goal = Vector3(floor(goal.x) + 0.5, 0, floor(goal.z) + 0.5)
	if line_clear(from, goal, r):
		return [goal]
	var sx := int(floor(from.x))
	var sz := int(floor(from.z))
	var gx := int(floor(goal.x))
	var gz := int(floor(goal.z))
	if is_blocked(sx, sz):
		return []
	var prev := PackedInt32Array()
	prev.resize(gw * gh)
	prev.fill(-1)
	var start := sz * gw + sx
	var target := gz * gw + gx
	prev[target] = target
	var queue := PackedInt32Array([target])
	var head := 0
	var found := false
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if cur == start:
			found = true
			break
		var cx := cur % gw
		var cz := cur / gw
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nx := cx + dx
				var nz := cz + dz
				if is_blocked(nx, nz):
					continue
				if dx != 0 and dz != 0 and (is_blocked(cx + dx, cz) or is_blocked(cx, cz + dz)):
					continue
				var ni := nz * gw + nx
				if prev[ni] == -1:
					prev[ni] = cur
					queue.append(ni)
	if not found:
		return []
	var path: Array = []
	var c := prev[start]
	var guard := 0
	while c != target and guard < 4000:
		path.append(Vector3(c % gw + 0.5, 0, c / gw + 0.5))
		c = prev[c]
		guard += 1
	path.append(goal)
	# 지그재그를 펴서 곧게 만든다
	var out: Array = []
	var cur := from
	var i := 0
	while i < path.size():
		var j := mini(path.size() - 1, i + 14)
		while j > i and not line_clear(cur, path[j], r):
			j -= 1
		out.append(path[j])
		cur = path[j]
		i = j + 1
	return out


## 화면 밖 멀리 있는 불빛은 그리지 않는다 (불빛 하나마다 주변을 한 번 더 그리므로 많이 켜지면 렉이 생긴다)
func _fade_far_lights(n: Node) -> void:
	for c in n.get_children():
		if c is Light3D:
			var l := c as Light3D
			l.distance_fade_enabled = true
			l.distance_fade_begin = 40.0
			l.distance_fade_length = 6.0
		_fade_far_lights(c)
