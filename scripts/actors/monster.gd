class_name Monster
extends Node3D
## 몬스터. 대기 → 추적 → 공격 예고(바닥 붉은 표시) → 공격 → 회복 순서로 움직인다.
## 공격 예고가 끝나는 순간에 방패로 막으면 「완벽한 방어」.

const TYPES := {
	"rat": {"name": "무덤 쥐", "hp": 26.0, "atk": 6.0, "def": 0.0, "speed": 3.6, "range": 1.2, "windup": 0.4, "cd": 1.4, "exp": 8.0, "gold": [1, 4], "radius": 0.34, "aggro": 6.0, "angle": 100.0,
		"vis": {"kind": "rat"}},
	"skeleton": {"name": "해골 병사", "hp": 52.0, "atk": 10.0, "def": 2.0, "speed": 2.7, "range": 1.7, "windup": 0.6, "cd": 1.9, "exp": 16.0, "gold": [3, 8], "radius": 0.38, "aggro": 7.5, "angle": 110.0,
		"vis": {"skin": Color(0.8, 0.78, 0.7), "body": Color(0.66, 0.64, 0.57), "sleeve": Color(0.74, 0.72, 0.65), "legs": Color(0.7, 0.68, 0.6), "boots": Color(0.6, 0.58, 0.5), "belt": Color(0.36, 0.26, 0.2), "eyes": Color(0.4, 0.8, 1.0), "eye_glow": 3.0, "weapon": "sword", "blade": Color(0.5, 0.4, 0.34), "scale": 0.95}},
	"thief": {"name": "랜턴 도둑", "hp": 40.0, "atk": 13.0, "def": 1.0, "speed": 4.1, "range": 1.5, "windup": 0.5, "cd": 1.6, "exp": 21.0, "gold": [5, 12], "radius": 0.38, "aggro": 9.0, "angle": 100.0,
		"vis": {"skin": Color(0.3, 0.36, 0.34), "body": Color(0.17, 0.16, 0.18), "hood": Color(0.13, 0.12, 0.14), "cloak": Color(0.13, 0.12, 0.14), "legs": Color(0.14, 0.14, 0.16), "boots": Color(0.1, 0.1, 0.12), "eyes": Color(1.0, 0.3, 0.2), "eye_glow": 3.0, "hunch": 0.35, "lantern": "broken", "scale": 0.95}},
	"archer": {"name": "해골 궁수", "hp": 34.0, "atk": 11.0, "def": 0.0, "speed": 2.9, "range": 9.5, "windup": 0.85, "cd": 2.6, "exp": 20.0, "gold": [4, 10], "radius": 0.36, "aggro": 12.0, "angle": 20.0, "ranged": true,
		"vis": {"skin": Color(0.78, 0.82, 0.7), "body": Color(0.35, 0.42, 0.3), "sleeve": Color(0.4, 0.46, 0.34), "legs": Color(0.3, 0.33, 0.28), "boots": Color(0.22, 0.22, 0.2), "eyes": Color(0.6, 1.0, 0.4), "eye_glow": 3.0, "scale": 0.92}},
	"wraith": {"name": "황혼의 혼령", "hp": 30.0, "atk": 17.0, "def": 1.0, "speed": 4.3, "range": 1.4, "windup": 0.42, "cd": 1.25, "exp": 7.0, "gold": [1, 4], "radius": 0.33, "aggro": 30.0, "angle": 110.0,
		"vis": {"skin": Color(0.6, 0.55, 0.85), "body": Color(0.3, 0.26, 0.45), "hood": Color(0.25, 0.2, 0.38), "cloak": Color(0.25, 0.2, 0.38), "legs": Color(0.2, 0.18, 0.3), "boots": Color(0.2, 0.18, 0.3), "eyes": Color(0.9, 0.7, 1.0), "eye_glow": 4.0, "hunch": 0.3, "scale": 0.9}},
	# (12-02 팀장님) 강철 거미: 3층부터 넓은 방을 지키는 대형 기계 거미. 꼬리 끝 붉은 눈에서 레이저를 쏜다
	"spider": {"name": "강철 거미", "hp": 600.0, "atk": 20.0, "def": 6.0, "speed": 3.0, "range": 3.0, "windup": 0.75, "cd": 1.7, "exp": 120.0, "gold": [0, 0], "radius": 0.9, "aggro": 13.0, "angle": 120.0,
		"vis": {"kind": "spider", "scale": 1.0}},
	# (12-04 팀장님) 황야의 고블린: 한 마리 한 마리가 강한 소수 정예. 움직임은 Goblin(goblin.gd)
	"goblin": {"name": "고블린 전사", "hp": 150.0, "atk": 13.0, "def": 3.0, "speed": 3.3, "range": 1.7, "windup": 0.55, "cd": 1.5, "exp": 55.0, "gold": [6, 14], "radius": 0.38, "aggro": 8.0, "angle": 110.0,
		"vis": {"skin": Color(0.45, 0.62, 0.3), "body": Color(0.35, 0.28, 0.2), "legs": Color(0.3, 0.25, 0.18), "boots": Color(0.2, 0.16, 0.12), "eyes": Color(1.0, 0.8, 0.2), "eye_glow": 2.0, "weapon": "sword", "scale": 0.8}},
	"goblin_archer": {"name": "고블린 궁수", "hp": 80.0, "atk": 11.0, "def": 1.0, "speed": 3.1, "range": 10.0, "windup": 0.8, "cd": 2.2, "exp": 45.0, "gold": [5, 12], "radius": 0.36, "aggro": 12.0, "angle": 20.0, "ranged": true,
		"vis": {"skin": Color(0.45, 0.62, 0.3), "body": Color(0.28, 0.32, 0.2), "legs": Color(0.25, 0.25, 0.18), "boots": Color(0.2, 0.16, 0.12), "eyes": Color(1.0, 0.8, 0.2), "eye_glow": 2.0, "scale": 0.76}},
	"goblin_shaman": {"name": "고블린 주술사", "hp": 85.0, "atk": 9.0, "def": 1.0, "speed": 2.9, "range": 9.0, "windup": 0.7, "cd": 2.4, "exp": 50.0, "gold": [6, 14], "radius": 0.36, "aggro": 9.0, "angle": 20.0, "ranged": true,
		"vis": {"skin": Color(0.45, 0.62, 0.3), "body": Color(0.4, 0.25, 0.35), "hood": Color(0.3, 0.2, 0.28), "legs": Color(0.25, 0.2, 0.22), "boots": Color(0.2, 0.16, 0.12), "eyes": Color(0.7, 1.0, 0.5), "eye_glow": 3.0, "scale": 0.78}},
	"boss": {"name": "무덤지기", "hp": 1500.0, "atk": 26.0, "def": 8.0, "speed": 2.3, "range": 3.4, "windup": 0.95, "cd": 2.3, "exp": 200.0, "gold": [90, 130], "radius": 0.49, "aggro": 40.0, "angle": 130.0,
		"vis": {"skin": Color(0.38, 0.48, 0.46), "body": Color(0.2, 0.2, 0.27), "robe": Color(0.2, 0.2, 0.27), "hood": Color(0.15, 0.15, 0.21), "cloak": Color(0.15, 0.15, 0.21), "legs": Color(0.14, 0.14, 0.18), "boots": Color(0.14, 0.14, 0.18), "eyes": Color(0.5, 0.85, 1.0), "eye_glow": 4.0, "hunch": 0.22, "weapon": "shovel", "stolen_lanterns": true, "scale": 2.4}},
}

