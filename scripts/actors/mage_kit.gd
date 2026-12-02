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
var orbit_nodes: Array = []     # 몸 둘레를 도는 황혼의 룬 3개 {node, shadow, light}
var aura: MeshInstance3D = null # 해방 중 발밑 마법진
var fx: MageFx
var orbit_ph := 0.0
var orbit_n := 0

func _init(p: Player) -> void:
	pl = p
	fx = MageFx.new(p)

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
	pl.main.sfx.play("mage_bolt", -5.0 if step < 2 else -2.0, 0.92 if step == 2 else 1.0)
	pl._after(t_hit, _fire_basic.bind(dir, tgt, step))

func _fire_basic(dir: Vector3, tgt: Variant, step: int) -> void:
	var hand := _hand(dir)
	fx.glow(hand, PALE, 0.6 if step < 2 else 1.0, 0.14)
	if step == 2:
		fx.star(hand, 0.9, 0.14, PALE, false)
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
	pl.main.sfx.play("mage_shard", -1.0)
	var n := 5 if emp else 3
	var order := [1, 0, 2] if n == 3 else [2, 1, 3, 0, 4]
	var hand := _hand(dir)
	fx.glow(hand, VIO, 1.3, 0.3)
	_hand_seal(hand + dir * 0.35, dir, 1.5 if emp else 1.15, 0.4, 1)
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
	pl.main.sfx.play("mage_orb", -2.0)
	var hand := _hand(dir)
	fx.glow(hand, VIO, 1.1, 0.24)
	fx.star(hand, 1.0, 0.16, PALE, false)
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
	pl.main.sfx.play("mage_blink", -2.0)
	# 떠나는 자리: 틈이 벌어지고 먹 자국·인장이 남는다
	fx.rift(origin, 2.5, 0.46)
	fx.seal(origin, 1.1, 0.8, 2)
	fx.ink_splat(origin, 1.3, 1.8)
	fx.glow(origin + Vector3(0, 1.0, 0), VIO, 1.8, 0.25)
	pl.position = dest
	var len := _flat(dest - origin).length()
	# 나타나는 자리: 틈 + 가시 별빛 + 붓 고리 + 인장
	fx.rift(dest, 2.7, 0.44)
	fx.seal(dest, 1.3, 0.9, 2)
	fx.burst(dest, 2.6, 1.8)
	fx.glyph_bits(dest + Vector3(0, 0.9, 0), 5, 1.6)
	pl.main.fx_sparks(dest + Vector3(0, 0.9, 0), dir, 10, PALE, 6.0, 9.0, 0.5)
	pl.main.add_shake(0.26)
	if len < 0.3:
		return
	fx.tear(origin, dest, E_WIDTH * (1.3 if emp else 1.0))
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
	fx.star(_chest(m), 1.5, 0.2)
	fx.stamp(_chest(m), 0.9, 0.26, 2, false)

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
	pl.main.sfx.play("mage_circle", -4.0)
	fx.glow(pl.position + Vector3(0, 2.0, 0), VIO, 1.8, 0.45)
	fx.star(pl.position + Vector3(0, 1.9, 0), 1.3, 0.2, PALE, false)
	var nodes: Array = []
	var size := r * 2.13   # 그림 속 고리 반지름이 그림 너비의 0.47
	# 바닥이 먹색으로 어두워지고 그 위에 마법진 두 겹이 서로 반대로 돌며 열린다
	var dim := fx.decal(MageFx._radial(), MageFx.rgba(MageFx.INK, 0.0), false, pt, r * 3.0, 0.0, 0.03, -2)
	fx.fade_in(dim, 0.72, R_BUILD * 0.5)
	nodes.append(dim)
	for spec: Array in [["circle_a", 0.06, 1.3, 1.0, 0.0, 1.0], ["circle_b", 0.075, -1.9, 1.0, 0.12, 1.0], ["circle_a", 6.5, -1.1, 0.6, 0.2, 0.55], ["circle_b", 6.52, 1.5, 0.6, 0.3, 0.5]]:
		var c := fx.decal(MageFx.tex(String(spec[0])), Color(1, 1, 1, 0), true, pt, size * float(spec[3]) * 0.25, randf() * TAU, float(spec[1]), 1)
		fx.fade_in(c, float(spec[5]), R_BUILD * 0.45, float(spec[4]))
		c.create_tween().tween_property(c, "scale", Vector3(size * float(spec[3]), 1, size * float(spec[3])), R_BUILD * 0.7).set_delay(float(spec[4])).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		c.create_tween().tween_property(c, "rotation:y", c.rotation.y + float(spec[2]), R_BUILD + 0.6)
		nodes.append(c)
	# 둘레에 문양 룬 조각 6개가 솟고, 하늘 마법진에서 빛줄이 내려온다
	for k in 6:
		var an := k * TAU / 6.0
		var pp := pt + Vector3(cos(an) * r * 1.08, 0, sin(an) * r * 1.08)
		var c := fx.plate(0.25, 0.45, k % 3, 0.3)
		c.position = pp + Vector3(0, -0.7, 0)
		c.rotation.y = atan2(cos(an), sin(an))
		c.set_meta("plate", true)
		pl.zone.add_child(c)
		var tw := c.create_tween()
		tw.tween_property(c, "position:y", 1.35, R_BUILD * 0.55).set_delay(0.06 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(fx.stamp.bind(pp + Vector3(0, 1.3, 0), 1.1, 0.3, k % 3, false))
		nodes.append(c)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.03, 6.5, 0.03)
		var th := MageFx._mi(bm, MageFx.mat(null, MageFx.rgba(PALE, 0.0), true, false, 1))
		th.position = pt + Vector3(cos(an) * r * 0.64, 3.25, sin(an) * r * 0.64)
		pl.zone.add_child(th)
		fx.fade_in(th, 0.26, R_BUILD * 0.4, R_BUILD * 0.4)
		nodes.append(th)
	# 빛이 가운데로 모여든다
	for k in 12:
		var an2 := randf() * TAU
		var g := fx.sprite(MageFx._radial(), MageFx.rgba(PALE if k % 2 == 0 else VIO, 0.0), true, pt + Vector3(cos(an2) * r * 1.5, randf_range(0.2, 1.0), sin(an2) * r * 1.5), Vector2(0.4, 0.4))
		var dl := randf_range(0.0, R_BUILD * 0.7)
		fx.fade_in(g, 0.9, 0.08, dl)
		var tw2 := g.create_tween()
		tw2.tween_property(g, "position", pt + Vector3(0, 1.0, 0), 0.3).set_delay(dl).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw2.tween_callback(g.queue_free)
	pl._after(R_BUILD, _r_boom.bind(pt, r, em, nodes))

