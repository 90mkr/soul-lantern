class_name Player
extends Node3D
## 플레이어(검사). 「의도(intent)」만 받아서 움직인다.
## 의도는 지금은 화면 조작(HUD)·키보드·자동사냥이 만들고,
## 멀티플레이를 붙일 때는 이 의도를 서버로 보내는 구조로 바꾸면 된다.

const SKILLS := [
	{"name": "강타", "cd": 4.0, "desc": "앞을 크게 베어 큰 피해"},
	{"name": "방패 돌진", "cd": 7.0, "desc": "돌진해 적을 기절"},
	{"name": "회전 베기", "cd": 9.0, "desc": "주변 모든 적 공격"},
	{"name": "전투 함성", "cd": 18.0, "desc": "6초간 공격력 증가"},
]
const RADIUS := 0.34

var main: Node
var zone: Zone
var vis: Humanoid
var light: OmniLight3D

var intent := {"move": Vector2.ZERO, "attack": false, "block": false, "skill": -1, "awaken": false, "potion": false, "aim": Vector3.ZERO, "aim_atk": Vector3.ZERO, "aim_pt": Vector3.ZERO, "aim_pt_ok": false, "roll": false}
var facing := Vector3(0, 0, 1)
var atk_cd := 0.0
var lock_t := 0.0
var skill_cd: Array[float] = [0.0, 0.0, 0.0, 0.0]
var potion_cd := 0.0
var orbs := 0.0
var empower := false
var awaken_t := 0.0
var buff_t := 0.0
var blocking := false
var block_t := 0.0
var dash_t := 0.0
var dash_dir := Vector3.ZERO
var dash_hit: Array = []
var invuln := 0.0
## (12-04 팀장님) 스페이스 구르기: 4m를 0.4초에 · 처음 0.3초 무적 · 재사용 3초
const ROLL_DIST := 4.0
const ROLL_TIME := 0.4
const ROLL_INVULN := 0.3
const ROLL_CD := 3.0
var roll_t := 0.0
var roll_cd := 0.0
var roll_dir := Vector3.ZERO
var dead := false
var combo_i := 0
var combo_t := 0.0
var lunge := Vector3.ZERO
var pending: Array = []   # 예약된 타격 {t, fn}
var waves: Array = []     # 검기 {node, dir, t, hit}
var kit: MageKit = null   # 마법사 전용 기술 (마법사일 때만)

func is_mage() -> bool:
	return String(Game.p.get("hero", "knight")) == "mage"

## 지금 영웅의 기술 4개 (마법사만 따로)
func skill_list() -> Array:
	return MageKit.SKILLS if is_mage() else SKILLS

## 기술 단추 그림
func skill_icon(i: int) -> Texture2D:
	return Art.tex("icons/mage_skill_%d" % i) if is_mage() else Art.tex("icons/skill_%d" % i)

## D(구슬·룬) 단추 그림
func awaken_icon() -> Texture2D:
	return Art.tex("icons/mage_skill_awaken") if is_mage() else Art.tex("icons/skill_awaken")

## 공격하러 다가가는 거리 (마법사는 멀리서 쏜다)
func reach() -> float:
	return MageKit.BASIC_RANGE - 0.7 if is_mage() else 1.55

## 자동 사냥: 이 기술을 지금 써도 되나
func auto_skill_ok(i: int, dist: float) -> bool:
	if skill_cd[i] > 0.0:
		return false
	if is_mage():
		match i:
			0: return dist <= MageKit.Q_RANGE - 1.0
			1: return dist <= MageKit.W_RANGE - 0.5
			2: return dist < 1.6   # 붙으면 빠져나간다
			3: return dist <= MageKit.R_RANGE - 1.0
	return i != 1 or dist > 0.8

func setup(m: Node) -> void:
	main = m
	rebuild_visual()
	light = OmniLight3D.new()
	light.light_color = Color(0.6, 0.82, 1.0)
	light.top_level = true
	light.omni_attenuation = 0.7
	add_child(light)
	refresh_light()