var main: Node
var zone: Zone
var type_id := "rat"
var t: Dictionary
var level := 1
var hp := 1.0
var max_hp := 1.0
var atk := 1.0
var atk_mult := 1.0   # (12-04) 이번 공격의 피해 배율 (고블린 전사 평타·강타)
var def := 0.0
var radius := 0.35
var vis: Humanoid
var see_k := 0.0   # 시야에 드러난 정도 (0 안 보임 ~ 1 다 보임)
var home := Vector3.ZERO
var state := "idle"
var state_t := 0.0
var wander_to := Vector3.ZERO
var wander_wait := 0.0
var facing := Vector3(0, 0, 1)
var cd := 0.0
var stun := 0.0
var knock := Vector3.ZERO
var tele: MeshInstance3D
var attack_kind := "swing"
var slam_pos := Vector3.ZERO
var cur_windup := 0.5
var respawn := false
var dead := false
var dead_t := 0.0
var is_boss := false
var elite := false
var summoned := false
var no_soul := false   # 영혼을 주지 않는 몬스터 (불려 나온 것·되살아난 것)
var show_hp_t := 0.0
var boss_light: OmniLight3D
var burst_t := 0.0   # 덮치기: 잠깐 훨씬 빨라진다
var hunt_t := 0.0    # 이 시간 동안은 멀어져도 쫓아온다
var shot_dir := Vector3(0, 0, 1)

