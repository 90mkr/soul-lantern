class_name Goblin
extends Monster
## 황야의 고블린 (12-04 팀장님): 알비온식 전투 패턴 + 야숨 눈치. 미궁 몬스터와는 따로 움직인다.
##   보기: 앞쪽 부채꼴 + 등 뒤 2m만 느낀다. 벽·바위·나무 뒤는 못 본다.
##   알아채기: 시야에 들어오면 「?」 → 0.5초 동안 계속 보이면 「!」 → 같은 무리 전체가 함께 덤빈다.
##   싸움: 전사는 한 번에 둘까지만 붙고, 나머지는 3.5~5m 거리에서 둘러싸며 틈을 본다. 궁수·주술사는 7~9m 뒤에 선다.
##   큰 기술은 바닥 예고 + 머리 위 시전 막대로 미리 보여 준다. 주술사의 치유는 때리면 끊긴다.
##   구역 지키기: 제자리에서 12m(맞은 뒤 6초는 16m)를 넘거나 3초 동안 못 보면 돌아가고, 돌아가면 체력이 다 찬다.

const SIGHT := {   # [앞 시야 거리 m, 시야 각도 °, 등 뒤 감지 m]
	"goblin": [8.0, 110.0, 2.0],
	"goblin_archer": [12.0, 70.0, 1.5],   # 좁고 멀리 본다
	"goblin_shaman": [9.0, 140.0, 2.0],   # 넓게 본다
}
const NOTICE_SEC := 0.5       # 「?」에서 「!」까지
const SUSPECT_GIVEUP := 3.0   # 「?」 상태로 못 보면 이 시간 뒤 돌아선다
const LEASH := 12.0           # 구역 반경
const LEASH_HIT := 16.0       # 맞은 직후(6초) 구역 반경
const HIT_HOLD := 6.0
const LOSE_SEC := 3.0         # 싸우다 이 시간 동안 못 보면 돌아간다
const CALL_R := 14.0          # 같은 무리 부르는 거리
const ENGAGE_MAX := 2         # 한 번에 붙는 전사 수
const RING_R := Vector2(3.5, 5.0)
const BACK_R := Vector2(7.0, 9.0)   # 궁수·주술사가 서는 거리
# 기술 (재사용 초)
const CHARGE_CD := 9.0
const CHARGE_WIND := 1.0
const CHARGE_LEN := 6.0
const CHARGE_MULT := 1.5
const CRY_CD := 15.0
const CRY_WIND := 0.8
const CRY_R := 8.0
const CRY_DEF := 1.3
const CRY_SEC := 5.0
const RAIN_CD := 12.0
const RAIN_WIND := 1.4
const RAIN_R := 3.0
const RAIN_MULT := 1.3
const HEAL_CD := 10.0
const HEAL_WIND := 1.5
const HEAL_K := 0.25
const SHIELD_CD := 14.0
const SHIELD_WIND := 0.8
const SHIELD_HP := 40.0
const SHIELD_SEC := 8.0
const HOP_CD := 6.0
const HOP_P := 0.25
const ENRAGE_AT := 0.3
const ENRAGE_SPD := 1.3
# (12-04 21:36 팀장님 「알비온 같은 느낌」) 전사: 바닥 예고 없는 평타를 계속 치다가, 가끔 예고(부채꼴) 있는 강타
const AUTO_WIND := 0.35       # 평타 휘두르기 준비 (바닥 예고 없음, 몸짓만)
const AUTO_CD := 1.2          # 평타 간격
const AUTO_MULT := 0.7        # 평타 피해 = 공격력 ×0.7
const SMASH_EVERY := 4        # 평타 4번 뒤 강타
const SMASH_CD := 7.0         # 강타 사이 최소 간격 (초)
const SMASH_WIND := 0.9       # 강타 예고 (부채꼴)
const SMASH_MULT := 1.6       # 강타 피해 = 공격력 ×1.6
var swing_n := 0
var smash_cd := 0.0