func _r_boom(pt: Vector3, r: float, em: float, nodes: Array) -> void:
	if pl.zone == null:
		return
	pl.main.sfx.play("mage_boom", -1.0)
	pl.main.add_shake(0.55)
	pl.main.hitstop(0.09)
	fx.pillar(pt, r * 0.5, 12.0, 0.5)
	fx.star(pt + Vector3(0, 1.2, 0), r * 2.5, 0.32)
	fx.star(pt + Vector3(0, 1.2, 0), r * 1.5, 0.22, PALE, false)
	fx.pool(pt, r * 1.3, 0.85, 0.24, CORE)
	fx.brush_ring(pt, r * 0.3, r * 1.3, 0.42)
	fx.ink_splat(pt, r * 1.0, 2.8)
	fx.seal(pt, r * 0.6, 1.3, 2, 0.8)
	fx.glyph_bits(pt + Vector3(0, 0.8, 0), 10, r)
	pl.main.fx_sparks(pt + Vector3(0, 0.6, 0), Vector3.ZERO, 18, PALE, 9.0, 12.0, 0.6)
	pl.main.fx_sparks(pt + Vector3(0, 0.3, 0), Vector3.ZERO, 12, VIO, 2.6, -4.0, 0.9)   # 피어오르는 불티
	pl._after(0.26, fx.brush_ring.bind(pt, r * 0.5, r * 1.65, 0.5, PALE, false))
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
	for nd: Variant in nodes:
		if not is_instance_valid(nd):
			continue
		if (nd as Node).has_meta("plate"):
			fx.plate_pop(nd, 0.32)
		else:
			fx.fade(nd, 0.4)

# ───────── 낙인 ─────────
func mark(m: Monster) -> void:
	if not _alive(m):
		return
	if marks.has(m):
		marks[m]["t"] = MARK_SEC
		return
	var node := fx.plate(0.13, 0.235, 0, 0.3)
	pl.zone.add_child(node)
	node.position = _head(m)
	marks[m] = {"t": MARK_SEC, "node": node}
	fx.stamp(_head(m), 1.0, 0.3, 0)
	fx.seal(m.position, 0.8, 0.5, 0, 0.8)
	pl.main.sfx.play("rune_set", -12.0, 1.5)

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
	fx.star(c, 2.0, 0.24)
	fx.stamp(c, 1.3, 0.26, 0)
	fx.ink_splat(m.position, 1.2, 1.6)
	fx.brush_ring(m.position, 0.3, 1.7, 0.32)
	fx.glyph_bits(_head(m), 4, 1.2)
	pl.main.fx_sparks(c, Vector3.ZERO, 8, PALE, 6.0, 10.0, 0.45)
	pl.main.deal(m, mult, dir if dir.length() > 0.1 else Vector3(0, 0, 1), 0.0, 4.0)
	if not chain:
		return
	for o: Variant in marks.keys():
		if _alive(o) and (o as Monster).position.distance_to(m.position) <= SPREAD_R:
			fx.link(c, _chest(o), 0.25)
			pl._after(0.12, _pop.bind(o, mult, _flat((o as Monster).position - m.position).normalized(), true))