func setup(m: Node, z: Zone, tid: String, lv: int, pos: Vector3, do_respawn: bool, is_elite := false) -> void:
	main = m
	zone = z
	type_id = tid
	t = TYPES[tid]
	level = maxi(1, lv)
	is_boss = tid == "boss"
	heavy = tid == "spider"
	# 층이 깊어지면 표시 레벨은 오르지만, 강함은 「층 배율」로 따로 곱한다:
	# 생명·공격에 각각 √층수 → 둘을 곱한 전투의 무게가 2층 2배, 3층 3배…
	var dk: float = Game.depth_power()   # = √(층수 × 출격 보상 배율)
	# (12-02 23:17) 미궁 몬스터 레벨은 이제 1·2렙만 (층 깊이는 레벨이 아니라 층 배율로만 오른다)
	var lvk := float(level - 1)
	max_hp = roundf((float(t["hp"]) * (1.0 + 0.28 * lvk) if not is_boss else float(t["hp"])) * dk)
	hp = max_hp
	atk = (float(t["atk"]) * (1.0 + 0.16 * lvk) if not is_boss else float(t["atk"])) * dk
	def = float(t["def"])
	radius = float(t["radius"])
	elite = is_elite and not is_boss
	if elite:
		# 정예: 더 크고 단단하고 아프다. 대신 경험치·전리품이 좋다.
		max_hp *= 3.2
		hp = max_hp
		atk *= 1.5
		def += 4.0   # (12-02) 2 → 4
		radius *= 1.2
	# (12-02) 정예·무덤지기 방어도 층 배율(√층수)을 받는다 — 깊은 층에서 룬의 관통이 의미 있게
	if elite or is_boss:
		def *= dk
	respawn = do_respawn
	home = pos
	position = pos
	wander_to = pos
	if ModelActor.available(tid):
		var ma := ModelActor.new()
		add_child(ma)
		if elite:
			ma.height_mul = 1.32
		ma.setup_model(tid)
		ma.set_lit(zone.is_dark)
		if elite:
			ma.set_tint(Color(1.18, 0.86, 0.62))
		vis = ma
	elif SpriteActor.available(tid):
		var sa := SpriteActor.new()
		sa.setup_sprite(tid)
		vis = sa
		sa.set_lit(zone.is_dark)
	else:
		vis = Humanoid.new()
		vis.setup(t["vis"])
	if vis.get_parent() == null:
		add_child(vis)
	facing = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	if is_boss:
		facing = Vector3(0, 0, 1)
		var l := OmniLight3D.new()
		l.light_color = Color(0.45, 0.75, 1.0)
		l.light_energy = 1.5
		l.omni_range = 7.0
		l.top_level = true
		add_child(l)
		boss_light = l

# ───────── 시야를 이용하는 몬스터 ─────────
## 잠복꾼: 모퉁이 너머·문 옆 사각에 숨어 가만히 기다린다. 모퉁이를 돌아 마주치는 순간 덮친다.
##   미리 고개를 돌려 모퉁이 너머를 보면(시야에 들어오면) 숨어 있는 게 보이므로 대비할 수 있다.
## 그림자 추적자: 내가 안 보고 있을 때만 다가온다. 쳐다보면 그 자리에 멈춘다. 오래 쳐다보면 정체를 드러내고 덤빈다.
const LURK_TRIGGER := 3.4
var lurker := false
var bush_hide := false   # 덤불에 숨어 기다린다: 플레이어가 그 덤불에 들어서거나 바로 옆(2m)에 오면 덮친다
var stalker := false
# 강철 거미
const LASER_CD := 6.0        # 레이저 간격
const LASER_WINDUP := 1.0    # 붉은 조준선이 보이는 시간
const LASER_LEN := 12.0      # 레이저 길이 (벽에 막힌다)
const LASER_MULT := 1.6      # 레이저 피해 = 공격 × 1.6 (1층 기준 32)
const TAIL_MULT := 1.2       # 꼬리 휘두르기 = 공격 × 1.2 (24)
var heavy := false           # 덩치가 커서 밀리지도 멈칫하지도 않는다
var bog := 0.0               # 늪에 빠진 정도 0~1
var laser_cd := 2.5
var laser_len := 12.0
var quick_first := false   # 덮칠 때 첫 공격은 예고가 짧다
var stare_t := 0.0