var role := "warrior"
var pack_id := -1
var base_def := 0.0
var alert_mark := ""     # 머리 위 「?」·「!」
var alert_t := 0.0
var sus_t := 0.0         # 「?」 게이지 (0 ~ NOTICE_SEC)
var sus_lost := 0.0
var lost_t := 0.0
var hit_t := 0.0
var last_seen := Vector3.ZERO
var engaged := false
var ring_ang := 0.0
var ring_dir := 1.0
var ring_r := 4.2
var s1_cd := 0.0
var s2_cd := 0.0
var cast_name := ""
var cast_total := 0.0
var skill := ""
var skill_target: Monster = null
var skill_pos := Vector3.ZERO
var skill_dir := Vector3.ZERO
var shield_hp := 0.0
var shield_t := 0.0
var def_buff_t := 0.0
var enraged := false
var hop_cd := 0.0
var move_t := 0.0
var move_dir := Vector3.ZERO
var dash_hit := false
var _played_notice := false
var cheer_t := 0.0

func setup(m: Node, z: Zone, tid: String, lv: int, pos: Vector3, do_respawn: bool, is_elite := false) -> void:
	super.setup(m, z, tid, lv, pos, do_respawn, is_elite)
	role = {"goblin": "warrior", "goblin_archer": "archer", "goblin_shaman": "shaman"}.get(tid, "warrior")
	base_def = def
	state = "idle"
	s1_cd = randf_range(2.0, 4.0)
	s2_cd = randf_range(3.0, 6.0)
	ring_dir = 1.0 if randf() < 0.5 else -1.0
	ring_r = randf_range(RING_R.x, RING_R.y)
	if elite and vis is ModelActor:
		(vis as ModelActor).set_tint(Color(0.95, 0.78, 0.42))

func display_name() -> String:
	return ("정예 " if elite else "") + String(t["name"]) + (" (격노)" if enraged else "")

func busy() -> bool:
	return state == "cast" or state == "windup" or state == "dash" or state == "hop"

# ───────── 보기 ─────────
func sight() -> Array:
	return SIGHT.get(type_id, [8.0, 110.0, 2.0])

## 나를 볼 수 있는가. fighting = 이미 싸우는 중이면 각도와 상관없이 쫓아 본다 (거리 1.5배까지)
func sees(pl: Player, fighting := false) -> bool:
	if pl.dead:
		return false
	var d := pl.position - position
	d.y = 0
	var dist := d.length()
	var sg := sight()
	var stealth := 1.0 - 0.01 * Game.perk_val("stealth") - (0.2 if Game.ins_on("hush") else 0.0)
	var rng := float(sg[0]) * stealth * (1.5 if fighting else 1.0)
	if dist > rng:
		return false
	if zone.bush_hides(pl.position, position) and Time.get_ticks_msec() > main.bush_reveal_ms:
		return false
	if not zone.line_clear(position + Vector3(0, 0, 0), pl.position, 0.08):
		return false
	if fighting or dist <= float(sg[2]):
		return true
	if dist < 0.01:
		return true
	var ang := rad_to_deg(facing.angle_to(d / dist))
	return ang <= float(sg[1]) * 0.5