# ───────── 날아가는 룬 ─────────
func _spawn(kind: String, pos: Vector3, dir: Vector3, speed: float, left: float, tgt: Variant, mult: float, step: int, pierce: bool, size: float) -> void:
	if pl.zone == null:
		return
	var node := Node3D.new()
	pl.zone.add_child(node)
	node.position = pos
	if kind == "orb":
		var g := Art.flash_quad(Color(VIO.r, VIO.g, VIO.b, 0.8))
		g.scale = Vector3.ONE * 1.5
		node.add_child(g)
		var c := fx.plate(0.17, 0.3, 0, 0.0)
		c.set_meta("spin", true)
		node.add_child(c)
		fx.add_trail(node, 1.7, 0.5)
	else:
		var c := _crystal(0.055 * size * 1.6, 0.5 * size, step % 3)
		c.rotation = Vector3(PI * 0.5, 0, 0)
		node.add_child(c)
		var g := Art.flash_quad(Color(VIO.r, VIO.g, VIO.b, 0.7))
		g.scale = Vector3.ONE * 0.9 * size
		node.add_child(g)
		if kind == "lance":
			fx.add_trail(node, 2.3 * size, 0.42 * size)
		else:
			fx.add_trail(node, 1.1 if step == 2 else 0.8, 0.22 if step == 2 else 0.15, PALE)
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
			b["tr"] = 0.05
			fx.glow(pos - dir * 0.4 + Vector3(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1), randf_range(-0.1, 0.1)), VIO if b["kind"] != "bolt" else PALE, 0.4 * float(b["size"]) * (1.6 if b["kind"] == "orb" else 1.0), 0.22, 0.6)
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
				fx.star(pos, 0.9, 0.16, VIO, false)
			bolts.erase(b)
			node.queue_free()

func _impact(b: Dictionary, m: Monster) -> void:
	var dir: Vector3 = b["dir"]
	var kind: String = b["kind"]
	if kind == "bolt":
		var big := int(b["step"]) == 2
		fx.star(_chest(m), 1.5 if big else 0.9, 0.16, PALE, big)
		if big:
			fx.stamp(_chest(m), 0.8, 0.26, 1, false)
			fx.ink_splat(m.position, 0.7, 1.2)
		pl.main.deal(m, float(b["mult"]), dir, 0.25 if big else 0.0, 4.0 if big else 2.5)
		pl.gain_orb(0.12 if big else 0.07)
	elif kind == "lance":
		fx.star(_chest(m), 1.7, 0.2)
		fx.ink_splat(m.position + dir * 0.5, 0.9, 1.5)
		pl.main.fx_sparks(_chest(m), dir, 5, PALE, 7.0, 10.0, 0.35)
		pl.main.deal(m, float(b["mult"]), dir, 0.0, 3.0)
		pl.gain_orb(0.06)
		if marks.has(m):
			pl._after(0.06, _pop.bind(m, POP_MULT, dir, true))
	elif kind == "orb":
		var at: Vector3 = _flat(m.position) if m else _flat(b["pos"])
		fx.burst(at, 2.6, 1.5)
		pl.main.sfx.play("mage_mark", -1.0)
		fx.seal(at, 1.6, 1.0, 0)
		fx.stamp(at + Vector3(0, 1.0, 0), 1.3, 0.3, 0, false)
		fx.glyph_bits(at + Vector3(0, 0.9, 0), 4, 1.3)
		pl.main.fx_sparks(at + Vector3(0, 0.9, 0), dir, 10, PALE, 7.0, 10.0, 0.45)
		pl.main.add_shake(0.18)
		if m == null:
			return
		var re := marks.has(m)
		var rad := (SPREAD_R2 if re else SPREAD_R) * (1.25 if float(b["mult"]) > W_MULT + 0.01 else 1.0)
		pl.main.deal(m, float(b["mult"]), dir, 0.0, 4.0)
		mark(m)
		pl.gain_orb(0.12)
		fx.brush_ring(m.position, rad * 0.3, rad, 0.42, VIO, false)   # 번지는 범위
		for o: Monster in pl.zone.monsters.duplicate():
			if o == m or o.dead or o.position.distance_to(m.position) > rad or not _los(m.position, o.position):
				continue
			fx.link(_chest(m), _chest(o), 0.3)
			pl._after(0.16, _spread.bind(o, re, float(b["mult"]) * 0.5, _flat(o.position - m.position).normalized()))

