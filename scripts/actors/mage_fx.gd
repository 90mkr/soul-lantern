class_name MageFx
extends RefCounted
## 마법사 이펙트 그림 도구 (이슈 #30, 2단계).
## 「어두운 먹 붓질 + 밝은 심」: 먹 자국·붓 고리·가시 별빛·찢어진 틈·육각 인장·마법진·문양이 새겨진 룬 조각.
## 그림은 assets/fx/mage/ (시연판의 문양·룬 글자 그리기 코드로 뽑은 것). MageKit이 불러 쓴다.

const INK := Color(0.086, 0.027, 0.133)
const VIO := Color(0.67, 0.46, 1.0)
const DEEP := Color(0.38, 0.19, 0.89)
const CORE := Color(0.97, 0.95, 1.0)
const SILVER := Color(0.82, 0.83, 0.92)
const PALE := Color(0.87, 0.81, 1.0)

var pl: Player

func _init(p: Player) -> void:
	pl = p

static func tex(n: String) -> Texture2D:
	return Art.tex("fx/mage/" + n)

static func _radial() -> Texture2D:
	if Art._radial == null:
		Art.flash_quad(Color.WHITE).free()
	return Art._radial

func _cam_basis() -> Basis:
	return (pl.main.cam as Camera3D).global_basis

static func rgba(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)