# ───────── 매 프레임 ─────────
func _proc_body(delta: float) -> void:
	if dead:
		super._proc_body(delta)
		return
	bog = zone.bog_step(position, bog, delta)
	if frost_t > 0.0:
		frost_t -= delta
		if frost_t <= 0.0 and vis is ModelActor:
			(vis as ModelActor).set_tint(frost_prev)
	cd -= delta
	s1_cd -= delta
	s2_cd -= delta
	smash_cd -= delta
	hop_cd -= delta
	hit_t -= delta
	alert_t -= delta
	cheer_t -= delta
	if shield_t > 0.0:
		shield_t -= delta
		if shield_t <= 0.0:
			shield_hp = 0.0
	if def_buff_t > 0.0:
		def_buff_t -= delta
	def = base_def * (CRY_DEF if def_buff_t > 0.0 else 1.0)
	if alert_mark == "!" and alert_t <= 0.0:
		alert_mark = ""
	if knock.length() > 0.05:
		position = zone.slide(position, knock * delta, radius)
		knock = knock.lerp(Vector3.ZERO, minf(1.0, delta * 9.0))
	var pl: Player = main.player
	if stun > 0.0:
		stun -= delta
		vis.moving = false
		return
	if state == "chase":
		state = "fight"   # 밖에서 「덤벼라」로 바꿔 놓은 경우 (랜턴이 꺼졌을 때 나온 놈 등)
		hunt_t = 0.0
	var to_p := pl.position - position
	to_p.y = 0
	var dist := to_p.length()
	if pl.dead and state != "idle" and state != "return":
		_clear_tele()
		cast_total = 0.0
		main.add_floater(position + Vector3(0, 2.0, 0), "끼엑!", Color(0.7, 1.0, 0.5), false)   # 이겼다고 환호
		_go_home()
	if state == "idle" and dist > 34.0:
		vis.moving = false
		return
	match state:
		"idle":
			_idle_tick(pl, dist, delta)
		"suspect":
			_suspect_tick(pl, to_p, dist, delta)
		"fight":
			show_hp_t = maxf(show_hp_t, 1.2)
			_fight_tick(pl, to_p, dist, delta)
		"return":
			_return_tick(pl, delta)
		"windup":
			# 기본 공격 예고 (미궁 몬스터와 같은 방식)
			vis.moving = false
			state_t += delta
			if tele:
				var m: StandardMaterial3D = tele.material_override
				m.albedo_color.a = 0.12 + 0.34 * clampf(state_t / cur_windup, 0.0, 1.0)
			if state_t >= cur_windup:
				_resolve_attack(pl)
				if enraged:
					cd /= ENRAGE_SPD
		"recover":
			state_t += delta
			if state_t > 0.35:
				state = "fight"
		"cast":
			_cast_tick(pl, delta)
		"dash":
			_dash_tick(pl, delta)
		"hop":
			move_t -= delta
			_move(move_dir, 12.0, delta)
			vis.moving = true
			if move_t <= 0.0:
				state = "fight"
	rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.z), minf(1.0, delta * 10.0))

func _idle_tick(pl: Player, dist: float, delta: float) -> void:
	if sees(pl):
		state = "suspect"
		sus_t = 0.0
		sus_lost = 0.0
		alert_mark = "?"
		last_seen = pl.position
		if dist < 2.5:
			_alert_pack()
		return
	# 제자리 근처를 어슬렁거린다
	wander_wait -= delta
	var tw := wander_to - position
	tw.y = 0
	if tw.length() > 0.3:
		facing = tw.normalized()
		_move(facing, float(t["speed"]) * 0.35, delta)
		vis.moving = true
	else:
		vis.moving = false
		if wander_wait <= 0.0:
			wander_wait = randf_range(2.0, 5.0)
			var cand := home + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
			if zone.can_stand(cand, radius):
				wander_to = cand
			else:
				# 서서 둘러본다: 고개를 돌린다
				facing = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()

func _suspect_tick(pl: Player, to_p: Vector3, dist: float, delta: float) -> void:
	if sees(pl):
		sus_lost = 0.0
		last_seen = pl.position
		if dist > 0.01:
			facing = to_p / dist
		vis.moving = false
		sus_t += delta
		if sus_t >= NOTICE_SEC or dist < 2.5:
			_alert_pack()
		return
	# 놓쳤다: 마지막으로 본 곳 쪽으로 천천히 걸어가 두리번거린다
	sus_lost += delta
	sus_t = maxf(0.0, sus_t - delta * 0.5)
	var d := last_seen - position
	d.y = 0
	if d.length() > 1.0 and position.distance_to(home) < LEASH:
		facing = d.normalized()
		_move(facing, float(t["speed"]) * 0.45, delta)
		vis.moving = true
	else:
		vis.moving = false
		facing = facing.rotated(Vector3.UP, delta * 1.6)
	if sus_lost >= SUSPECT_GIVEUP:
		alert_mark = ""
		_go_home()

## 「!」: 나와 같은 무리를 모두 깨운다
func _alert_pack() -> void:
	var any_sound := false
	for o in zone.monsters:
		if not (o is Goblin):
			continue
		var g := o as Goblin
		if g.dead or (g != self and (g.pack_id != pack_id or pack_id < 0)):
			continue
		if g.position.distance_to(position) > CALL_R and g != self:
			continue
		if g.state == "idle" or g.state == "suspect" or g.state == "return" or g == self:
			if g.state != "fight" and not g.busy():
				g.state = "fight"
			g.alert_mark = "!"
			g.alert_t = 1.2
			g.lost_t = 0.0
			g.last_seen = main.player.position
			g.ring_ang = atan2(g.position.x - g.last_seen.x, g.position.z - g.last_seen.z)
			if not any_sound:
				any_sound = true
				g._notice_sound()

