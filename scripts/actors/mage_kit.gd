class_name MageKit
extends RefCounted
## 마법사 전용 기술 (황혼의 룬 술사, 이슈 #30).
## 영웅이 마법사일 때만 Player가 만들어 쓴다. 기사·바바리안·도적은 그대로 검사 기술.
## 수치는 시연판(rune-fx-preview) 임시값 그대로 — 해 보시면서 맞춘다.

const SKILLS := [
	{"name": "룬 파편", "cd": 4.0, "desc": "룬 파편 3개를 쏜다 (하나 0.8배)"},
	{"name": "번지는 낙인", "cd": 6.0, "desc": "룬 구체 + 낙인, 주변으로 번짐"},
	{"name": "공간 균열", "cd": 8.0, "desc": "순간이동, 지나간 길에 균열 피해"},
	{"name": "황혼의 마법진", "cd": 18.0, "desc": "1초 뒤 큰 피해 + 기절"},
]
const BASIC_RANGE := 7.5     # 평타 사거리
const BASIC_MULT := [1.0, 1.0, 1.4]
const BASIC_CD := [0.4, 0.4, 0.52]
const Q_RANGE := 10.0
const Q_MULT := 0.8
const W_RANGE := 8.5
const W_MULT := 0.8
const MARK_SEC := 6.0
const SPREAD_R := 3.2        # 낙인이 번지는 거리 (이미 낙인이 있으면 5.5)
const SPREAD_R2 := 5.5
const POP_MULT := 1.2        # 낙인 터뜨리기
const E_RANGE := 8.0
const E_MULT := 1.2
const E_WIDTH := 0.95
const R_RANGE := 10.0
const R_RADIUS := 4.2
const R_MULT := 3.5
const R_STUN := 0.8
const R_BUILD := 1.0

const VIO := Color(0.67, 0.46, 1.0)
const DEEP := Color(0.38, 0.19, 0.89)
const CORE := Color(0.97, 0.95, 1.0)
const SILVER := Color(0.82, 0.83, 0.92)
const PALE := Color(0.87, 0.81, 1.0)

var pl: Player
var bolts: Array = []           # 날아가는 룬 {kind, node, pos, dir, speed, left, tgt, mult, step, hit, pierce, tr}
var marks: Dictionary = {}      # Monster → {t, node}
var orbit_nodes: Array = []     # 몸 둘레를 도는 황혼의 룬 3개
var orbit_ph := 0.0
var orbit_n := 0

func _init(p: Player) -> void:
	pl = p

# ───────── 공용 ─────────
static func emp_of(p: Player) -> bool:
	return p.awaken_t > 0.0

func _los(a: Vector3, b: Vector3) -> bool:
	return pl.zone.line_clear(a, b, 0.05)

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

func _alive(m: Variant) -> bool:
	return is_instance_valid(m) and m is Monster and not (m as Monster).dead

func _head(m: Monster) -> Vector3:
	return m.position + Vector3(0, 2.05 * m.vis.base_s, 0)

func _chest(m: Monster) -> Vector3:
	return m.position + Vector3(0, 0.95 * m.vis.base_s, 0)

## 사거리 안·보이는 곳의 적. dir가 있으면 그쪽에 가까운 적을 고른다 (strict면 40° 밖은 제외)
func pick_target(rng: float, dir: Vector3, strict := false, from := Vector3.INF) -> Monster:
	var o := pl.position if from == Vector3.INF else from
	var best: Monster = null
	var bs := 1e9
	for m: Monster in pl.zone.monsters:
		if m.dead:
			continue
		var d := _flat(m.position - o)
		var dist := d.length() - m.radius
		if dist > rng or not _los(pl.position, m.position):
			continue
		var score := dist
		if dir.length() > 0.1 and d.length() > 0.05:
			var ang := rad_to_deg(dir.angle_to(d.normalized()))
			if strict and ang > 40.0:
				continue
			score += ang * 0.08
		if score < bs:
			bs = score
			best = m
	return best

## 마우스가 가리키는 땅(없으면: 앞쪽 적 → 바라보는 쪽)
func _aim_point(rng: float) -> Vector3:
	if bool(pl.intent.get("aim_pt_ok", false)):
		var v := _flat(pl.intent["aim_pt"] as Vector3 - pl.position)
		if v.length() > rng:
			v = v.normalized() * rng
		return pl.position + v
	var dir := _aim_dir()
	var m := pick_target(rng, dir, true)
	if m:
		return _flat(m.position) + Vector3(0, pl.position.y, 0)
	return pl.position + dir * rng * 0.6

func _aim_dir() -> Vector3:
	var a: Vector3 = pl.intent["aim"]
	if a.length() > 0.1:
		return _flat(a).normalized()
	return pl.facing