func make_lurker(look: Vector3) -> void:
	lurker = true
	state = "lurk"
	if look.length() > 0.01:
		facing = look.normalized()
		rotation.y = atan2(facing.x, facing.z)

func make_stalker() -> void:
	stalker = true
	state = "stalk"
	if vis is ModelActor:
		(vis as ModelActor).set_tint(Color(0.62, 0.58, 0.82))

## 숨어 있다가 덮친다
func spring_at(pl: Player) -> void:
	state = "chase"
	burst_t = 0.9
	hunt_t = 10.0
	cd = 0.0
	quick_first = true
	var d := pl.position - position
	d.y = 0
	if d.length() > 0.01:
		facing = d.normalized()
	main.add_floater(position + Vector3(0, 2.0, 0), "기습!", Color(1.0, 0.45, 0.35), true)
	main.sfx.play("ambush", -3.0)
	main.add_shake(0.25)

## 「?」 방의 성난 무덤지기: 보통 무덤지기보다 훨씬 세다
var mega := false
func make_mega() -> void:
	mega = true
	max_hp = roundf(max_hp * 1.5)
	hp = max_hp
	atk *= 1.2
	def += 2.0

## 황혼의 혼령: 안개 속에서 점점이 피어올라 덤빈다. 안개 밖으로 오래 나가면 흩어진다.
var ghost_t := 0.0
var ghost_out := 0.0
var hunter := false   # 랜턴이 2분 아래로 줄면 나오는 「달라붙는 혼령」: 안개 밖에서도 흩어지지 않는다
var spd_mul := 1.0     # 이동 속도 배율 (달라붙는 혼령은 느리게)
var frost_t := 0.0     # 서리의 반지: 남은 느려짐 시간 (이동 -40%)
var frost_prev := Color(1, 1, 1)   # 얼기 전 색
const FROST_SLOW := 0.6
func chill(t: float) -> void:
	var fresh := frost_t <= 0.0
	frost_t = maxf(frost_t, t)
	if fresh and vis is ModelActor:
		frost_prev = (vis as ModelActor).get_tint()
		(vis as ModelActor).set_tint(Color(0.72, 0.9, 1.25))
	if fresh:
		main.add_floater(position + Vector3(0, 1.7, 0), "느려짐", Color(0.7, 0.9, 1.0), false)
func make_wraith() -> void:
	state = "chase"
	hunt_t = 30.0
	cd = randf_range(0.4, 1.2)
	quick_first = true
	ghost_t = 0.0
	if vis is ModelActor:
		(vis as ModelActor).set_tint(Color(0.7, 0.62, 1.15))
		(vis as ModelActor).set_fade(0.0)

func _ghost_tick(delta: float) -> bool:
	ghost_t += delta
	if vis is ModelActor:
		# 처음 0.8초 동안 피어오르고, 그 뒤로는 반쯤 비치며 일렁인다
		var f := clampf(ghost_t / 0.8, 0.0, 1.0) * (0.72 + 0.12 * sin(ghost_t * 5.0 + float(get_instance_id() % 7)))
		(vis as ModelActor).set_fade(f)
	if not hunter and zone.dusk_at(position) < 0:
		ghost_out += delta
		if ghost_out > (3.0 if zone.dusk_r <= 0.0 else 6.0):
			# 안개 밖에서는 오래 버티지 못하고 흩어진다 (보상 없음). 안개가 걷히면 3초 뒤 흩어진다
			dead = true
			_clear_tele()
			zone.monsters.erase(self)
			main.add_floater(position + Vector3(0, 1.6, 0), "흩어짐", Color(0.75, 0.65, 1.0), false)
			queue_free()
			return true
	else:
		ghost_out = 0.0
	return false