func _go_home() -> void:
	state = "return"
	alert_mark = ""
	engaged = false
	cast_total = 0.0
	_clear_tele()
	_path.clear()

func _return_tick(pl: Player, delta: float) -> void:
	var d := home - position
	d.y = 0
	if d.length() < 0.6:
		state = "idle"
		wander_to = home
		if hp < max_hp:
			hp = max_hp   # 알비온식: 제자리로 돌아가면 체력이 다 찬다
			main.add_floater(position + Vector3(0, 1.9, 0), "회복", Color(0.6, 1.0, 0.6), false)
		shield_hp = 0.0
		enraged = false
		vis.moving = false
		return
	if zone.line_clear(position, home, radius):
		facing = d.normalized()
		_move(facing, float(t["speed"]), delta)
	else:
		_move_to(home, float(t["speed"]), delta)
	vis.moving = true

## 막히면 길을 찾아 간다
func _move_to(target: Vector3, speed: float, delta: float) -> void:
	_path_t -= delta
	if _path_t <= 0.0 or _path.is_empty():
		_path_t = 0.6
		_path = zone.find_path(position, target, radius)
	while not _path.is_empty() and position.distance_to(_path[0]) < 0.35:
		_path.pop_front()
	if _path.is_empty():
		vis.moving = false
		return
	var d: Vector3 = _path[0] - position
	d.y = 0
	if d.length() > 0.01:
		facing = d.normalized()
		_move(facing, speed, delta)
		vis.moving = true

# ───────── 싸움 ─────────
func _fight_tick(pl: Player, to_p: Vector3, dist: float, delta: float) -> void:
	# 격노 (정예): 생명 30% 아래
	if elite and not enraged and hp < max_hp * ENRAGE_AT:
		enraged = true
		main.add_floater(position + Vector3(0, 2.2, 0), "격노!", Color(1.0, 0.45, 0.3), true)
		main.sfx.play("growl", -4.0, 0.8)
		if vis is ModelActor:
			(vis as ModelActor).set_tint(Color(1.2, 0.6, 0.45))
	var see := sees(pl, true)
	if see:
		lost_t = 0.0
		last_seen = pl.position
	else:
		lost_t += delta
	var leash := LEASH_HIT if hit_t > 0.0 else LEASH
	if lost_t >= LOSE_SEC or position.distance_to(home) > leash:
		_go_home()
		return
	if not see:
		# 마지막으로 본 자리로 간다
		_move_to(last_seen, float(t["speed"]), delta)
		return
	if dist > 0.01:
		facing = to_p / dist
	match role:
		"warrior":
			_warrior(pl, dist, delta)
		"archer":
			_archer(pl, dist, delta)
		"shaman":
			_shaman(pl, dist, delta)

func _spd() -> float:
	return float(t["speed"]) * (1.15 if enraged else 1.0)

## 붙어 싸울 전사 고르기: 싸우는 전사 중 나에게서 가까운 둘. 0.3초마다 한 번, 모든 전사를 한꺼번에 정한다 (동시에 셋 이상 붙지 않게)
static var _eng_next_ms := 0
func _update_engaged(pl: Player) -> void:
	var now := Time.get_ticks_msec()
	if now < _eng_next_ms:
		return
	_eng_next_ms = now + 300
	var list: Array = []
	for o in zone.monsters:
		if o is Goblin and not o.dead and (o as Goblin).role == "warrior":
			var g := o as Goblin
			if g.state == "fight" or g.state == "recover" or g.busy():
				list.append(g)
			else:
				g.engaged = false
	list.sort_custom(func(a: Goblin, b: Goblin) -> bool: return a.position.distance_squared_to(pl.position) < b.position.distance_squared_to(pl.position))
	for i in list.size():
		var g2: Goblin = list[i]
		var on := i < ENGAGE_MAX
		if g2.engaged and not on:
			# 물러나 둘러싸기 시작: 지금 서 있는 방향에서부터 돈다
			g2.ring_ang = atan2(g2.position.x - pl.position.x, g2.position.z - pl.position.z)
		g2.engaged = on