# ───────── 평타: 손끝에서 작은 룬 조각 (따라가는 탄) ─────────
func basic() -> void:
	var aim: Vector3 = pl.intent["aim_atk"] if (pl.intent["aim_atk"] as Vector3).length() > 0.1 else pl.intent["aim"]
	aim = _flat(aim)
	var tgt: Monster = null
	if pl.main._valid_target():
		var at: Monster = pl.main.attack_target
		if _flat(at.position - pl.position).length() - at.radius <= BASIC_RANGE + 0.5 and _los(pl.position, at.position):
			tgt = at
	if tgt == null:
		tgt = pick_target(BASIC_RANGE, aim, aim.length() > 0.1)
	var dir := pl.facing
	if tgt:
		dir = _flat(tgt.position - pl.position).normalized()
	elif aim.length() > 0.1:
		dir = aim.normalized()
	pl.facing = dir
	var chain := pl.combo_t > 0.0
	if pl.combo_t <= 0.0:
		pl.combo_i = 0
	var step := pl.combo_i
	pl.combo_i = (pl.combo_i + 1) % 3
	var fast := (0.75 if pl.awaken_t > 0.0 else 1.0) * Game.aspd_time_mult()
	pl.atk_cd = float(BASIC_CD[step]) * fast
	pl.lock_t = 0.16 * fast
	pl.combo_t = pl.atk_cd + 0.6
	var t_hit := 0.12 * fast
	if pl.vis.has_method("play_combo"):
		pl.vis.play_combo(step, t_hit, chain)
	else:
		pl.vis.play_attack(t_hit)
	pl.main.sfx.play("wave", -9.0, 1.5 + 0.12 * step)
	pl._after(t_hit, _fire_basic.bind(dir, tgt, step))

func _fire_basic(dir: Vector3, tgt: Variant, step: int) -> void:
	var hand := _hand(dir)
	_flash(hand, PALE, 0.5 if step < 2 else 0.8, 0.12)
	var tgts: Array = [tgt]
	var n := 1
	if pl.awaken_t > 0.0:   # 해방: 가까운 적 3명에게 갈라져 날아간다
		n = 3
		if _alive(tgt):
			var others: Array = []
			for m: Monster in pl.zone.monsters:
				if m != tgt and not m.dead and m.position.distance_to(pl.position) <= 8.5 and _los(pl.position, m.position):
					others.append(m)
			others.sort_custom(func(a: Monster, b: Monster) -> bool: return a.position.distance_to(tgt.position) < b.position.distance_to(tgt.position))
			for m: Monster in others.slice(0, 2):
				tgts.append(m)
	for i in n:
		var t2: Variant = tgts[i % tgts.size()]
		var side := 0.0 if n == 1 else (i - 1) * 0.55
		var d2 := dir.rotated(Vector3.UP, side)
		var mult := float(BASIC_MULT[step]) * (1.0 if i == 0 else 0.5)
		_spawn("bolt", hand, d2, 26.0, BASIC_RANGE + 1.0 if not _alive(t2) else 99.0, t2, mult, step, false, 0.75 if step == 2 else 0.55)

# ───────── 기술 ─────────
func skill(i: int, em: float, was_emp: bool) -> void:
	var emp := was_emp or pl.awaken_t > 0.0
	if emp:
		em = 1.5
	match i:
		0: _cast_q(em, emp)
		1: _cast_w(em, emp)
		2: _cast_e(em, emp)
		3: _cast_r(em, emp)

## Q 룬 파편: 3개(강화 5개 · 관통)를 차례로. 낙인 있는 적을 맞히면 낙인이 터져 주변 낙인으로 튄다
func _cast_q(em: float, emp: bool) -> void:
	var tgt := pick_target(Q_RANGE, _aim_dir(), true)
	var dir := _aim_dir()
	if bool(pl.intent.get("aim_pt_ok", false)):
		var v := _flat(pl.intent["aim_pt"] as Vector3 - pl.position)
		if v.length() > 0.3:
			dir = v.normalized()
	elif tgt:
		dir = _flat(tgt.position - pl.position).normalized()
	pl.facing = dir
	pl.lock_t = 0.32
	pl.vis.play_attack(0.18)
	pl.main.sfx.play("wave", -4.0, 1.25)
	var n := 5 if emp else 3
	var order := [1, 0, 2] if n == 3 else [2, 1, 3, 0, 4]
	var hand := _hand(dir)
	_flash(hand, VIO, 1.0, 0.25)
	for k in n:
		var idx: int = order[k]
		var u := 0.0 if n == 1 else float(idx) / float(n - 1) - 0.5
		var side := dir.cross(Vector3.UP).normalized() * u * (1.5 if n == 3 else 2.2)
		var start := hand + side + Vector3(0, 0.3 * cos(u * PI), 0)
		var aimp := pl.position + dir * Q_RANGE
		var d2 := _flat(aimp - start).normalized()
		pl._after(0.13 + k * 0.06, _spawn.bind("lance", start, d2, 34.0, Q_RANGE, null, Q_MULT * em, 0, emp, 0.7 * (1.3 if emp else 1.0)))