func rebuild_visual() -> void:
	if vis:
		vis.queue_free()
	var mset := String(Game.p.get("hero", "knight"))
	if ModelActor.available(mset):
		var ma := ModelActor.new()
		add_child(ma)
		ma.setup_model(mset)
		vis = ma
		return
	var set_name := "hero_f" if int(Game.p.get("gender", 0)) == 1 else "hero_m"
	if SpriteActor.available(set_name):
		var sa := SpriteActor.new()
		sa.setup_sprite(set_name)
		vis = sa
		add_child(vis)
		return
	vis = Humanoid.new()
	var hair_i := int(Game.p.get("hair", 0)) % Game.HAIR_COLORS.size()
	vis.setup({
		"body": Color(0.33, 0.35, 0.39), "sleeve": Color(0.4, 0.42, 0.46), "belt": Color(0.36, 0.24, 0.16),
		"legs": Color(0.2, 0.21, 0.24), "cloak": Color(0.13, 0.14, 0.17),
		"hair": Game.HAIR_COLORS[hair_i], "gender": int(Game.p.get("gender", 0)),
		"eyes": Color(0.1, 0.1, 0.12), "weapon": "sword", "shield": true, "lantern": "lit",
	})
	add_child(vis)

func refresh_light() -> void:
	var lv := float(Game.level())
	var dark: bool = zone != null and zone.is_dark
	var k := 1.35 if awaken_t > 0.0 else 1.0
	light.omni_range = (10.5 + lv * 0.35) * k if dark else 6.0
	light.light_energy = (3.4 + lv * 0.05) * k if dark else 0.9
	vis.set_flame_scale(minf(1.8, 1.0 + lv * 0.05) * k)
	if vis is SpriteActor:
		(vis as SpriteActor).set_lit(dark)
	elif vis is ModelActor:
		(vis as ModelActor).set_lit(dark)
	light.visible = dark

func atk_mult() -> float:
	var m := 1.0
	if buff_t > 0.0: m += 0.3
	if awaken_t > 0.0: m += 0.3
	return m

func gain_orb(n: float) -> void:
	if awaken_t <= 0.0:
		orbs = minf(3.0, orbs + n)

func _after(delay: float, fn: Callable) -> void:
	pending.append({"t": delay, "fn": fn})

func _process(delta: float) -> void:
	if not Perf.on:
		_proc_body(delta)
		return
	var _t0 := Time.get_ticks_usec()
	_proc_body(delta)
	Perf.add("player", Time.get_ticks_usec() - _t0)