func _warrior(pl: Player, dist: float, delta: float) -> void:
	_update_engaged(pl)
	var clear := _clear_to(pl)
	# 기술 1: 방패 돌진 (3~7m, 사이가 트였을 때)
	if s1_cd <= 0.0 and dist > 3.0 and dist < CHARGE_LEN + 1.0 and zone.line_clear(position, pl.position, 0.3):
		_begin_charge(pl)
		return
	# 기술 2: 함성 (주변에 동료가 있으면)
	if s2_cd <= 0.0 and _allies_near(CRY_R) >= 1:
		_begin_cast("cry", "함성", CRY_WIND)
		s2_cd = CRY_CD
		return
	if engaged:
		if not clear:
			_move_around(pl, _spd(), delta)
		elif dist <= float(t["range"]) * 0.9 and cd <= 0.0:
			_start_attack(pl)
			if enraged:
				cur_windup *= 0.8
		elif dist > float(t["range"]) * 0.7:
			_move(facing, _spd(), delta)
			vis.moving = true
		else:
			vis.moving = false
		return
	# 둘러싸기: 나를 바라본 채 3.5~5m 둘레를 천천히 돈다. 바로 옆까지 오면 한 대 친다
	if dist <= float(t["range"]) * 0.9 and cd <= 0.0 and clear:
		_start_attack(pl)
		return
	ring_ang += delta * 0.45 * ring_dir
	var goal := pl.position + Vector3(sin(ring_ang), 0, cos(ring_ang)) * ring_r
	var g := goal - position
	g.y = 0
	if not zone.can_stand(goal, radius):
		ring_dir = -ring_dir
	if g.length() > 0.5:
		var mv := g.normalized()
		if clear:
			_move(mv, _spd() * 0.75, delta)
		else:
			_move_around(pl, _spd(), delta)
		vis.moving = true
	else:
		vis.moving = false

func _allies_near(r: float) -> int:
	var n := 0
	for o in zone.monsters:
		if o != self and o is Goblin and not o.dead and (o as Goblin).position.distance_to(position) <= r:
			n += 1
	return n

## 궁수·주술사: 7~9m 거리를 지킨다. 붙으면 물러난다
func _keep_back(pl: Player, dist: float, delta: float) -> bool:
	var clear := zone.line_clear(position, pl.position, 0.15)
	if dist < 4.0:
		_move(-facing, _spd() * 1.1, delta)
		vis.moving = true
		return false
	if dist > float(t["range"]) or not clear:
		if clear:
			_move(facing, _spd(), delta)
			vis.moving = true
		else:
			_move_around(pl, _spd(), delta)
		return false
	if dist < BACK_R.x:
		_move(-facing, _spd() * 0.7, delta)
		vis.moving = true
	else:
		vis.moving = false
	return true

func _archer(pl: Player, dist: float, delta: float) -> void:
	var ok := _keep_back(pl, dist, delta)
	if not ok:
		return
	if s1_cd <= 0.0 and dist <= float(t["range"]) + 1.0:
		skill_pos = pl.position
		_begin_cast("rain", "화살 비", RAIN_WIND)
		s1_cd = RAIN_CD
		tele = Art.fan(RAIN_R, 360.0, Color(1.0, 0.15, 0.1, 0.12))
		tele.position = skill_pos + Vector3(0, 0.06, 0)
		zone.add_child(tele)
		return
	if cd <= 0.0:
		_start_attack(pl)

func _shaman(pl: Player, dist: float, delta: float) -> void:
	# 치유: 생명 70% 아래인 동료(나 포함) 중 가장 다친 쪽
	if s1_cd <= 0.0:
		var best: Goblin = null
		for o in zone.monsters:
			if o is Goblin and not o.dead and (o as Goblin).position.distance_to(position) <= 10.0 and (o as Goblin).hp < (o as Goblin).max_hp * 0.7:
				if best == null or (o as Goblin).hp / (o as Goblin).max_hp < best.hp / best.max_hp:
					best = o
		if best:
			skill_target = best
			_begin_cast("heal", "치유", HEAL_WIND)
			s1_cd = HEAL_CD
			return
	# 보호막: 붙어 싸우는 전사부터
	if s2_cd <= 0.0:
		var tgt: Goblin = null
		for o in zone.monsters:
			if o is Goblin and not o.dead and o != self and (o as Goblin).shield_hp <= 0.0 and (o as Goblin).position.distance_to(position) <= 10.0:
				if tgt == null or ((o as Goblin).engaged and not tgt.engaged):
					tgt = o
		if tgt:
			skill_target = tgt
			_begin_cast("shield", "보호막", SHIELD_WIND)
			s2_cd = SHIELD_CD
			return
	var ok := _keep_back(pl, dist, delta)
	if ok and cd <= 0.0:
		_start_attack(pl)