func display_name() -> String:
	if stalker:
		return "그림자 추적자"
	if lurker and state == "lurk":
		return "숨은 " + String(t["name"])
	if mega:
		return "성난 " + String(t["name"])
	return ("정예 " if elite else "") + String(t["name"])

func _clear_tele() -> void:
	if tele and is_instance_valid(tele):
		tele.queue_free()
	tele = null

func _move(dir: Vector3, speed: float, delta: float) -> void:
	# 다른 몬스터와 겹치지 않게 살짝 밀어내기
	var push := Vector3.ZERO
	for o: Monster in zone.monsters:
		if o == self or o.dead:
			continue
		var d := position - o.position
		var dist := d.length()
		var min_d := radius + o.radius + 0.25
		if dist < min_d and dist > 0.001:
			push += d / dist * (min_d - dist) * 3.0
	var v := dir * speed * spd_mul * (FROST_SLOW if frost_t > 0.0 else 1.0) * zone.move_mult_at(position, dir) * (1.0 if type_id == "wraith" else zone.bog_mult(position, bog)) + push + zone.flow_push(position)
	position = zone.slide(position, v * delta, radius)
	position.y = 0.0

func _process(delta: float) -> void:
	if not Perf.on:
		_proc_body(delta)
		return
	var _t0 := Time.get_ticks_usec()
	_proc_body(delta)
	Perf.add("mon", Time.get_ticks_usec() - _t0)