func _proc_body(delta: float) -> void:
	light.global_position = global_position + Vector3(0, 2.4, 1.6)
	if dead or zone == null:
		return
	atk_cd -= delta
	lock_t -= delta
	combo_t -= delta
	if lunge.length() > 0.2:
		position = zone.slide(position, lunge * delta, RADIUS)
		lunge = lunge.lerp(Vector3.ZERO, minf(1.0, delta * 14.0))
	potion_cd -= delta
	roll_cd -= delta
	slow_t -= delta * (1.0 / 0.6 if Game.ins_on("steady") else 1.0)   # 불굴 각인: 느려짐 40% 짧게
	hunt_t -= delta
	bog = zone.bog_step(position, bog, delta)
	_regen_tick(delta)
	if not dead:
		Game.hot_tick(delta)   # (12-04) 치유 물약: 10초 동안 나눠 회복, 맞아도 안 끊김
	invuln -= delta
	for i in 4:
		skill_cd[i] = maxf(0.0, skill_cd[i] - delta)
	if buff_t > 0.0:
		buff_t -= delta
	if awaken_t > 0.0:
		awaken_t -= delta
		if awaken_t <= 0.0:
			_awaken_finish()
	# 예약 타격
	for e: Dictionary in pending.duplicate():
		e["t"] = float(e["t"]) - delta
		if float(e["t"]) <= 0.0:
			pending.erase(e)
			if (e["fn"] as Callable).is_valid():   # 영웅을 바꿔 기술 묶음이 사라졌으면 건너뛴다
				(e["fn"] as Callable).call()
	_update_waves(delta)
	if is_mage():
		if kit == null:
			kit = MageKit.new(self)
		kit.update(delta)
	elif kit:
		kit.clear()
		kit = null

	if bool(intent["potion"]):
		intent["potion"] = false
		if potion_cd > 0.0:
			main.add_floater(position + Vector3(0, 2.2, 0), "물약 대기 %d초" % int(ceilf(potion_cd)), Color(0.85, 0.85, 0.9), false)
		else:
			var pk := Game.potion_sel()
			if Game.use_potion(pk):
				potion_cd = Game.potion_cd()
				main.sfx.play("potion")
				main.add_floater(position + Vector3(0, 1.8, 0), "%s · 10초 회복" % String(Game.POTIONS[pk]["name"]), Color(0.5, 1.0, 0.6), false)
	if bool(intent["awaken"]):
		intent["awaken"] = false
		_try_awaken()

	# 구르기
	if bool(intent["roll"]):
		intent["roll"] = false
		_try_roll()
	if roll_t > 0.0:
		roll_t -= delta
		position = zone.slide(position, roll_dir * (ROLL_DIST / ROLL_TIME) * delta, RADIUS)
		vis.moving = false
		_face(delta)
		position.y = 0.0
		return

	# 돌진 중
	if dash_t > 0.0:
		dash_t -= delta
		position = zone.slide(position, dash_dir * 17.0 * delta, RADIUS)
		for m: Monster in zone.monsters.duplicate():
			if not dash_hit.has(m) and m.position.distance_to(position) < 1.3 + m.radius:
				dash_hit.append(m)
				main.deal(m, 1.2 * _emp_mult(), dash_dir, 1.3, 7.0)
		vis.moving = true
		_face(delta)
		return

	blocking = bool(intent["block"]) and lock_t <= 0.0
	if blocking:
		block_t += delta
	else:
		block_t = 0.0
	vis.blocking = blocking
	if blocking and (intent["aim"] as Vector3).length() > 0.1:
		facing = intent["aim"]

	var mv: Vector2 = intent["move"]
	var moving := mv.length() > 0.12 and lock_t <= 0.0
	if moving:
		var dir := Vector3(mv.x, 0, mv.y)
		if dir.length() > 1.0:
			dir = dir.normalized()
		var speed := (2.2 if blocking else 5.4) * Game.move_mult() * (1.15 if hunt_t > 0.0 else 1.0) * (0.55 if slow_t > 0.0 else 1.0)
		var tm := zone.move_mult_at(position, dir)   # 얕은 물·흐르는 물
		if Game.ins_on("wade"):
			tm = maxf(1.0, tm)   # 물살 각인: 물에서 느려지지 않음
		speed *= tm
		speed *= zone.bog_mult(position, bog)   # 늪: 오래 있을수록 느려진다 (물살 각인은 듣지 않음)
		if Game.ins_on("sneak") and zone.bush_at(position) >= 0:
			speed *= 1.2   # 잠행 각인
		if Game.ins_on("sprint") and Game.in_raid():
			_sprint_t -= delta
			if _sprint_t <= 0.0:
				_sprint_t = 0.25
				_sprint_on = not main.fighting_now()
			if _sprint_on:
				speed *= 1.12   # 질주 각인
		position = zone.slide(position, dir * speed * delta, RADIUS)
		if not blocking or (intent["aim"] as Vector3).length() < 0.1:
			facing = dir.normalized()
	vis.moving = moving
	var fp := zone.flow_push(position)   # 흐르는 물: 서 있어도 물길 쪽으로 밀린다
	if fp != Vector3.ZERO:
		position = zone.slide(position, fp * delta, RADIUS)

	var sk := int(intent["skill"])
	intent["skill"] = -1
	if sk >= 0 and sk < 4 and skill_cd[sk] <= 0.0 and lock_t <= 0.0:
		_use_skill(sk)
	elif (bool(intent["attack"]) or atk_buffer > 0.0) and atk_cd <= 0.0 and lock_t <= 0.0 and not blocking:
		atk_buffer = 0.0
		_basic_attack()
	elif bool(intent["attack"]) and atk_cd > 0.0 and atk_cd < 0.22:
		atk_buffer = 0.3   # 조금 일찍 누른 것도 다음 타로 이어 준다
	atk_buffer = maxf(0.0, atk_buffer - delta)
	_face(delta)
	position.y = 0.0