## 재질. add면 빛(더하기), 아니면 먹(덮기). depth를 끄면 벽·캐릭터 위에도 보인다
static func mat(t: Texture2D, c: Color, add: bool, depth := true, prio := 0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = t
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = not depth
	m.render_priority = prio
	return m

static var _q: QuadMesh
static var _g: PlaneMesh
static func _quad() -> QuadMesh:
	if _q == null:
		_q = QuadMesh.new()
		_q.size = Vector2(1, 1)
	return _q
static func _plane() -> PlaneMesh:
	if _g == null:
		_g = PlaneMesh.new()
		_g.size = Vector2(1, 1)
	return _g

static func _mi(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## 화면을 바라보는 판 (rot: 화면 안에서 돌리기)
func sprite(t: Texture2D, c: Color, add: bool, pos: Vector3, size: Vector2, rot := 0.0, depth := false, prio := 2) -> MeshInstance3D:
	var mi := _mi(_quad(), mat(t, c, add, depth, prio))
	mi.basis = _cam_basis() * Basis(Vector3(0, 0, 1), rot)
	mi.scale = Vector3(size.x, size.y, 1)
	mi.position = pos
	pl.zone.add_child(mi)
	return mi

## 바닥에 깔리는 판
func decal(t: Texture2D, c: Color, add: bool, pos: Vector3, size: float, rot := 0.0, y := 0.05, prio := 0) -> MeshInstance3D:
	var mi := _mi(_plane(), mat(t, c, add, true, prio))
	mi.position = Vector3(pos.x, y, pos.z)
	mi.rotation.y = rot
	mi.scale = Vector3(size, 1, size)
	pl.zone.add_child(mi)
	return mi

func grow(mi: Node3D, to: Vector3, dur: float, back := false) -> void:
	mi.create_tween().tween_property(mi, "scale", to, dur).set_trans(Tween.TRANS_BACK if back else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func spin(mi: Node3D, by: float, dur: float) -> void:
	mi.create_tween().tween_property(mi, "rotation:y", mi.rotation.y + by, dur)

## 서서히 나타난다 (투명도 0 → a)
func fade_in(mi: MeshInstance3D, a: float, dur: float, delay := 0.0) -> void:
	mi.create_tween().tween_property(mi.material_override, "albedo_color:a", a, dur).set_delay(delay)

## 서서히 사라지고 없어진다
func fade(mi: MeshInstance3D, dur: float, delay := 0.0) -> void:
	var tw := mi.create_tween()
	tw.tween_property(mi.material_override, "albedo_color:a", 0.0, dur).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)

# ───────── 기본 이펙트 ─────────
## 둥근 빛 (잠깐 번쩍)
func glow(pos: Vector3, c: Color, size: float, dur: float, a := 0.85) -> void:
	if pl.zone == null:
		return
	var s := sprite(_radial(), rgba(c, a), true, pos, Vector2(size, size))
	grow(s, Vector3(size * 0.3, size * 0.3, 1), dur)
	fade(s, dur)

## 가시 별빛: 먹색 가시가 먼저 번지고 그 위에 밝은 가시가 번쩍
func star(pos: Vector3, size: float, dur: float, c := CORE, ink := true) -> void:
	if pl.zone == null:
		return
	var rot := randf() * TAU
	var v := randi() % 2
	if ink:
		var d := sprite(tex("star_%d" % (1 - v)), rgba(INK, 0.88), false, pos, Vector2(size, size) * 0.55, rot + 0.5, true, 1)
		grow(d, Vector3(size * 1.35, size * 1.35, 1), dur * 0.6)
		fade(d, dur * 1.5, dur * 0.5)
	var b := sprite(tex("star_%d" % v), rgba(c, 1.0), true, pos, Vector2(size, size) * 0.35, rot, false, 3)
	grow(b, Vector3(size, size, 1), dur * 0.45)
	fade(b, dur * 0.8, dur * 0.25)
	glow(pos, VIO, size * 0.9, dur * 1.2, 0.7)
	glow(pos, CORE, size * 0.4, dur * 0.7, 1.0)

## 바닥에 튄 먹 자국 (오래 남았다 스며든다)
func ink_splat(pos: Vector3, r: float, dur: float, a := 0.82) -> void:
	if pl.zone == null:
		return
	var d := decal(tex("ink_%d" % (randi() % 3)), rgba(INK, a), false, pos, r * 1.1, randf() * TAU, 0.03, -2)
	grow(d, Vector3(r * 2.3, 1, r * 2.3), 0.12)
	fade(d, dur * 0.65, dur * 0.35)

## 붓으로 그은 고리가 퍼진다 (먹 고리 + 밝은 고리)
func brush_ring(pos: Vector3, r0: float, r1: float, dur: float, c := VIO, ink := true) -> void:
	if pl.zone == null:
		return
	var rot := randf() * TAU
	if ink:
		var d := decal(tex("brush_ring"), rgba(INK, 0.75), false, pos, r0 * 2.4, rot + 1.0, 0.04, -1)
		grow(d, Vector3(r1 * 2.5, 1, r1 * 2.5), dur)
		spin(d, -0.5, dur * 1.6)
		fade(d, dur * 1.1, dur * 0.5)
	var b := decal(tex("brush_ring"), rgba(c, 0.95), true, pos, r0 * 2.3, rot, 0.07, 1)
	grow(b, Vector3(r1 * 2.35, 1, r1 * 2.35), dur)
	spin(b, 0.6, dur)
	fade(b, dur * 0.7, dur * 0.3)

## 바닥에 찍히는 육각 인장 (가운데 문양: 0 멸 · 1 등 · 2 영)
func seal(pos: Vector3, r: float, dur: float, kind := 0, a := 1.0) -> void:
	if pl.zone == null:
		return
	var s := decal(tex("seal_%d" % (kind % 3)), Color(1, 1, 1, a), true, pos, r * 1.1, randf() * TAU, 0.06, 1)
	grow(s, Vector3(r * 2.2, 1, r * 2.2), minf(0.22, dur * 0.4), true)
	spin(s, 0.5, dur)
	fade(s, dur * 0.5, dur * 0.5)

## 공중에 번쩍 찍히는 문양 도장 (화면을 바라봄)
func stamp(pos: Vector3, size: float, dur: float, kind := 0, frame := true) -> void:
	if pl.zone == null:
		return
	var s := sprite(tex(("seal_%d" if frame else "emblem_%d") % (kind % 3)), Color(1, 1, 1, 1), true, pos, Vector2(size, size) * 0.45, 0.0, false, 3)
	grow(s, Vector3(size, size, 1), dur * 0.4, true)
	fade(s, dur * 0.5, dur * 0.5)

## 바닥에 번지는 빛
func pool(pos: Vector3, r: float, a: float, dur: float, c := VIO) -> void:
	if pl.zone == null:
		return
	var p := decal(_radial(), rgba(c, a), true, pos, r * 2.0, 0.0, 0.045, 0)
	fade(p, dur)

## 공간이 찢어진 틈 (세로): 먹색 틈이 벌어졌다 닫힌다
func rift(pos: Vector3, h: float, dur: float) -> void:
	if pl.zone == null:
		return
	var at := Vector3(pos.x, h * 0.5 + 0.1, pos.z)
	for spec: Array in [[0.5, rgba(INK, 0.92), false, 1], [0.34, rgba(VIO, 0.95), true, 2], [0.13, rgba(CORE, 1.0), true, 3]]:
		var s := sprite(tex("rift"), spec[1], spec[2], at, Vector2(h * float(spec[0]) * 0.1, h * 0.7), 0.0, false, int(spec[3]))
		var tw := s.create_tween()
		tw.tween_property(s, "scale", Vector3(h * float(spec[0]), h, 1), dur * 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "scale", Vector3(0.01, h * 1.15, 1), dur * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(s.queue_free)

## 바닥을 따라 그은 붓 획 (a → b)
func stroke(a: Vector3, b: Vector3, wid: float, c: Color, add: bool, y: float, prio: int) -> MeshInstance3D:
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var mi := _mi(_plane(), mat(tex("streak"), c, add, true, prio))
	mi.position = Vector3((a.x + b.x) * 0.5, y, (a.z + b.z) * 0.5)
	mi.rotation.y = atan2(-d.z, d.x)
	mi.scale = Vector3(d.length(), 1, wid)
	pl.zone.add_child(mi)
	return mi

## 공간 균열이 지나간 길: 먹색으로 찢어진 자국 + 보라 빛 + 흰 심
func tear(a: Vector3, b: Vector3, wid: float) -> void:
	if pl.zone == null:
		return
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var ln := d.length()
	if ln < 0.2:
		return
	var back := a - d.normalized() * 0.6
	var fwd := b + d.normalized() * 0.5
	var k := stroke(back, fwd, wid * 2.3, rgba(INK, 0.85), false, 0.035, -2)
	fade(k, 1.3, 0.5)
	var v := stroke(back, fwd, wid * 1.5, rgba(VIO, 0.95), true, 0.06, 0)
	v.create_tween().tween_property(v, "scale:z", wid * 0.2, 0.7).set_delay(0.1)
	fade(v, 0.6, 0.2)
	var w := stroke(back, fwd, wid * 0.5, rgba(CORE, 1.0), true, 0.08, 1)
	w.create_tween().tween_property(w, "scale:z", 0.02, 0.45).set_delay(0.08)
	fade(w, 0.4, 0.12)
	var steps := maxi(2, int(ln / 1.4))
	for i in steps:
		var p := a + d * (float(i) + 0.5) / float(steps)
		ink_splat(p + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), randf_range(0.5, 0.8), 1.8, 0.7)
		glow(p + Vector3(randf_range(-0.2, 0.2), randf_range(0.4, 1.3), randf_range(-0.2, 0.2)), VIO, randf_range(0.5, 0.9), 0.35)
	pool((a + b) * 0.5, ln * 0.6, 0.3, 0.5)

## 두 점을 잇는 룬 줄기 (먹색 굵은 획 + 밝은 심)
func link(a: Vector3, b: Vector3, dur: float) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 0.1 or pl.zone == null or absf(d.y / ln) > 0.97:
		return
	for spec: Array in [[0.2, rgba(INK, 0.7), false, 1.6], [0.1, rgba(VIO, 0.9), true, 1.0], [0.04, rgba(CORE, 1.0), true, 0.8]]:
		var bm := BoxMesh.new()
		bm.size = Vector3(float(spec[0]), float(spec[0]), ln)
		var bx := _mi(bm, mat(null, spec[1], spec[2], false, 1 if not bool(spec[2]) else 2))
		bx.position = (a + b) * 0.5
		pl.zone.add_child(bx)
		bx.look_at(b, Vector3.UP)
		bx.create_tween().tween_property(bx, "scale", Vector3(0.15, 0.15, 1), dur * float(spec[3]))
		fade(bx, dur * float(spec[3]))

## 빛기둥 (넓은 보라 + 가는 흰 심 + 둘레 빛)
func pillar(pos: Vector3, r: float, h: float, dur: float) -> void:
	if pl.zone == null:
		return
	for spec: Array in [[r, rgba(VIO, 0.5)], [r * 0.36, rgba(CORE, 0.95)]]:
		var cm := CylinderMesh.new()
		cm.top_radius = float(spec[0]) * 0.55
		cm.bottom_radius = float(spec[0])
		cm.height = h
		cm.radial_segments = 20
		cm.rings = 1
		var col := _mi(cm, mat(null, spec[1], true, false, 2))
		col.position = Vector3(pos.x, h * 0.5, pos.z)
		pl.zone.add_child(col)
		col.create_tween().tween_property(col, "scale", Vector3(0.04, 1.0, 0.04), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fade(col, dur)
	var g := sprite(_radial(), rgba(VIO, 0.55), true, Vector3(pos.x, h * 0.42, pos.z), Vector2(r * 4.5, h * 1.1))
	grow(g, Vector3(r * 1.2, h * 1.1, 1), dur)
	fade(g, dur)

## 흩날리는 룬 글자 조각
func glyph_bits(pos: Vector3, n: int, spread: float) -> void:
	if pl.zone == null:
		return
	for i in n:
		var an := randf() * TAU
		var s := sprite(tex("glyphs"), rgba(PALE, 0.95), true, pos, Vector2(0.42, 0.42), randf() * TAU, false, 3)
		var k := randi() % 4
		var m := s.material_override as StandardMaterial3D
		m.uv1_scale = Vector3(0.5, 0.5, 1)
		m.uv1_offset = Vector3(0.5 * (k % 2), 0.5 * (k >> 1), 0)
		var to := pos + Vector3(cos(an) * spread * randf_range(0.5, 1.0), randf_range(0.6, 2.0), sin(an) * spread * randf_range(0.5, 1.0))
		var dur := randf_range(0.45, 0.8)
		s.create_tween().tween_property(s, "position", to, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fade(s, dur * 0.6, dur * 0.4)

## 큰 타격 한 묶음: 가시 별빛 + 먹 자국 + 붓 고리 + 바닥 빛
func burst(pos: Vector3, size: float, ink_r: float) -> void:
	star(pos + Vector3(0, 1.0, 0), size, 0.24)
	ink_splat(pos, ink_r, 2.0)
	brush_ring(pos, ink_r * 0.25, ink_r * 1.1, 0.34)
	pool(pos, ink_r * 2.2, 0.45, 0.4)

# ───────── 룬 조각 (세로로 긴 입체 육각 판 + 문양) ─────────
const BEVEL := [Color("8f6ee8"), Color("40288a"), Color("170a2e"), Color("2b185e"), Color("7052cc"), Color("d6c4ff")]
const SIDEC := [Color("6648b8"), Color("32206c"), Color("170b30"), Color("1d0e3a"), Color("3f2a86"), Color("7d60cc")]

static var _plate_mesh: Dictionary = {}
static var _plate_mat: StandardMaterial3D

## 반너비 w · 반높이 h · 두께 t 의 육각 판 (앞뒤 빗면 6조각씩, 면마다 명암을 칠해 둠)
static func plate_mesh(w: float, h: float, t: float) -> ArrayMesh:
	var key := "%.3f|%.3f|%.3f" % [w, h, t]
	if _plate_mesh.has(key):
		return _plate_mesh[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := w * 0.38
	var o: Array = [Vector2(0, h), Vector2(w, 0.52 * h), Vector2(w, -0.52 * h), Vector2(0, -h), Vector2(-w, -0.52 * h), Vector2(-w, 0.52 * h)]
	var iy := 0.52 * h - b * 0.3
	var n: Array = [Vector2(0, h - b * 1.25), Vector2(w - b, iy), Vector2(w - b, -iy), Vector2(0, -(h - b * 1.25)), Vector2(-(w - b), -iy), Vector2(-(w - b), iy)]
	var zf := t * 0.5
	var zr := t * 0.22   # 테두리(빗면 바깥쪽) 높이
	var tri := func(p0: Vector3, c0: Color, p1: Vector3, c1: Color, p2: Vector3, c2: Color) -> void:
		st.set_color(c0); st.add_vertex(p0)
		st.set_color(c1); st.add_vertex(p1)
		st.set_color(c2); st.add_vertex(p2)
	var face_c := Color("3b2386")
	var face_e := Color("140929")
	for side: float in [1.0, -1.0]:
		for k in 6:
			var k1 := (k + 1) % 6
			var o0 := Vector3(o[k].x, o[k].y, zr * side)
			var o1 := Vector3(o[k1].x, o[k1].y, zr * side)
			var n0 := Vector3(n[k].x, n[k].y, zf * side)
			var n1 := Vector3(n[k1].x, n[k1].y, zf * side)
			var bc: Color = BEVEL[k]
			tri.call(o0, bc, o1, bc, n1, bc)
			tri.call(o0, bc, n1, bc, n0, bc)
			tri.call(Vector3(0, 0, zf * side), face_c, n0, face_e, n1, face_e)
	for k in 6:
		var k1 := (k + 1) % 6
		var sc: Color = SIDEC[k]
		var f0 := Vector3(o[k].x, o[k].y, zr)
		var f1 := Vector3(o[k1].x, o[k1].y, zr)
		var b0 := Vector3(o[k].x, o[k].y, -zr)
		var b1 := Vector3(o[k1].x, o[k1].y, -zr)
		tri.call(f0, sc, b0, sc, b1, sc)
		tri.call(f0, sc, b1, sc, f1, sc)
	var mesh := st.commit()
	_plate_mesh[key] = mesh
	return mesh

## 룬 조각 하나. kind 0 멸 · 1 등 · 2 영. 앞뒤 면에 문양이 빛난다
func plate(w: float, h: float, kind: int, glow_a := 0.4) -> Node3D:
	var root := Node3D.new()
	var t := w * 0.62
	if _plate_mat == null:
		_plate_mat = StandardMaterial3D.new()
		_plate_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_plate_mat.vertex_color_use_as_albedo = true
		_plate_mat.vertex_color_is_srgb = true
		_plate_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.add_child(_mi(plate_mesh(w, h, t), _plate_mat))
	var et := tex("emblem_s_%d" % (kind % 3))
	for side: float in [1.0, -1.0]:
		var e := _mi(_quad(), mat(et, Color(1, 1, 1, 1), true, true, 2))
		e.position = Vector3(0, 0, (t * 0.5 + 0.015) * side)
		e.scale = Vector3(w * 2.9, w * 2.9, 1)
		if side < 0.0:
			e.rotation.y = PI
		root.add_child(e)
	if glow_a > 0.0:
		var g := Art.flash_quad(rgba(VIO, glow_a))
		g.scale = Vector3.ONE * h * 3.2
		(g.material_override as StandardMaterial3D).render_priority = 1
		root.add_child(g)
	return root

## 룬 조각이 터지며 사라진다
func plate_pop(node: Node3D, dur := 0.3) -> void:
	if not is_instance_valid(node):
		return
	var tw := node.create_tween()
	tw.tween_property(node, "scale", node.scale * 1.8, dur * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector3.ONE * 0.01, dur * 0.6)
	tw.tween_callback(node.queue_free)

# ───────── 날아가는 룬의 꼬리 (탄에 붙어 다닌다) ─────────
## node의 +Z가 날아가는 방향일 때, 뒤로 끌리는 먹색 꼬리 + 밝은 꼬리
func add_trail(node: Node3D, length: float, wid: float, c := VIO) -> void:
	for spec: Array in [[1.25, 1.9, rgba(INK, 0.7), false, -0.06, 1], [1.0, 1.0, rgba(c, 0.95), true, 0.0, 2], [0.7, 0.35, rgba(CORE, 1.0), true, 0.02, 3]]:
		var ln := length * float(spec[0])
		var mi := _mi(_plane(), mat(tex("streak"), spec[2], spec[3], false, int(spec[5])))
		mi.rotation.y = PI * 0.5
		mi.scale = Vector3(ln, 1, wid * float(spec[1]))
		mi.position = Vector3(0, float(spec[4]), -ln * 0.5 + 0.15)
		node.add_child(mi)
