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
var allow_auto := false
var is_dark := false
var env_cfg := {}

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

func add_label(pos: Vector3, text: String, color := Color(0.85, 0.9, 1.0)) -> void:
	labels.append({"pos": pos, "text": text, "color": color})

func put(mi: Node3D, pos: Vector3) -> Node3D:
	mi.position = pos
	add_child(mi)
	return mi

func ground(c: Color) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(gw + 60, gh + 60)
	mi.mesh = pm
	mi.material_override = Art.mat(c)
	put(mi, Vector3(gw * 0.5, 0, gh * 0.5))

func patch(x0: float, z0: float, x1: float, z1: float, c: Color) -> void:
	put(Art.box(Vector3(x1 - x0, 0.04, z1 - z0), c), Vector3((x0 + x1) * 0.5, 0.0, (z0 + z1) * 0.5))

func lamp(pos: Vector3, with_light := false) -> void:
	put(Art.box(Vector3(0.12, 1.5, 0.12), Color(0.16, 0.16, 0.18)), pos + Vector3(0, 0.75, 0))
	put(Art.box(Vector3(0.26, 0.3, 0.26), Color(0.5, 0.82, 1.0), 3.0), pos + Vector3(0, 1.6, 0))
	set_block(int(pos.x), int(pos.z), true)
	if with_light:
		var l := OmniLight3D.new()
		l.light_color = Color(0.55, 0.8, 1.0)
		l.light_energy = 1.4
		l.omni_range = 6.0
		put(l, pos + Vector3(0, 1.8, 0))

func dead_tree(pos: Vector3, h := 3.0) -> void:
	var c := Color(0.16, 0.14, 0.14)
	put(Art.box(Vector3(0.3, h, 0.3), c), pos + Vector3(0, h * 0.5, 0))
	var b1 := Art.box(Vector3(1.3, 0.14, 0.14), c)
	b1.rotation.z = 0.5
	put(b1, pos + Vector3(0.5, h * 0.75, 0))
	var b2 := Art.box(Vector3(1.0, 0.12, 0.12), c)
	b2.rotation.z = -0.6
	put(b2, pos + Vector3(-0.4, h * 0.6, 0.05))
	var b3 := Art.box(Vector3(0.12, 0.12, 0.9), c)
	b3.rotation.x = 0.5
	put(b3, pos + Vector3(0, h * 0.9, 0.3))
	set_block(int(pos.x), int(pos.z), true)

func tombstone(pos: Vector3) -> void:
	var c := Color(0.4, 0.42, 0.45).darkened(randf() * 0.25)
	var t := Art.box(Vector3(0.5, 0.8, 0.16), c)
	t.rotation.z = randf_range(-0.15, 0.15)
	put(t, pos + Vector3(0, 0.38, 0))
	set_block(int(pos.x), int(pos.z), true)

func house(x0: int, z0: int, x1: int, z1: int, wall: Color, roof: Color, h := 2.4) -> void:
	var w := float(x1 - x0)
	var d := float(z1 - z0)
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	put(Art.box(Vector3(w - 0.3, h, d - 0.3), wall), Vector3(cx, h * 0.5, cz))
	put(Art.prism(Vector3(w + 0.3, 1.6, d + 0.3), roof), Vector3(cx, h + 0.8, cz))
	# 문과 창 (남쪽 면)
	put(Art.box(Vector3(0.9, 1.5, 0.1), Color(0.22, 0.15, 0.1)), Vector3(cx, 0.75, z1 - 0.12))
	put(Art.box(Vector3(0.6, 0.5, 0.1), Color(1.0, 0.72, 0.35), 1.6), Vector3(cx - w * 0.28, 1.4, z1 - 0.12))
	block_rect(x0, z0, x1, z1)

func npc(pos: Vector3, npc_name: String, cfg: Dictionary, face := 0.0) -> Humanoid:
	var h := Humanoid.new()
	h.setup(cfg)
	h.rotation.y = face
	put(h, pos)
	add_label(pos + Vector3(0, 1.75, 0), npc_name, Color(0.98, 0.9, 0.62))
	set_block(int(pos.x), int(pos.z), true)
	return h

func portal_visual(pos: Vector3, c: Color) -> void:
	var ring := Art.cyl(1.0, 0.06, Color(c.r, c.g, c.b, 0.55), 2.0)
	put(ring, pos + Vector3(0, 0.05, 0))
	var beam := Art.cyl(0.5, 2.6, Color(c.r, c.g, c.b, 0.22), 2.0)
	put(beam, pos + Vector3(0, 1.3, 0))
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 1.6
	l.omni_range = 5.0
	put(l, pos + Vector3(0, 1.2, 0))