func _try_roll() -> void:
	if roll_t > 0.0 or dash_t > 0.0 or lock_t > 0.0:
		return
	if roll_cd > 0.0:
		main.add_floater(position + Vector3(0, 2.2, 0), "구르기 대기 %d초" % int(ceilf(roll_cd)), Color(0.85, 0.85, 0.9), false)
		return
	# 방향: 이동 키(누르는 중) → 마우스 쪽 → 보고 있는 쪽
	var mv: Vector2 = intent["move"]
	var d := Vector3(mv.x, 0, mv.y)
	if d.length() < 0.12:
		d = intent["aim"]
	if d.length() < 0.1:
		d = facing
	d.y = 0
	roll_dir = d.normalized()
	facing = roll_dir
	roll_t = ROLL_TIME
	roll_cd = ROLL_CD
	invuln = maxf(invuln, ROLL_INVULN)
	atk_buffer = 0.0
	lunge = Vector3.ZERO
	main.sfx.play("dash", -3.0, 0.8)
	if vis.has_method("play_roll"):
		vis.play_roll(ROLL_TIME)

func _face(delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.z), minf(1.0, delta * 18.0))

func _aim(basic := false) -> void:
	var a: Vector3 = intent["aim_atk"] if basic and (intent["aim_atk"] as Vector3).length() > 0.1 else intent["aim"]
	if a.length() > 0.1:
		facing = a.normalized()
		return
	var m: Monster = main.nearest_monster(position, 3.6)
	if m:
		var d := m.position - position
		d.y = 0
		if d.length() > 0.05:
			facing = d.normalized()

func _emp_mult() -> float:
	return 1.5 if empower else 1.0

## 3연타: 대각 베기 → 되받아 가로 베기 → 크게 내려치기. 앞 타의 끝 자세에서 다음 타가 바로 이어진다.
## 휘두르는 도중에 누른 공격은 기억해 두었다가 바로 다음 타로 잇는다 (손이 조금 빨라도 끊기지 않게)
const COMBO_HIT := [0.13, 0.11, 0.19]     # 누르고 칼이 닿기까지
const COMBO_CD := [0.33, 0.31, 0.6]       # 다음 타까지
const COMBO_LOCK := [0.15, 0.13, 0.27]    # 그동안 못 움직이는 시간
var atk_buffer := 0.0

func _basic_attack() -> void:
	if is_mage() and kit:
		kit.basic()
		return
	_aim(true)
	var chain := combo_t > 0.0   # 앞 타가 끝나기 전에 이어 치는가 (3타 뒤 다시 1타로 넘어갈 때도)
	if combo_t <= 0.0:
		combo_i = 0
	var step := combo_i
	combo_i = (combo_i + 1) % 3
	var fast := (0.75 if awaken_t > 0.0 else 1.0) * Game.aspd_time_mult()   # 검신 각성 × 공격 속도
	atk_cd = float(COMBO_CD[step]) * fast
	lock_t = float(COMBO_LOCK[step]) * fast
	combo_t = atk_cd + 0.45   # 이 안에 다시 치면 다음 타로 이어진다
	var t_hit := float(COMBO_HIT[step]) * fast
	if vis.has_method("play_combo"):
		vis.play_combo(step, t_hit, chain)
	else:
		vis.play_attack(t_hit)
	var near: Monster = main.nearest_monster(position, 1.4)
	if step == 2:
		main.sfx.play("swing_heavy", -2.0, 1.15)
		lunge = facing * (4.5 if near == null else 1.6)   # 마무리는 크게 한 발 내디딘다
	else:
		main.sfx.play("swing", 0.0, 1.0 + 0.12 * step)
		lunge = facing * (2.6 if near == null else 0.9)
	_after(t_hit, _hit_basic.bind(facing, step))