func _proc_body(delta: float) -> void:
	if dead:
		dead_t += delta
		if knock.length() > 0.05:
			position = zone.slide(position, knock * delta, radius)
			knock = knock.lerp(Vector3.ZERO, minf(1.0, delta * 6.0))
		if dead_t > 1.3:
			queue_free()
		return
	if type_id == "wraith" and _ghost_tick(delta):
		return
	if type_id != "wraith":
		bog = zone.bog_step(position, bog, delta)   # 늪: 몬스터도 똑같이 빠진다 (떠다니는 혼령은 예외)
	show_hp_t -= delta
	if frost_t > 0.0:
		frost_t -= delta
		if frost_t <= 0.0 and vis is ModelActor:
			(vis as ModelActor).set_tint(frost_prev)
	cd -= delta
	laser_cd -= delta
	if boss_light:
		boss_light.global_position = global_position + Vector3(0, 4.0, 2.5)
	if knock.length() > 0.05:
		position = zone.slide(position, knock * delta, radius)
		knock = knock.lerp(Vector3.ZERO, minf(1.0, delta * 9.0))
	var pl: Player = main.player
	if stun > 0.0:
		stun -= delta
		vis.moving = false
		return
	var to_p := pl.position - position
	to_p.y = 0
	var dist := to_p.length()
	if pl.dead:
		state = "idle"
		_clear_tele()
	burst_t -= delta
	hunt_t -= delta
	if state == "lurk":
		vis.moving = false
		# 모퉁이를 돌아 사이에 벽이 없어지는 순간 덮친다 (바로 옆까지 오면 무조건)
		if not pl.dead and (dist < 1.7 or (dist < LURK_TRIGGER and zone.line_clear(position, pl.position, 0.2))):
			spring_at(pl)
		return
	if state == "stalk":
		if pl.dead or dist > 40.0:
			state = "idle"
			return
		if dist > 0.01:
			facing = to_p / dist
		if main.can_see(position, radius + 0.3):
			# 쳐다보면 멈춘다. 오래 쳐다보거나 너무 가까우면 정체를 드러낸다
			vis.moving = false
			stare_t += delta
			if stare_t > 2.6 or dist < 2.0:
				stalker = false
				state = "chase"
				hunt_t = 8.0
				main.add_floater(position + Vector3(0, 2.0, 0), "들켰다!", Color(0.8, 0.7, 1.0), false)
		else:
			stare_t = maxf(0.0, stare_t - delta)
			if dist <= float(t["range"]) * 0.9 and cd <= 0.0 and _clear_to(pl):
				_start_attack(pl)
			else:
				_move(facing, float(t["speed"]) * 1.1, delta)
				vis.moving = true
		rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.z), minf(1.0, delta * 12.0))
		return
	if state == "idle" and dist > 34.0:
		vis.moving = false   # 아주 멀리 있으면 돌아다니지 않고 쉰다 (넓은 미궁 렉 줄이기)
		return
	match state:
		"idle":
			# 덤불에 숨은 플레이어는 새로 알아차리지 못한다 (같은 덤불 안이거나 바로 옆이면 들킨다)
			if bush_hide:
				# 덤불 매복: 돌아다니지 않고 숨어 있다가, 들어서는 순간 덮친다
				vis.moving = false
				if not pl.dead and (dist < Zone.BUSH_SPOT or (zone.bush_at(position) >= 0 and zone.bush_at(pl.position) == zone.bush_at(position))):
					bush_hide = false
					state = "chase"
					hunt_t = 6.0
					main.add_floater(position + Vector3(0, 2.0, 0), "매복!", Color(1.0, 0.6, 0.5), false)
			elif not pl.dead and dist < float(t["aggro"]) * (1.0 - 0.01 * Game.perk_val("stealth") - (0.2 if Game.ins_on("hush") else 0.0)) and not (zone.bush_hides(pl.position, position) and Time.get_ticks_msec() > main.bush_reveal_ms):   # 고요한 발걸음 · 덤불 속에서 공격하면 3초 동안 들킨다
				state = "chase"
				_notice_sound()
			else:
				wander_wait -= delta
				var tw := wander_to - position
				tw.y = 0
				if tw.length() > 0.3:
					facing = tw.normalized()
					_move(facing, float(t["speed"]) * 0.4, delta)
					vis.moving = true
				else:
					vis.moving = false
					if wander_wait <= 0.0:
						wander_wait = randf_range(1.5, 4.0)
						var cand := home + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
						if zone.can_stand(cand, radius):
							wander_to = cand
		"chase":
			if not is_boss and hunt_t <= 0.0 and (dist > float(t["aggro"]) * 2.3 or position.distance_to(home) > 26.0):
				state = "idle"
				wander_to = home
			elif bool(t.get("ranged", false)):
				# 원거리: 거리를 두고, 사이에 벽이 없을 때 쏜다. 붙으면 물러난다
				if dist > 0.01:
					facing = to_p / dist
				var clear := zone.line_clear(position, pl.position, 0.15)
				if dist < 3.6:
					_move(-facing, float(t["speed"]) * 1.15, delta)
					vis.moving = true
				elif dist <= float(t["range"]) and clear:
					vis.moving = false
					if cd <= 0.0:
						_start_attack(pl)
				else:
					_move(facing, float(t["speed"]), delta)
					vis.moving = true
			elif heavy and laser_cd <= 0.0 and dist > 2.2 and dist <= LASER_LEN and zone.line_clear(position, pl.position, 0.1):
				# 강철 거미: 멀리서 멈춰 서서 레이저를 조준한다
				facing = to_p / dist
				_start_attack(pl)
			else:
				if dist > 0.01:
					facing = to_p / dist
				var rng := float(t["range"])
				# 사이에 벽·지형지물이 있으면 때리지 않고 돌아서 온다 (벽 너머로 맞던 문제)
				var clear := _clear_to(pl)
				if not clear:
					_move_around(pl, float(t["speed"]) * (1.9 if burst_t > 0.0 else 1.0), delta)
				elif dist <= rng * 0.9 and cd <= 0.0:
					_start_attack(pl)
				elif dist > rng * 0.7:
					_move(facing, float(t["speed"]) * (1.9 if burst_t > 0.0 else 1.0), delta)
					vis.moving = true
				else:
					vis.moving = false
		"windup":
			vis.moving = false
			state_t += delta
			if tele:
				var m: StandardMaterial3D = tele.material_override
				m.albedo_color.a = 0.12 + 0.34 * clampf(state_t / cur_windup, 0.0, 1.0)
			if state_t >= cur_windup:
				_resolve_attack(pl)
		"recover":
			state_t += delta
			if state_t > 0.4:
				state = "chase"
	rotation.y = lerp_angle(rotation.y, atan2(facing.x, facing.z), minf(1.0, delta * 12.0))