# ───────── 기술: 시전 막대 ─────────
func _begin_cast(kind: String, label: String, wind: float) -> void:
	state = "cast"
	state_t = 0.0
	skill = kind
	cast_name = label
	cast_total = wind * (0.8 if enraged else 1.0)
	vis.moving = false
	_clear_tele()
	vis.play_attack(cast_total)

func _begin_charge(pl: Player) -> void:
	skill_dir = pl.position - position
	skill_dir.y = 0
	skill_dir = skill_dir.normalized()
	facing = skill_dir
	_begin_cast("charge", "방패 돌진", CHARGE_WIND)
	s1_cd = CHARGE_CD
	tele = Art.box(Vector3(1.3, 0.02, CHARGE_LEN), Color(1.0, 0.15, 0.1, 0.3))
	tele.position = position + skill_dir * (CHARGE_LEN * 0.5) + Vector3(0, 0.07, 0)
	tele.rotation.y = atan2(skill_dir.x, skill_dir.z)
	zone.add_child(tele)
	main.sfx.play("charge", -6.0)

func _cast_tick(pl: Player, delta: float) -> void:
	vis.moving = false
	state_t += delta
	if skill == "charge":
		facing = skill_dir
	if tele and tele.material_override is StandardMaterial3D:
		var m: StandardMaterial3D = tele.material_override
		m.albedo_color.a = 0.12 + 0.34 * clampf(state_t / cast_total, 0.0, 1.0)
	if state_t < cast_total:
		return
	_clear_tele()
	cast_total = 0.0
	match skill:
		"charge":
			state = "dash"
			move_t = 0.24
			dash_hit = false
			main.sfx.play("dash", -4.0)
			return
		"cry":
			main.fx_ring(position, CRY_R, Color(1.0, 0.75, 0.3, 0.6), 0.45)
			main.sfx.play("growl", -3.0, 0.9)
			for o in zone.monsters:
				if o is Goblin and not o.dead and (o as Goblin).position.distance_to(position) <= CRY_R:
					(o as Goblin).def_buff_t = CRY_SEC
			main.add_floater(position + Vector3(0, 2.1, 0), "함성! 방어 +30%", Color(1.0, 0.8, 0.4), false)
		"rain":
			main.fx_ring(skill_pos, RAIN_R, Color(1.0, 0.5, 0.3, 0.6), 0.3)
			main.sfx.play("arrow", 0.0)
			if not pl.dead and pl.position.distance_to(skill_pos) <= RAIN_R + 0.2:
				pl.take_damage(atk * RAIN_MULT, self, false)
		"heal":
			if skill_target and is_instance_valid(skill_target) and not skill_target.dead:
				var amt := roundf(skill_target.max_hp * HEAL_K)
				skill_target.hp = minf(skill_target.max_hp, skill_target.hp + amt)
				main.fx_ring(skill_target.position, 1.4, Color(0.5, 1.0, 0.5, 0.7), 0.4)
				main.add_floater(skill_target.position + Vector3(0, 1.9, 0), "+%d" % int(amt), Color(0.5, 1.0, 0.5), false)
		"shield":
			if skill_target and is_instance_valid(skill_target) and not skill_target.dead:
				skill_target.shield_hp = SHIELD_HP * Game.depth_power()
				skill_target.shield_t = SHIELD_SEC
				main.fx_ring(skill_target.position, 1.2, Color(0.6, 0.85, 1.0, 0.7), 0.35)
				main.add_floater(skill_target.position + Vector3(0, 1.9, 0), "보호막", Color(0.6, 0.85, 1.0), false)
	skill_target = null
	state = "recover"
	state_t = 0.0