## (12-03) 스페이스 평타가 정한 적: 휘두르는 사이 조금 움직여도 반드시 맞는다
var basic_target: Monster = null

func _hit_basic(f: Vector3, step: int) -> void:
	var tg := basic_target
	basic_target = null
	var tg_hp := tg.hp if tg != null and is_instance_valid(tg) and not tg.dead else -1.0
	var n := 0
	if step == 2:
		main.fx_slash(position, f, 2.8, 150.0, Color(1.0, 0.92, 0.7, 0.95), 1.0, true)
		n = main.hit_cone(position, f, 2.8, 150.0, 1.7, 0.25, 7.0)
	else:
		main.fx_slash(position, f, 2.4, 115.0, Color(0.85, 0.93, 1.0, 0.8), 1.0 if step == 0 else -1.0, false)
		n = main.hit_cone(position, f, 2.4, 115.0, 1.0, 0.0, 3.2)
	if tg_hp > 0.0 and is_instance_valid(tg) and not tg.dead and is_equal_approx(tg.hp, tg_hp) and tg.position.distance_to(position) - tg.radius < 4.0:
		# 휘두른 방향 밖으로 빠졌어도 정한 적은 맞힌다
		var dv := tg.position - position
		dv.y = 0
		main.deal(tg, 1.7 if step == 2 else 1.0, dv.normalized() if dv.length() > 0.05 else f, 0.25 if step == 2 else 0.0, 7.0 if step == 2 else 3.2)
		n += 1
	if n > 0:
		gain_orb((0.12 if step == 2 else 0.07) * minf(2.0, float(n)))
	if awaken_t > 0.0:
		_fire_wave(f)

func _use_skill(i: int) -> void:
	skill_cd[i] = float(skill_list()[i]["cd"]) * Game.cd_mult()
	var em := _emp_mult()
	var was_emp := empower
	empower = false
	if is_mage() and kit:
		kit.skill(i, em, was_emp)
		return
	_aim()
	var f := facing
	match i:
		0:
			lock_t = 0.36
			vis.play_attack(0.26)
			main.sfx.play("swing_heavy")
			lunge = f * 4.0
			_after(0.2, _hit_heavy.bind(f, em, was_emp))
		1:
			dash_t = 0.26
			dash_dir = f
			dash_hit.clear()
			invuln = 0.3
			main.sfx.play("dash")
			empower = was_emp   # 돌진 중 타격에 강화 적용
			_after(0.27, _end_dash.bind(f, was_emp))
		2:
			lock_t = 0.36
			vis.play_spin()
			main.sfx.play("swing_heavy", 0.0, 1.25)
			_after(0.14, _hit_spin.bind(em, was_emp))
		3:
			buff_t = 6.0 * (1.5 if was_emp else 1.0)
			lock_t = 0.2
			main.sfx.play("shout")
			main.add_shake(0.2)
			main.fx_ring(position, 3.5, Color(1.0, 0.6, 0.3, 0.5), 0.4)
			main.add_floater(position + Vector3(0, 1.9, 0), "공격력 증가!", Color(1.0, 0.7, 0.4), false)
			main.hit_circle(position, 3.5, 0.2, 0.6, 3.0)

func _hit_heavy(f: Vector3, em: float, was_emp: bool) -> void:
	main.fx_slash(position, f, 3.2, 140.0, Color(1.0, 0.85, 0.5, 1.0), 1.0, true)
	main.add_shake(0.2)
	var n: int = main.hit_cone(position, f, 3.0, 130.0, 2.0 * em, 0.3, 6.0)
	if n > 0:
		gain_orb(0.16)
	if was_emp or awaken_t > 0.0:
		_fire_wave(f)

func _end_dash(f: Vector3, was_emp: bool) -> void:
	empower = false
	gain_orb(0.1 * minf(3.0, float(dash_hit.size())))
	if was_emp or awaken_t > 0.0:
		_fire_wave(f)