func _spread(o: Variant, re: bool, mult: float, dir: Vector3) -> void:
	if not _alive(o):
		return
	if re:
		pl.main.deal(o, mult, dir, 0.0, 2.0)
	mark(o)
	fx.star(_chest(o), 1.0, 0.16, VIO, false)

# ───────── 몸 둘레를 도는 황혼의 룬 (D): 멸·등·영 문양이 새겨진 세로로 긴 육각 조각 ─────────
const ORBIT_R := 1.15
func _orbit_pos(i: int) -> Vector3:
	var an := orbit_ph + i * TAU / 3.0
	return pl.position + Vector3(cos(an) * ORBIT_R, 1.2, sin(an) * ORBIT_R)

func _update_orbit(delta: float) -> void:
	var awk := pl.awaken_t > 0.0
	var n := 3 if awk else int(floor(pl.orbs + 0.0001))
	var frac := 0.0 if awk else pl.orbs - float(n)
	orbit_ph += delta * (2.8 if awk else 1.3)
	var t := Time.get_ticks_msec() * 0.001
	for i in 3:
		var e: Dictionary = orbit_nodes[i] if i < orbit_nodes.size() else {}
		if e.is_empty() or not is_instance_valid(e["node"]) or (e["node"] as Node).get_parent() != pl.zone:
			var nd := fx.plate(0.2, 0.36, i, 0.2)
			pl.zone.add_child(nd)
			e = {"node": nd,
				"shadow": fx.decal(MageFx._radial(), MageFx.rgba(MageFx.INK, 0.5), false, pl.position, 0.75, 0.0, 0.035, -2),
				"light": fx.decal(MageFx._radial(), MageFx.rgba(VIO, 0.2), true, pl.position, 1.0, 0.0, 0.05, 0)}
			if i < orbit_nodes.size():
				orbit_nodes[i] = e
			else:
				orbit_nodes.append(e)
		var nd2: Node3D = e["node"]
		var on := i < n or (i == n and frac > 0.05)
		for key: String in ["node", "shadow", "light"]:
			(e[key] as Node3D).visible = on
		if not on:
			continue
		var an := orbit_ph + i * TAU / 3.0
		var p := _orbit_pos(i)
		nd2.position = p + Vector3(0, sin(t * 2.6 + i * 2.1) * 0.05, 0)
		# 바깥을 보며 돈다 + 진행 방향으로 살짝 기운다
		nd2.rotation = Vector3(0, atan2(cos(an), sin(an)), sin(t * 1.9 + i * 2.4) * 0.07)
		var k := 1.0 if i < n else 0.45 + 0.5 * frac
		if awk:
			k *= 1.15
		nd2.scale = Vector3.ONE * k
		(e["shadow"] as Node3D).position = Vector3(p.x, 0.035, p.z)
		(e["light"] as Node3D).position = Vector3(p.x, 0.05, p.z)
	if n > orbit_n and not awk and n > 0:   # 룬 하나가 다 찬 순간
		var pp := _orbit_pos(n - 1)
		fx.stamp(pp, 1.3, 0.36, n - 1)
		fx.star(pp, 1.3, 0.2, CORE, false)
		pl.main.sfx.play("mage_rune", -3.0)
	orbit_n = n
	# 해방 중: 발밑에 마법진이 돈다
	if awk:
		if aura == null or not is_instance_valid(aura) or aura.get_parent() != pl.zone:
			aura = fx.decal(MageFx.tex("circle_b"), Color(1, 1, 1, 0.0), true, pl.position, 4.6, 0.0, 0.055, 0)
			fx.fade_in(aura, 0.6, 0.3)
		aura.position = Vector3(pl.position.x, 0.055, pl.position.z)
		aura.rotation.y += delta * 1.2
	elif aura != null:
		if is_instance_valid(aura):
			fx.fade(aura, 0.5)
		aura = null