func _dash_tick(pl: Player, delta: float) -> void:
	move_t -= delta
	var before := position
	position = zone.slide(position, skill_dir * (CHARGE_LEN / 0.24) * delta, radius)
	position.y = 0.0
	vis.moving = true
	if not dash_hit and not pl.dead:
		var rel := pl.position - position
		rel.y = 0
		if rel.length() < radius + 0.75:
			dash_hit = true
			var hp0 := float(Game.p["hp"])
			pl.take_damage(atk * CHARGE_MULT, self, true)
			if float(Game.p["hp"]) < hp0 - 0.01:
				# 넘어뜨린다: 크게 밀려나고 1초 동안 느려진다
				pl.lunge = skill_dir * 10.0
				pl.slow_t = maxf(pl.slow_t, 1.0)
				main.add_floater(pl.position + Vector3(0, 2.2, 0), "넘어짐!", Color(1.0, 0.6, 0.4), false)
				main.add_shake(0.25)
	if move_t <= 0.0 or before.distance_to(position) < 0.01:
		state = "recover"
		state_t = 0.0

# ───────── 맞기 ─────────
func take_damage(dmg: float, crit: bool, from_dir: Vector3, stun_t: float, knock_power: float) -> void:
	if dead:
		return
	if shield_hp > 0.0 and not Game.debug_onehit:
		var ab := minf(shield_hp, dmg)
		shield_hp -= ab
		dmg -= ab
		if ab > 0.0:
			main.add_floater(position + Vector3(randf_range(-0.3, 0.3), 1.6, 0), "흡수 %d" % int(ab), Color(0.6, 0.85, 1.0), false)
		if dmg <= 0.0:
			vis.flash()
			show_hp_t = 5.0
			_on_hit()
			return
	# 치유 시전은 때리면 끊긴다
	if state == "cast" and skill == "heal":
		_clear_tele()
		cast_total = 0.0
		skill_target = null
		state = "fight"
		s1_cd = 4.0
		main.add_floater(position + Vector3(0, 2.1, 0), "끊김!", Color(1.0, 0.9, 0.5), true)
	# 돌진·시전 중에는 밀리지 않는다 (예고가 흔들리지 않게)
	var kp := 0.0 if (state == "cast" or state == "dash") else knock_power
	var st := 0.0 if (state == "cast" or state == "dash") else stun_t
	var prev_state := state
	super.take_damage(dmg, crit, from_dir, st, kp)
	if dead:
		return
	if prev_state == "cast" or prev_state == "dash":
		state = prev_state   # Monster.take_damage가 상태를 바꾸지 않게
	_on_hit()
	# 야숨 눈치: 맞으면 가끔 뒤로 펄쩍 물러난다
	if role == "warrior" and hop_cd <= 0.0 and not busy() and randf() < HOP_P:
		hop_cd = HOP_CD
		var away: Vector3 = position - main.player.position
		away.y = 0
		if away.length() > 0.01:
			move_dir = away.normalized()
			move_t = 0.25
			_clear_tele()
			state = "hop"

func _on_hit() -> void:
	hit_t = HIT_HOLD
	if state == "idle" or state == "suspect" or state == "return" or state == "chase":
		state = "fight"
		_alert_pack()
	lost_t = 0.0
	last_seen = main.player.position


## 전사의 공격: 평타(예고 없음) ↔ 강타(부채꼴 예고). 궁수·주술사는 그대로
func _start_attack(pl: Player) -> void:
	if role != "warrior":
		atk_mult = 1.0
		super(pl)
		return
	if swing_n >= SMASH_EVERY and smash_cd <= 0.0:
		swing_n = 0
		smash_cd = SMASH_CD
		super(pl)   # 부채꼴 예고가 깔린다
		attack_kind = "smash"
		cur_windup = SMASH_WIND
		atk_mult = SMASH_MULT
		vis.play_attack(cur_windup)
		main.add_floater(position + Vector3(0, 2.0, 0), "강타", Color(1.0, 0.55, 0.35), false)
		return
	swing_n += 1
	state = "windup"
	state_t = 0.0
	cur_windup = AUTO_WIND
	attack_kind = "auto"
	atk_mult = AUTO_MULT
	_clear_tele()
	vis.play_attack(cur_windup)

func _resolve_attack(pl: Player) -> void:
	var k := attack_kind
	super(pl)
	if k == "auto":
		cd = AUTO_CD
	atk_mult = 1.0