func _hit_spin(em: float, was_emp: bool) -> void:
	main.fx_ring(position, 3.0, Color(0.9, 0.95, 1.0, 0.5), 0.25)
	main.fx_slash(position, facing, 3.0, 350.0, Color(0.85, 0.93, 1.0, 0.9), 1.0, true)
	var n: int = main.hit_circle(position, 3.0, 1.5 * em, 0.0, 5.0)
	if n > 0:
		gain_orb(0.08 * minf(4.0, float(n)))
	if was_emp or awaken_t > 0.0:
		for k in 4:
			_fire_wave(Vector3(cos(k * PI * 0.5), 0, sin(k * PI * 0.5)))

func _try_awaken() -> void:
	if awaken_t > 0.0:
		return
	if orbs >= 3.0:
		orbs = 0.0
		awaken_t = 10.0
		invuln = 0.6
		main.sfx.play("awaken")
		main.hitstop(0.12)
		main.fx_ring(position, 5.0, Color(0.67, 0.46, 1.0, 0.7) if is_mage() else Color(0.5, 0.8, 1.0, 0.7), 0.5)
		main.add_shake(0.3)
		main.hit_circle(position, 4.0, 0.8, 0.8, 6.0)
		if is_mage():
			if kit:
				kit.on_awaken()
			Game.message.emit("황혼의 룬 해방! 10초 동안 모든 기술이 강화되고 평타가 세 갈래로 날아갑니다.", Color(0.78, 0.66, 1.0))
		else:
			Game.message.emit("검신 각성! 10초 동안 모든 공격이 검기를 날립니다.", Color(0.55, 0.85, 1.0))
		refresh_light()
	elif orbs >= 1.0 and not empower:
		orbs -= 1.0
		empower = true
		main.sfx.play("empower")
		main.add_floater(position + Vector3(0, 1.9, 0), "다음 기술 강화", Color(0.78, 0.66, 1.0) if is_mage() else Color(0.55, 0.85, 1.0), false)
		if is_mage() and kit:
			kit.on_empower()

func _awaken_finish() -> void:
	if is_mage() and kit:
		kit.on_awaken_end()
	main.fx_ring(position, 4.8, Color(0.72, 0.55, 1.0, 0.8) if is_mage() else Color(0.6, 0.85, 1.0, 0.8), 0.45)
	main.add_shake(0.4)
	main.sfx.play("slam", -2.0, 1.3)
	main.hit_circle(position, 4.8, 3.0, 0.5, 8.0)
	refresh_light()

func _fire_wave(dir: Vector3) -> void:
	var node := Art.box(Vector3(1.6, 0.5, 0.25), Color(0.55, 0.85, 1.0, 0.8), 3.0)
	node.position = position + dir * 1.0 + Vector3(0, 0.7, 0)
	node.rotation.y = atan2(dir.x, dir.z)
	zone.add_child(node)
	main.sfx.play("wave", -4.0)
	waves.append({"node": node, "dir": dir, "t": 0.55, "hit": []})

func _update_waves(delta: float) -> void:
	for w: Dictionary in waves.duplicate():
		var node: MeshInstance3D = w["node"]
		if not is_instance_valid(node):
			waves.erase(w)
			continue
		w["t"] = float(w["t"]) - delta
		node.position += (w["dir"] as Vector3) * 13.0 * delta
		var gp := node.position
		gp.y = 0
		var hit: Array = w["hit"]
		for m: Monster in zone.monsters.duplicate():
			if not hit.has(m) and m.position.distance_to(gp) < 1.1 + m.radius:
				hit.append(m)
				main.deal(m, 0.8, w["dir"], 0.0, 3.0)
		if float(w["t"]) <= 0.0 or zone.is_blocked(int(floor(gp.x)), int(floor(gp.z))):
			waves.erase(w)
			node.queue_free()