## 나와 플레이어 사이에 벽·지형지물이 없는가 (몸 두께를 조금 줘서 모서리 너머로 맞지 않게)
func _clear_to(pl: Player) -> bool:
	return zone.line_clear(position, pl.position, 0.12)

## 벽에 막히면 길을 찾아 돌아서 온다 (0.5초마다 다시 찾는다)
var _path: Array = []
var _path_t := 0.0
func _move_around(pl: Player, speed: float, delta: float) -> void:
	_path_t -= delta
	if _path_t <= 0.0 or _path.is_empty():
		_path_t = randf_range(0.5, 0.8)   # 마리마다 어긋나게 (한 프레임에 몰리지 않게)
		_path = zone.find_path(position, pl.position, radius)
		if _path.is_empty():
			_path_t = 1.5   # 길이 없으면 자주 찾지 않는다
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

func _start_attack(pl: Player) -> void:
	state = "windup"
	state_t = 0.0
	cur_windup = float(t["windup"])
	if quick_first:
		quick_first = false
		cur_windup *= 0.55   # 덮치는 첫 공격: 예고가 짧다 (그래도 완벽한 방어는 된다)
	attack_kind = "swing"
	if is_boss:
		if not summoned and hp < max_hp * 0.5:
			summoned = true
			Game.message.emit("무덤지기가 해골 병사를 불러냅니다!", Color(1.0, 0.6, 0.5))
			for i in 3:
				var sp := position + Vector3(cos(i * 2.1) * 3.0, 0, sin(i * 2.1) * 3.0)
				if zone.can_stand(sp, 0.4):
					var sm: Monster = main.spawn_monster("skeleton", 2, sp, false)
					if sm:
						sm.no_soul = true   # 불려 나온 몬스터는 영혼을 주지 않는다
		if randf() < 0.42:
			attack_kind = "slam"
			cur_windup = 1.15
			slam_pos = pl.position
	if heavy and laser_cd <= 0.0 and pl.position.distance_to(position) > 2.2:
		attack_kind = "laser"
		cur_windup = LASER_WINDUP
		laser_cd = LASER_CD
	_clear_tele()
	if attack_kind == "laser":
		# 조준선은 예고가 시작될 때 정해진다 → 옆으로 비키면 피한다. 벽에 막힌다
		shot_dir = pl.position - position
		shot_dir.y = 0
		shot_dir = shot_dir.normalized() if shot_dir.length() > 0.01 else facing
		laser_len = 1.0
		while laser_len < LASER_LEN and zone.can_stand(position + shot_dir * (laser_len + 0.5), 0.05):
			laser_len += 0.5
		tele = Art.box(Vector3(0.22, 0.02, laser_len), Color(1.0, 0.12, 0.08, 0.3))
		tele.position = position + shot_dir * (laser_len * 0.5) + Vector3(0, 0.09, 0)
		tele.rotation.y = atan2(shot_dir.x, shot_dir.z)
		main.sfx.play("charge", -4.0)
	elif bool(t.get("ranged", false)):
		# 쏘는 방향은 예고가 시작될 때 정해진다 → 옆으로 비키면 피할 수 있다
		attack_kind = "shot"
		shot_dir = (pl.position - position)
		shot_dir.y = 0
		shot_dir = shot_dir.normalized() if shot_dir.length() > 0.01 else facing
		tele = Art.box(Vector3(0.14, 0.02, float(t["range"]) + 1.5), Color(1.0, 0.2, 0.12, 0.3))
		tele.position = position + shot_dir * ((float(t["range"]) + 1.5) * 0.5) + Vector3(0, 0.07, 0)
		tele.rotation.y = atan2(shot_dir.x, shot_dir.z)
	elif attack_kind == "slam":
		tele = Art.fan(2.7, 360.0, Color(1.0, 0.15, 0.1, 0.12))
		tele.position = slam_pos + Vector3(0, 0.06, 0)
	else:
		tele = Art.fan(float(t["range"]) + 0.5, float(t["angle"]), Color(1.0, 0.15, 0.1, 0.12))
		tele.position = position + Vector3(0, 0.06, 0)
		tele.rotation.y = atan2(facing.x, facing.z)
	zone.add_child(tele)
	vis.play_attack(cur_windup)