## 룬 1개를 써서 다음 기술을 강화: 마지막 룬이 몸으로 빨려 든다
func on_empower() -> void:
	var i := clampi(int(floor(pl.orbs + 0.0001)), 0, 2)   # 이미 1개 줄어든 뒤
	var from := _orbit_pos(i)
	var to := pl.position + Vector3(0, 1.2, 0)
	fx.stamp(from, 1.0, 0.22, i, false)
	fx.link(from, to, 0.22)
	fx.star(to, 1.3, 0.2, PALE, false)
	fx.seal(pl.position, 1.0, 0.6, i, 0.8)

## 룬 3개로 해방: 붓 고리 두 겹 + 가시 별빛 + 빛기둥 + 큰 먹 자국
func on_awaken() -> void:
	var p := pl.position
	for i in 3:
		fx.link(_orbit_pos(i), p + Vector3(0, 1.2, 0), 0.25)
	fx.pillar(p, 1.3, 9.0, 0.5)
	fx.star(p + Vector3(0, 1.1, 0), 6.0, 0.34)
	fx.brush_ring(p, 0.5, 5.2, 0.55)
	pl._after(0.12, fx.brush_ring.bind(p, 0.3, 3.4, 0.45, SILVER, false))
	fx.ink_splat(p, 3.6, 2.6)
	fx.pool(p, 5.0, 0.6, 0.45)
	fx.glyph_bits(p + Vector3(0, 1.0, 0), 12, 3.2)
	for i in 3:
		fx.stamp(p + Vector3(cos(i * TAU / 3.0 - PI * 0.5) * 1.5, 2.2, sin(i * TAU / 3.0 - PI * 0.5) * 1.5), 1.3, 0.5, i, false)
	pl.main.fx_sparks(p + Vector3(0, 0.4, 0), Vector3.ZERO, 16, VIO, 3.0, -4.0, 0.9)

## 해방이 끝날 때
func on_awaken_end() -> void:
	var p := pl.position
	fx.star(p + Vector3(0, 1.1, 0), 5.0, 0.3)
	fx.brush_ring(p, 0.5, 4.8, 0.5)
	fx.ink_splat(p, 3.0, 2.2)
	fx.pool(p, 4.5, 0.5, 0.4, CORE)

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
			nd.rotation.y = t * 1.6
			nd.visible = float(e["t"]) > 1.0 or int(t * 8.0) % 2 == 0   # 끝나기 1초 전 깜빡임
	_update_orbit(delta)

func clear() -> void:
	for b: Dictionary in bolts:
		if is_instance_valid(b["node"]):
			(b["node"] as Node).queue_free()
	bolts.clear()
	for m: Variant in marks.keys():
		_unmark(m)
	for e: Variant in orbit_nodes:
		if e is Dictionary:
			for key: String in ["node", "shadow", "light"]:
				if is_instance_valid(e[key]):
					(e[key] as Node).queue_free()
	orbit_nodes.clear()
	orbit_n = 0
	if aura != null and is_instance_valid(aura):
		aura.queue_free()
	aura = null

# ───────── 그림 도구 ─────────
func _hand(dir: Vector3) -> Vector3:
	return pl.position + dir * 0.55 + Vector3(0, 1.25, 0)

## 손 앞에 세워지는 육각 룬 진 (날아갈 쪽을 본다)
func _hand_seal(pos: Vector3, dir: Vector3, size: float, dur: float, kind: int) -> void:
	var mi := MageFx._mi(MageFx._quad(), MageFx.mat(MageFx.tex("seal_%d" % kind), Color(1, 1, 1, 1), true, false, 2))
	mi.position = pos
	mi.rotation.y = atan2(dir.x, dir.z)
	mi.scale = Vector3.ONE * size * 0.4
	pl.zone.add_child(mi)
	fx.grow(mi, Vector3(size, size, 1), dur * 0.45, true)
	mi.create_tween().tween_property(mi, "rotation:z", 0.7, dur)
	fx.fade(mi, dur * 0.5, dur * 0.5)

## 날아가는 룬 파편 (위아래가 뾰족한 긴 육각 결정)
func _crystal(r: float, h: float, _kind: int) -> MeshInstance3D:
	return MageFx._mi(crystal_mesh(r, h), _crystal_mat())

static var _cmat: StandardMaterial3D
static func _crystal_mat() -> StandardMaterial3D:
	if _cmat == null:
		_cmat = StandardMaterial3D.new()
		_cmat.albedo_color = Color(0.2, 0.11, 0.4)
		_cmat.metallic = 0.4
		_cmat.roughness = 0.3
		_cmat.emission_enabled = true
		_cmat.emission = VIO
		_cmat.emission_energy_multiplier = 0.9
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