var slow_t := 0.0   # 독 웅덩이 등: 느려짐
var hunt_t := 0.0   # 사냥꾼 반지: 처치 뒤 빨라짐
var bog := 0.0      # 늪에 빠진 정도 0~1 (늪 안에서 2.5초면 1, 나오면 0.8초에 0)

func take_damage(raw: float, attacker: Monster, blockable: bool) -> void:
	if dead or invuln > 0.0:
		return
	if Game.debug_god:   # 디버그 무적
		return
	if attacker != null:
		raw *= Game.mon_atk_mult()   # 탐욕: 몬스터가 더 아프게 때린다
	var r := Game.roll(raw, 1.0, Game.defense(), 0.0)
	var dmg := maxf(1.0, roundf(float(r["dmg"]) * Game.taken_mult()))   # 강철 피부
	hurt_ms = Time.get_ticks_msec()
	if Game.ins_on("brace") and float(Game.p["hp"]) < Game.max_hp() * 0.3:
		dmg = maxf(1.0, roundf(dmg * 0.85))   # 버팀 각인
	if Game.ins_on("thorns") and attacker != null and is_instance_valid(attacker) and not attacker.dead:
		var bk := attacker.position - position
		bk.y = 0
		attacker.take_damage(maxf(1.0, roundf(dmg * 0.3)), false, bk.normalized() if bk.length() > 0.01 else Vector3(0, 0, 1), 0.0, 1.0)   # 가시 각인
	# 가시 갑옷: 받은 피해의 %만큼 나를 때린 몬스터가 다친다
	if attacker != null and is_instance_valid(attacker) and not attacker.dead and Game.perk("thorn") > 0:
		var back := attacker.position - position
		back.y = 0
		attacker.take_damage(maxf(1.0, roundf(dmg * 0.01 * Game.perk_val("thorn"))), false, back.normalized() if back.length() > 0.01 else Vector3(0, 0, 1), 0.0, 1.0)
	if Game.ring_special() == "grit" and float(Game.p["hp"]) < Game.max_hp() * 0.3:
		dmg = maxf(1.0, roundf(dmg * 0.8))   # 불굴 반지
	if blocking and blockable and attacker:
		var to_a := attacker.position - position
		to_a.y = 0
		if to_a.length() < 0.05 or facing.dot(to_a.normalized()) > -0.2:
			if block_t < 0.32:
				gain_orb(0.6)
				attacker.take_damage(1.0, false, to_a.normalized(), 1.2, 5.0)
				main.sfx.play("perfect")
				main.hitstop(0.13)
				main.add_shake(0.22)
				main.fx_impact(position + to_a.normalized() * 0.6 + Vector3(0, 1.0, 0), Color(0.7, 0.9, 1.0, 1.0), 1.6)
				main.fx_sparks(position + to_a.normalized() * 0.6 + Vector3(0, 1.0, 0), to_a.normalized(), 10, Color(0.75, 0.9, 1.0), 6.0)
				main.add_floater(position + Vector3(0, 1.9, 0), "완벽한 방어!", Color(0.55, 0.85, 1.0), true)
				main.fx_ring(position, 1.6, Color(0.6, 0.85, 1.0, 0.7), 0.25)
				return
			dmg = maxf(1.0, roundf(dmg * 0.3))
			main.add_floater(position + Vector3(0, 1.9, 0), "방어", Color(0.75, 0.8, 0.9), false)
			main.sfx.play("block")
			main.fx_sparks(position + to_a.normalized() * 0.5 + Vector3(0, 1.0, 0), to_a.normalized(), 5, Color(1.0, 0.9, 0.6), 4.0)
			Game.p["hp"] = float(Game.p["hp"]) - dmg
			Game.changed.emit()
			main.add_shake(0.1)
			lunge = -to_a.normalized() * 3.0
			main.add_floater(position + Vector3(0, 1.6, 0), "-%d" % int(dmg), Color(1.0, 0.6, 0.5), false)
			if float(Game.p["hp"]) <= 0.0 and (_last_breath() or _ember()):
				return
			if float(Game.p["hp"]) <= 0.0:
				Game.p["hp"] = 0.0
				dead = true
				vis.die()
				main.on_player_dead()
			return
	Game.p["hp"] = float(Game.p["hp"]) - dmg
	Game.changed.emit()
	vis.flash()
	vis.hit_react(0.8)
	main.on_player_hurt(dmg / Game.max_hp())
	if attacker:
		var away := position - attacker.position
		away.y = 0
		if away.length() > 0.05:
			lunge = away.normalized() * 4.0
	main.add_floater(position + Vector3(0, 1.6, 0), "-%d" % int(dmg), Color(1.0, 0.35, 0.3), false)
	if float(Game.p["hp"]) <= 0.0 and (_last_breath() or _ember()):
		return
	if float(Game.p["hp"]) <= 0.0:
		Game.p["hp"] = 0.0
		dead = true
		vis.die()
		main.on_player_dead()