## W 번지는 낙인: 룬 구체 0.8배 + 낙인 6초, 3.2 안의 적에게 번짐(이미 낙인이 있었으면 5.5 · 번질 때 0.4배)
func _cast_w(em: float, emp: bool) -> void:
	var pt := _aim_point(W_RANGE)
	var tgt: Monster = null
	var bd := 3.0
	for m: Monster in pl.zone.monsters:
		if m.dead or m.position.distance_to(pl.position) > W_RANGE + m.radius or not _los(pl.position, m.position):
			continue
		var d := _flat(m.position - pt).length()
		if d < bd:
			bd = d
			tgt = m
	var dir := _flat((tgt.position if tgt else pt) - pl.position)
	dir = dir.normalized() if dir.length() > 0.1 else pl.facing
	pl.facing = dir
	pl.lock_t = 0.24
	pl.vis.play_attack(0.12)
	pl.main.sfx.play("charge", -6.0, 1.6)
	var hand := _hand(dir)
	_flash(hand, VIO, 0.9, 0.2)
	var left := 99.0 if tgt else maxf(1.5, _flat(pt - pl.position).length())
	pl._after(0.1, _spawn.bind("orb", hand, dir, 19.0, left, tgt, W_MULT * em, 0, emp, 1.0))

## E 공간 균열: 마우스 쪽으로 최대 8(강화 10.4) 순간이동. 벽은 못 넘는다. 지나간 길의 적에게 1.2배
func _cast_e(em: float, emp: bool) -> void:
	var maxd := E_RANGE * (1.3 if emp else 1.0)
	var pt := _aim_point(maxd)
	var to := _flat(pt - pl.position)
	var dir := to.normalized() if to.length() > 0.3 else _aim_dir()
	var want := clampf(to.length(), 2.0, maxd) if to.length() > 0.3 else maxd
	var origin := pl.position
	var dest := origin
	var d := 0.25
	while d <= want + 0.001:
		var p := origin + dir * d
		if not pl.zone.can_stand(p, Player.RADIUS) or not _los(origin, p):
			break
		dest = p
		d += 0.25
	pl.facing = dir
	pl.invuln = maxf(pl.invuln, 0.3)
	pl.lock_t = 0.18
	pl.lunge = Vector3.ZERO
	pl.main.move_path.clear()
	pl.main.sfx.play("dash", -2.0, 1.35)
	_seal(origin, 1.1, VIO, 0.6)
	_flash(origin + Vector3(0, 1.0, 0), VIO, 1.6, 0.25)
	pl.position = dest
	var len := _flat(dest - origin).length()
	_seal(dest, 1.3, PALE, 0.7)
	_flash(dest + Vector3(0, 1.0, 0), CORE, 1.8, 0.22)
	pl.main.fx_ring(dest, 2.4, Color(VIO.r, VIO.g, VIO.b, 0.55), 0.35)
	pl.main.add_shake(0.22)
	if len < 0.3:
		return
	_tear(origin, dest, E_WIDTH * (1.3 if emp else 1.0))
	var wid := E_WIDTH * (1.3 if emp else 1.0)
	var n := 0
	for m: Monster in pl.zone.monsters.duplicate():
		if m.dead:
			continue
		var rel := _flat(m.position - origin)
		var along := clampf(rel.dot(dir), 0.0, len)
		var perp := (rel - dir * along).length()
		if perp <= wid + m.radius:
			n += 1
			pl._after(along / len * 0.12, _rift_hit.bind(m, E_MULT * em, dir))
	if n > 0:
		pl.gain_orb(0.08 * minf(4.0, float(n)))
		pl.main.add_floater(dest + Vector3(0, 2.4, 0), "균열 %d" % n, PALE, false)

func _rift_hit(m: Variant, mult: float, dir: Vector3) -> void:
	if not _alive(m):
		return
	pl.main.deal(m, mult, dir, 0.0, 6.0)
	_flash(_chest(m), VIO, 1.2, 0.18)