func _resolve_attack(pl: Player) -> void:
	_clear_tele()
	state = "recover"
	state_t = 0.0
	cd = float(t["cd"])
	if pl.dead:
		return
	if attack_kind == "laser":
		main.fx_laser(position + Vector3(0, 1.0, 0), shot_dir, laser_len)
		main.add_shake(0.3)
		main.sfx.play("laser", -1.0)
		var rel := pl.position - position
		rel.y = 0
		var along := rel.dot(shot_dir)
		var side := (rel - shot_dir * along).length()
		if along > -0.2 and along <= laser_len + 0.3 and side <= 0.3 + 0.35:
			pl.take_damage(atk * LASER_MULT, self, false)
		return
	if attack_kind == "shot":
		main.spawn_arrow(position + shot_dir * 0.6, shot_dir, atk, self)
		main.sfx.play("arrow", -2.0)
		return
	if attack_kind == "slam":
		main.fx_ring(slam_pos, 2.7, Color(1.0, 0.5, 0.3, 0.6), 0.3)
		main.add_shake(0.35)
		main.sfx.play("slam")
		if pl.position.distance_to(slam_pos) < 2.7 + 0.3 and zone.line_clear(slam_pos, pl.position, 0.05):
			pl.take_damage(atk * 1.4, self, false)
		return
	var to_p := pl.position - position
	to_p.y = 0
	var dist := to_p.length()
	if dist <= float(t["range"]) + 0.5 + 0.3 and _clear_to(pl):
		var ang := rad_to_deg(facing.angle_to(to_p.normalized())) if dist > 0.01 else 0.0
		if ang <= float(t["angle"]) * 0.5 + 8.0:
			pl.take_damage(atk * (TAIL_MULT if heavy else 1.0) * atk_mult, self, true)
	if is_boss:
		main.add_shake(0.2)

func take_damage(dmg: float, crit: bool, from_dir: Vector3, stun_t: float, knock_power: float) -> void:
	if dead:
		return
	if Game.debug_onehit:   # 디버그 한 방
		dmg = maxf(dmg, hp + 1.0)
	hp -= dmg
	show_hp_t = 5.0
	vis.flash()
	vis.hit_react(1.0 if (crit or knock_power >= 5.0) else 0.7)
	main.add_floater(position + Vector3(randf_range(-0.35, 0.35), 1.3 * vis.base_s, 0), (str(int(dmg)) + "!") if crit else str(int(dmg)), Color(1.0, 0.8, 0.25) if crit else Color(1, 1, 1), crit)
	if heavy:
		pass   # 강철 거미: 밀리지도 멈칫하지도 않는다
	elif not is_boss:
		knock += from_dir * knock_power
		stun = maxf(stun, 0.13)
		if stun_t > 0.0:
			stun = maxf(stun, stun_t)
			if state == "windup":
				_clear_tele()
				state = "chase"
				cd = 0.5
	elif stun_t >= 1.0:
		stun = 0.6
		if state == "windup":
			_clear_tele()
			state = "chase"
			cd = 0.8
	if state == "idle" or state == "lurk" or state == "stalk":
		state = "chase"
		stalker = false
		hunt_t = 8.0
	if hp <= 0.0:
		dead = true
		_clear_tele()
		knock = from_dir * maxf(6.0, knock_power * 1.6) if not (is_boss or heavy) else Vector3.ZERO
		vis.die()
		zone.monsters.erase(self)
		main.on_monster_dead(self)


## 나를 알아챈 순간 내는 소리 (혼령은 울음, 나머지는 으르렁 — 몸집에 따라 높낮이가 다르다)
const GROWL_PITCH := {"rat": 1.7, "thief": 1.25, "skeleton": 1.0, "archer": 1.1, "spider": 0.7, "boss": 0.6}
func _notice_sound() -> void:
	if not visible:
		return
	if type_id == "wraith":
		main.sfx.play("wraith", -10.0, 1.25)
	else:
		main.sfx.play("growl", -7.0, float(GROWL_PITCH.get(type_id, 1.0)))