var hurt_ms := 0
var _sprint_t := 0.0
var _sprint_on := false
var _regen_acc := 0.0
## 재생 각인: 5초 동안 안 맞으면 초당 최대 생명 1% 회복 (출격 중)
func _regen_tick(delta: float) -> void:
	if dead or not Game.in_raid() or not Game.ins_on("regen") or Time.get_ticks_msec() - hurt_ms < 5000:
		return
	if float(Game.p["hp"]) >= Game.max_hp():
		return
	_regen_acc += delta
	if _regen_acc >= 1.0:
		_regen_acc = 0.0
		Game.heal(Game.max_hp() * 0.01)

## 꺼지지 않는 불씨 (랜턴 본체 10단계): 판마다 한 번, 죽을 피해를 생명 1로 버틴다
func _ember() -> bool:
	if Game.core_lv() < Game.CORE_EMBER_LV or not Game.in_raid() or bool(Game.raid.get("ember_used", false)):
		return false
	Game.raid["ember_used"] = true
	Game.p["hp"] = 1.0
	invuln = 1.5
	Game.changed.emit()
	main.add_floater(position + Vector3(0, 2.3, 0), "꺼지지 않는 불씨!", Color(0.8, 0.62, 1.0), true)
	main.fx_ring(position, 2.6, Color(0.75, 0.55, 1.0, 0.85), 0.45)
	main.hitstop(0.15)
	main.add_shake(0.3)
	main.sfx.play("revive")
	Game.message.emit("랜턴의 불씨가 죽음을 한 번 막았습니다.", Color(0.8, 0.62, 1.0))
	return true

## 마지막 숨결: 한 판에 한 번, 죽는 대신 생명 20%로 버틴다 (그다음 1.2초 무적)
func _last_breath() -> bool:
	if Game.perk("lastbreath") <= 0 or bool(Game.raid.get("breath_used", false)):
		return false
	Game.raid["breath_used"] = true
	Game.p["hp"] = roundf(Game.max_hp() * 0.2)
	invuln = 1.2
	Game.changed.emit()
	main.add_floater(position + Vector3(0, 2.3, 0), "마지막 숨결!", Color(1.0, 0.85, 0.4), true)
	main.fx_ring(position, 2.4, Color(1.0, 0.85, 0.4, 0.8), 0.4)
	main.hitstop(0.15)
	main.add_shake(0.3)
	main.sfx.play("revive")
	Game.message.emit("마지막 숨결이 죽음을 한 번 막았습니다.", Color(1.0, 0.85, 0.4))
	return true

func reset_state() -> void:
	dead = false
	bog = 0.0
	vis.revive()
	pending.clear()
	if kit:
		kit.clear()
	for w: Dictionary in waves:
		if is_instance_valid(w["node"]):
			(w["node"] as Node).queue_free()
	waves.clear()
	dash_t = 0.0
	roll_t = 0.0
	roll_cd = 0.0
	intent["roll"] = false
	lunge = Vector3.ZERO
	combo_i = 0
	lock_t = 0.0
	blocking = false
	empower = false
	invuln = 1.0
	intent["move"] = Vector2.ZERO
	intent["attack"] = false
	intent["block"] = false