## R 황혼의 마법진: 땅에 마법진(반지름 4.2) → 1초 뒤 빛기둥 3.5배 + 기절 0.8초, 안의 낙인 전부 터짐(+1.2배)
func _cast_r(em: float, emp: bool) -> void:
	var pt := _aim_point(R_RANGE)
	# 벽 너머에는 못 연다: 보이는 곳까지 당긴다
	var o := pl.position
	var to := _flat(pt - o)
	if to.length() > 0.2 and not _los(o, pt):
		var good := o
		var d := 0.0
		while d <= to.length():
			var p := o + to.normalized() * d
			if not _los(o, p):
				break
			good = p
			d += 0.3
		pt = good
	pt.y = 0.0
	var r := R_RADIUS * (1.3 if emp else 1.0)
	if to.length() > 0.2:
		pl.facing = to.normalized()
	pl.lock_t = 0.6
	pl.vis.play_attack(0.3)
	pl.main.sfx.play("charge", -2.0, 0.8)
	_flash(pl.position + Vector3(0, 2.0, 0), VIO, 1.4, 0.45)
	var nodes: Array = []
	# 바닥 원판(옅게) + 바깥 고리 + 안쪽 고리 + 육각 고리 + 하늘 고리
	var disc := _mesh(_ring_mesh(r, r, 48), _add_mat(Color(DEEP.r, DEEP.g, DEEP.b, 0.0)))
	disc.position = pt + Vector3(0, 0.05, 0)
	nodes.append(disc)
	var specs := [[r, 0.16, 64, VIO, 0.05, 1.0], [r * 0.72, 0.07, 48, PALE, 0.06, -1.6], [r * 0.95, 0.1, 6, SILVER, 0.07, 0.7], [r * 0.5, 0.08, 6, VIO, 0.08, -0.9], [r * 0.8, 0.12, 48, VIO, 6.5, 0.5]]
	for s: Array in specs:
		var ring := _mesh(_ring_mesh(float(s[0]), float(s[1]), int(s[2])), _add_mat(Color((s[3] as Color).r, (s[3] as Color).g, (s[3] as Color).b, 0.0), float(s[4]) < 1.0))
		ring.position = pt + Vector3(0, float(s[4]), 0)
		ring.set_meta("spin", float(s[5]))
		nodes.append(ring)
	# 둘레에 솟는 룬 조각 6개
	for k in 6:
		var an := k * TAU / 6.0
		var c := _crystal(0.15, 0.7, k % 3)
		c.position = pt + Vector3(cos(an) * r * 1.1, -0.6, sin(an) * r * 1.1)
		c.set_meta("rise", true)
		nodes.append(c)
	for nd: Node3D in nodes:
		pl.zone.add_child(nd)
	var tw := pl.zone.create_tween().set_parallel(true)
	for nd: Node3D in nodes:
		if nd.has_meta("rise"):
			tw.tween_property(nd, "position:y", 1.3, R_BUILD * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			continue
		var m := (nd as MeshInstance3D).material_override as StandardMaterial3D
		var a := 0.22 if nd == disc else 0.9
		tw.tween_property(m, "albedo_color:a", a, R_BUILD * 0.6)
		nd.scale = Vector3(0.3, 1, 0.3) if nd != disc else Vector3.ONE
		tw.tween_property(nd, "scale", Vector3.ONE, R_BUILD * 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(nd, "rotation:y", float(nd.get_meta("spin", 0.0)) * 1.6, R_BUILD + 0.5)
	pl._after(R_BUILD, _r_boom.bind(pt, r, em, nodes))

func _r_boom(pt: Vector3, r: float, em: float, nodes: Array) -> void:
	if pl.zone == null:
		return
	pl.main.sfx.play("explosion", -1.0, 0.85)
	pl.main.sfx.play("awaken", -6.0, 1.3)
	pl.main.add_shake(0.55)
	pl.main.hitstop(0.09)
	# 빛기둥 (넓은 보라 + 가는 흰 심)
	for spec: Array in [[r * 0.55, Color(VIO.r, VIO.g, VIO.b, 0.55)], [r * 0.2, Color(CORE.r, CORE.g, CORE.b, 0.9)]]:
		var col := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(spec[0]) * 0.6
		cm.bottom_radius = float(spec[0])
		cm.height = 12.0
		cm.radial_segments = 24
		cm.rings = 1
		col.mesh = cm
		col.material_override = _add_mat(spec[1], false)
		col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		col.position = pt + Vector3(0, 6.0, 0)
		pl.zone.add_child(col)
		var tw := col.create_tween().set_parallel(true)
		tw.tween_property(col, "scale", Vector3(0.05, 1.0, 0.05), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(col.material_override, "albedo_color:a", 0.0, 0.45)
		tw.chain().tween_callback(col.queue_free)
	pl.main.fx_impact(pt + Vector3(0, 1.0, 0), CORE, 4.5)
	pl.main.fx_ring(pt, r * 1.15, Color(PALE.r, PALE.g, PALE.b, 0.7), 0.35)
	pl.main.fx_sparks(pt + Vector3(0, 0.6, 0), Vector3.ZERO, 22, PALE, 9.0, 12.0, 0.6)
	_seal(pt, r * 0.9, VIO, 1.0)
	if pl.main.has_method("_hit_barrels"):
		pl.main._hit_barrels(pt, r)
	var n := 0
	for m: Monster in pl.zone.monsters.duplicate():
		if m.dead:
			continue
		var d := _flat(m.position - pt)
		if d.length() <= r + m.radius * 0.5 and (d.length() < 0.9 or _los(pt, m.position)):
			n += 1
			pl.main.deal(m, R_MULT * em, d.normalized() if d.length() > 0.01 else Vector3(0, 0, 1), R_STUN, 8.0)
			if marks.has(m):
				pl._after(0.1, _pop.bind(m, POP_MULT, Vector3.ZERO, false))
	if n > 0:
		pl.gain_orb(0.1 * minf(4.0, float(n)))
	for nd: Node3D in nodes:
		if not is_instance_valid(nd):
			continue
		var mi := nd as MeshInstance3D
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi.material_override, "albedo_color:a", 0.0, 0.5)
		if nd.has_meta("rise"):
			tw.tween_property(nd, "scale", Vector3(0.2, 0.2, 0.2), 0.3)
		else:
			tw.tween_property(nd, "scale", nd.scale * 1.2, 0.5)
		tw.chain().tween_callback(nd.queue_free)

# ───────── 낙인 ─────────
func mark(m: Monster) -> void:
	if not _alive(m):
		return
	if marks.has(m):
		marks[m]["t"] = MARK_SEC
		return
	var node := _crystal(0.07, 0.3, 0)
	pl.zone.add_child(node)
	node.position = _head(m)
	var glow := Art.flash_quad(Color(VIO.r, VIO.g, VIO.b, 0.5))
	glow.scale = Vector3(0.9, 0.9, 0.9)
	node.add_child(glow)
	marks[m] = {"t": MARK_SEC, "node": node}
	_seal(m.position, 0.9, VIO, 0.4)
	pl.main.sfx.play("rune_set", -10.0, 1.5)

func _unmark(m: Variant) -> void:
	if not marks.has(m):
		return
	var nd: Node = marks[m]["node"]
	if is_instance_valid(nd):
		nd.queue_free()
	marks.erase(m)

## 낙인 터뜨리기. chain이면 3.2 안의 다른 낙인으로 튄다
func _pop(m: Variant, mult: float, dir: Vector3, chain: bool) -> void:
	if not marks.has(m):
		return
	_unmark(m)
	if not _alive(m):
		return
	var c := _chest(m)
	_flash(c, CORE, 1.6, 0.25)
	pl.main.fx_sparks(c, Vector3.ZERO, 10, PALE, 6.0, 10.0, 0.45)
	_seal(m.position, 1.6, VIO, 0.5)
	pl.main.deal(m, mult, dir if dir.length() > 0.1 else Vector3(0, 0, 1), 0.0, 4.0)
	if not chain:
		return
	for o: Variant in marks.keys():
		if _alive(o) and (o as Monster).position.distance_to(m.position) <= SPREAD_R:
			_link(c, _chest(o), 0.25)
			pl._after(0.12, _pop.bind(o, mult, _flat((o as Monster).position - m.position).normalized(), true))

# ───────── 날아가는 룬 ─────────
func _spawn(kind: String, pos: Vector3, dir: Vector3, speed: float, left: float, tgt: Variant, mult: float, step: int, pierce: bool, size: float) -> void:
	if pl.zone == null:
		return
	var node := Node3D.new()
	pl.zone.add_child(node)
	node.position = pos
	if kind == "orb":
		var g := Art.flash_quad(Color(VIO.r, VIO.g, VIO.b, 0.85))
		g.scale = Vector3.ONE * 1.3
		node.add_child(g)
		var g2 := Art.flash_quad(Color(CORE.r, CORE.g, CORE.b, 0.9))
		g2.scale = Vector3.ONE * 0.5
		node.add_child(g2)
		var c := _crystal(0.08, 0.34, 0)
		c.set_meta("spin", true)
		node.add_child(c)
	else:
		var c := _crystal(0.055 * size * 1.6, 0.5 * size, step % 3)
		c.rotation = Vector3(PI * 0.5, 0, 0)
		node.add_child(c)
		var g := Art.flash_quad(Color(VIO.r, VIO.g, VIO.b, 0.7))
		g.scale = Vector3.ONE * 0.9 * size
		node.add_child(g)
	node.rotation.y = atan2(dir.x, dir.z)
	bolts.append({"kind": kind, "node": node, "pos": pos, "dir": dir, "speed": speed, "left": left, "tgt": tgt, "mult": mult, "step": step, "hit": [], "pierce": pierce, "tr": 0.0, "size": size, "homing": _alive(tgt)})

func _update_bolts(delta: float) -> void:
	for b: Dictionary in bolts.duplicate():
		var node: Node3D = b["node"]
		if not is_instance_valid(node):
			bolts.erase(b)
			continue
		var pos: Vector3 = b["pos"]
		var dir: Vector3 = b["dir"]
		var tgt: Monster = null
		if _alive(b["tgt"]):
			tgt = b["tgt"]
		elif bool(b["homing"]):   # 쫓던 적이 쓰러지면 조금 더 날아가다 사라진다
			b["homing"] = false
			b["tgt"] = null
			b["left"] = minf(float(b["left"]), 2.0)
		var st := float(b["speed"]) * delta
		var hit: Monster = null
		if tgt:
			var to := _flat(tgt.position - pos)
			var turn := minf(1.0, delta * (16.0 if b["kind"] == "bolt" else 9.0))
			dir = dir.lerp(to.normalized(), turn).normalized()
			pos.y = lerpf(pos.y, _chest(tgt).y, minf(1.0, delta * 8.0))
			if to.length() < st + tgt.radius * 0.8:
				hit = tgt
		else:
			var hits: Array = b["hit"]
			for m: Monster in pl.zone.monsters:
				if m.dead or hits.has(m):
					continue
				var rel := _flat(m.position - pos)
				var along := rel.dot(dir)
				var perp := (rel - dir * along).length()
				if along < 0.5 and along > -st - 0.4 and perp < m.radius + 0.4:
					hit = m
					break
		pos += dir * st
		b["left"] = float(b["left"]) - st
		b["pos"] = pos
		b["dir"] = dir
		node.position = pos
		node.rotation.y = atan2(dir.x, dir.z)
		for ch: Node in node.get_children():
			if ch.has_meta("spin"):
				(ch as Node3D).rotation.y += delta * 9.0
		# 꼬리 빛
		b["tr"] = float(b["tr"]) - delta
		if float(b["tr"]) <= 0.0:
			b["tr"] = 0.03
			_flash(pos - dir * 0.3, VIO if b["kind"] != "bolt" else PALE, 0.45 * float(b["size"]) * (1.6 if b["kind"] == "orb" else 1.0), 0.18)
		if hit:
			(b["hit"] as Array).append(hit)
			_impact(b, hit)
			if not (b["kind"] == "lance" and bool(b["pierce"])):
				bolts.erase(b)
				node.queue_free()
				continue
		var blocked := pl.zone.is_blocked(int(floor(pos.x)), int(floor(pos.z)))
		if float(b["left"]) <= 0.0 or blocked:
			if b["kind"] == "orb":
				_impact(b, null)
			else:
				_flash(pos, VIO, 0.7, 0.15)
			bolts.erase(b)
			node.queue_free()

func _impact(b: Dictionary, m: Monster) -> void:
	var dir: Vector3 = b["dir"]
	var kind: String = b["kind"]
	if kind == "bolt":
		var big := int(b["step"]) == 2
		_flash(_chest(m), PALE, 1.0 if big else 0.7, 0.14)
		pl.main.deal(m, float(b["mult"]), dir, 0.25 if big else 0.0, 4.0 if big else 2.5)
		pl.gain_orb(0.12 if big else 0.07)
	elif kind == "lance":
		_flash(_chest(m), VIO, 1.1, 0.18)
		pl.main.deal(m, float(b["mult"]), dir, 0.0, 3.0)
		pl.gain_orb(0.06)
		if marks.has(m):
			pl._after(0.06, _pop.bind(m, POP_MULT, dir, true))
	elif kind == "orb":
		var at: Vector3 = _flat(m.position) if m else _flat(b["pos"])
		_flash(at + Vector3(0, 1.0, 0), CORE, 1.8, 0.25)
		pl.main.fx_sparks(at + Vector3(0, 0.9, 0), dir, 10, PALE, 7.0, 10.0, 0.45)
		pl.main.add_shake(0.18)
		_seal(at, 1.7, VIO, 0.8)
		if m == null:
			return
		var re := marks.has(m)
		var rad := (SPREAD_R2 if re else SPREAD_R) * (1.25 if float(b["mult"]) > W_MULT + 0.01 else 1.0)
		pl.main.deal(m, float(b["mult"]), dir, 0.0, 4.0)
		mark(m)
		pl.gain_orb(0.12)
		pl.main.fx_ring(m.position, rad, Color(VIO.r, VIO.g, VIO.b, 0.35), 0.45)
		for o: Monster in pl.zone.monsters.duplicate():
			if o == m or o.dead or o.position.distance_to(m.position) > rad or not _los(m.position, o.position):
				continue
			_link(_chest(m), _chest(o), 0.3)
			pl._after(0.16, _spread.bind(o, re, float(b["mult"]) * 0.5, _flat(o.position - m.position).normalized()))

func _spread(o: Variant, re: bool, mult: float, dir: Vector3) -> void:
	if not _alive(o):
		return
	if re:
		pl.main.deal(o, mult, dir, 0.0, 2.0)
	mark(o)
	_flash(_chest(o), VIO, 0.8, 0.16)

# ───────── 몸 둘레를 도는 황혼의 룬 (D) ─────────
func _update_orbit(delta: float) -> void:
	var awk := pl.awaken_t > 0.0
	var n := 3 if awk else int(floor(pl.orbs + 0.0001))
	var frac := 0.0 if awk else pl.orbs - float(n)
	orbit_ph += delta * (2.6 if awk else 1.3)
	for i in 3:
		var nd: Node3D = orbit_nodes[i] if i < orbit_nodes.size() else null
		if nd == null or not is_instance_valid(nd) or nd.get_parent() != pl.zone:
			nd = _crystal(0.1, 0.42, i)
			pl.zone.add_child(nd)
			var g := Art.flash_quad(Color(VIO.r, VIO.g, VIO.b, 0.4))
			g.scale = Vector3.ONE * 0.75
			nd.add_child(g)
			if i < orbit_nodes.size():
				orbit_nodes[i] = nd
			else:
				orbit_nodes.append(nd)
		var on := i < n or (i == n and frac > 0.05)
		nd.visible = on
		if not on:
			continue
		var an := orbit_ph + i * TAU / 3.0
		var t := Time.get_ticks_msec() * 0.001
		nd.position = pl.position + Vector3(cos(an) * 0.95, 1.15 + sin(t * 2.6 + i * 2.1) * 0.05, sin(an) * 0.95)
		nd.rotation = Vector3(0, -an + PI * 0.5, sin(t * 1.9 + i * 2.4) * 0.08)
		var k := 1.0 if i < n else 0.45 + 0.5 * frac
		if awk:
			k *= 1.12
		nd.scale = Vector3.ONE * k
	if n > orbit_n and not awk and n > 0:
		var nd2: Node3D = orbit_nodes[n - 1]
		_flash(nd2.position, CORE, 1.0, 0.3)
		pl.main.sfx.play("rune_set", -8.0, 1.3)
	orbit_n = n

# ───────── 매 프레임 ─────────
func update(delta: float) -> void:
	if pl.zone == null:
		return
	_update_bolts(delta)
	var t := Time.get_ticks_msec() * 0.001
	for m: Variant in marks.keys():
		var e: Dictionary = marks[m]
		e["t"] = float(e["t"]) - delta
		if not _alive(m) or float(e["t"]) <= 0.0:
			_unmark(m)
			continue
		var nd: Node3D = e["node"]
		if is_instance_valid(nd):
			nd.position = _head(m) + Vector3(0, sin(t * 4.0) * 0.05, 0)
			nd.rotation.y = t * 2.0
			nd.visible = float(e["t"]) > 1.0 or int(t * 8.0) % 2 == 0   # 끝나기 1초 전 깜빡임
	_update_orbit(delta)

func clear() -> void:
	for b: Dictionary in bolts:
		if is_instance_valid(b["node"]):
			(b["node"] as Node).queue_free()
	bolts.clear()
	for m: Variant in marks.keys():
		_unmark(m)
	for nd: Variant in orbit_nodes:
		if nd != null and is_instance_valid(nd):
			(nd as Node).queue_free()
	orbit_nodes.clear()
	orbit_n = 0

# ───────── 그림 도구 ─────────
func _hand(dir: Vector3) -> Vector3:
	return pl.position + dir * 0.55 + Vector3(0, 1.25, 0)

## 가산 재질 (depth면 벽·캐릭터에 가려진다)
func _add_mat(c: Color, depth := true) -> StandardMaterial3D:
	var m := Art.glow_mat(c)
	m.no_depth_test = not depth
	return m

func _mesh(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## 잠깐 번쩍이는 빛
func _flash(pos: Vector3, c: Color, size: float, dur: float) -> void:
	if pl.zone == null:
		return
	var q := Art.flash_quad(Color(c.r, c.g, c.b, 0.85))
	q.position = pos
	q.scale = Vector3.ONE * size
	pl.zone.add_child(q)
	var tw := q.create_tween().set_parallel(true)
	tw.tween_property(q, "scale", Vector3.ONE * size * 0.25, dur)
	tw.tween_property(q.material_override, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(q.queue_free)

## 바닥에 찍히는 육각 인장 (육각 고리 2겹 + 원)
func _seal(pos: Vector3, r: float, c: Color, dur: float) -> void:
	if pl.zone == null:
		return
	for s: Array in [[r, 0.09, 6, 0.0], [r * 0.7, 0.06, 6, PI / 6.0], [r * 1.1, 0.04, 40, 0.0]]:
		var mi := _mesh(_ring_mesh(float(s[0]), float(s[1]), int(s[2])), _add_mat(Color(c.r, c.g, c.b, 0.85)))
		mi.position = _flat(pos) + Vector3(0, 0.06, 0)
		mi.rotation.y = float(s[3])
		mi.scale = Vector3(0.6, 1, 0.6)
		pl.zone.add_child(mi)
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "scale", Vector3(1, 1, 1), dur * 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "rotation:y", float(s[3]) + 0.6, dur)
		tw.tween_property(mi.material_override, "albedo_color:a", 0.0, dur).set_delay(dur * 0.3)
		tw.chain().tween_callback(mi.queue_free)

## 공간 균열 자국: 지나간 길을 따라 찢어진 빛 띠
func _tear(a: Vector3, b: Vector3, wid: float) -> void:
	var d := _flat(b - a)
	var len := d.length()
	if len < 0.2:
		return
	for spec: Array in [[wid * 0.9, Color(DEEP.r, DEEP.g, DEEP.b, 0.75), 0.05], [wid * 0.28, Color(CORE.r, CORE.g, CORE.b, 0.95), 0.07]]:
		var bx := Art.box(Vector3(float(spec[0]), 0.02, len), spec[1], 3.0)
		bx.material_override = _add_mat(spec[1])
		bx.position = _flat(a + b) * 0.5 + Vector3(0, float(spec[2]), 0)
		bx.rotation.y = atan2(d.x, d.z)
		pl.zone.add_child(bx)
		var tw := bx.create_tween().set_parallel(true)
		tw.tween_property(bx, "scale", Vector3(0.1, 1, 1), 0.6).set_delay(0.15)
		tw.tween_property(bx.material_override, "albedo_color:a", 0.0, 0.6).set_delay(0.15)
		tw.chain().tween_callback(bx.queue_free)
	var steps := int(len / 0.8)
	for k in steps:
		var p := a + d * (float(k) + 0.5) / float(steps)
		_flash(p + Vector3(randf_range(-0.2, 0.2), randf_range(0.3, 1.3), randf_range(-0.2, 0.2)), VIO, randf_range(0.5, 0.9), 0.3)

## 두 점을 잇는 룬 줄기 (낙인 번짐·연쇄)
func _link(a: Vector3, b: Vector3, dur: float) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.1 or pl.zone == null or absf(d.y / len) > 0.97:
		return
	var bx := Art.box(Vector3(0.07, 0.07, len), VIO, 3.0)
	bx.material_override = _add_mat(Color(PALE.r, PALE.g, PALE.b, 0.9), false)
	bx.position = (a + b) * 0.5
	pl.zone.add_child(bx)
	bx.look_at(b, Vector3.UP)
	var tw := bx.create_tween().set_parallel(true)
	tw.tween_property(bx.material_override, "albedo_color:a", 0.0, dur)
	tw.tween_property(bx, "scale", Vector3(0.2, 0.2, 1), dur)
	tw.chain().tween_callback(bx.queue_free)

## 세로로 긴 육각 룬 조각 (위아래가 뾰족한 육각 결정). kind 0 멸 · 1 등 · 2 영 (문양은 2단계에서 새김)
func _crystal(r: float, h: float, _kind: int) -> MeshInstance3D:
	var mi := _mesh(crystal_mesh(r, h), _crystal_mat())
	return mi

static var _cmat: StandardMaterial3D
static func _crystal_mat() -> StandardMaterial3D:
	if _cmat == null:
		_cmat = StandardMaterial3D.new()
		_cmat.albedo_color = Color(0.2, 0.11, 0.4)
		_cmat.metallic = 0.4
		_cmat.roughness = 0.3
		_cmat.emission_enabled = true
		_cmat.emission = VIO
		_cmat.emission_energy_multiplier = 0.55
		_cmat.rim_enabled = true
		_cmat.rim = 0.8
		_cmat.rim_tint = 0.2
		_cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _cmat

static var _cmesh: Dictionary = {}
static func crystal_mesh(r: float, h: float) -> ArrayMesh:
	var key := "%.3f|%.3f" % [r, h]
	if _cmesh.has(key):
		return _cmesh[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, h * 0.5, 0)
	var bot := Vector3(0, -h * 0.5, 0)
	var yh := h * 0.26
	var tris: Array = []
	for k in 6:
		var a0 := k * TAU / 6.0
		var a1 := (k + 1) * TAU / 6.0
		var u0 := Vector3(sin(a0) * r, yh, cos(a0) * r)
		var u1 := Vector3(sin(a1) * r, yh, cos(a1) * r)
		var l0 := Vector3(u0.x, -yh, u0.z)
		var l1 := Vector3(u1.x, -yh, u1.z)
		tris.append([top, u0, u1])
		tris.append([u0, l0, l1])
		tris.append([u0, l1, u1])
		tris.append([bot, l1, l0])
	for t: Array in tris:
		var p0: Vector3 = t[0]
		var p1: Vector3 = t[1]
		var p2: Vector3 = t[2]
		var n := (p1 - p0).cross(p2 - p0).normalized()
		if n.dot((p0 + p1 + p2) / 3.0) < 0.0:
			n = -n
			var tmp := p1
			p1 = p2
			p2 = tmp
		for p: Vector3 in [p0, p1, p2]:
			st.set_normal(n)
			st.add_vertex(p)
	var mesh := st.commit()
	_cmesh[key] = mesh
	return mesh

## 바닥 고리 (segs 6이면 육각 고리)
static var _rmesh: Dictionary = {}
static func _ring_mesh(r_out: float, width: float, segs: int) -> ArrayMesh:
	var key := "%.2f|%.2f|%d" % [r_out, width, segs]
	if _rmesh.has(key):
		return _rmesh[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_in := maxf(0.0, r_out - width)
	for k in segs:
		var a0 := k * TAU / float(segs)
		var a1 := (k + 1) * TAU / float(segs)
		var o0 := Vector3(sin(a0) * r_out, 0, cos(a0) * r_out)
		var o1 := Vector3(sin(a1) * r_out, 0, cos(a1) * r_out)
		var i0 := Vector3(sin(a0) * r_in, 0, cos(a0) * r_in)
		var i1 := Vector3(sin(a1) * r_in, 0, cos(a1) * r_in)
		for p: Vector3 in [i0, o1, o0, i0, i1, o1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	var mesh := st.commit()
	_rmesh[key] = mesh
	return mesh
