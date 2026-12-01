class_name Humanoid
extends Node3D
## 상자로 만든 임시 캐릭터. 사람형(검사·해골·도둑·보스·NPC)과 쥐를 그린다.
## 모델은 +Z 방향을 바라본다.

var cfg: Dictionary = {}
var body: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var flame: MeshInstance3D
var parts: Array[MeshInstance3D] = []

var moving := false
var blocking := false
var dead := false
var walk_t := 0.0
var attack_t := -1.0
var attack_dur := 0.3
var spin_t := -1.0
var flash_t := 0.0
var dead_t := 0.0
var _flash_mat: StandardMaterial3D
var base_s := 1.0
var punch := 0.0

func setup(c: Dictionary) -> void:
	cfg = c
	body = Node3D.new()
	add_child(body)
	if String(c.get("kind", "human")) == "rat":
		_build_rat()
	else:
		_build_human()
	var s := float(c.get("scale", 1.0))
	base_s = s
	scale = Vector3(s, s, s)
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(1, 1, 1, 0.85)
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func _add(parent: Node3D, mi: MeshInstance3D, pos: Vector3) -> MeshInstance3D:
	mi.position = pos
	parent.add_child(mi)
	parts.append(mi)
	return mi

func _pivot(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	body.add_child(n)
	return n

func _build_human() -> void:
	var skin: Color = cfg.get("skin", Color(0.86, 0.68, 0.55))
	var cloth: Color = cfg.get("body", Color(0.3, 0.32, 0.36))
	var legs: Color = cfg.get("legs", Color(0.2, 0.2, 0.23))
	var boots: Color = cfg.get("boots", Color(0.33, 0.22, 0.15))
	var hunch := float(cfg.get("hunch", 0.0))
	# 다리
	leg_l = _pivot(Vector3(-0.14, 0.5, 0))
	leg_r = _pivot(Vector3(0.14, 0.5, 0))
	for lg: Node3D in [leg_l, leg_r]:
		_add(lg, Art.box(Vector3(0.2, 0.3, 0.22), legs), Vector3(0, -0.15, 0))
		_add(lg, Art.box(Vector3(0.22, 0.22, 0.26), boots), Vector3(0, -0.39, 0.01))
	# 몸통
	var torso := _pivot(Vector3(0, 0.5, 0))
	torso.rotation.x = hunch
	_add(torso, Art.box(Vector3(0.56, 0.52, 0.32), cloth), Vector3(0, 0.27, 0))
	if cfg.has("belt"):
		_add(torso, Art.box(Vector3(0.58, 0.08, 0.34), cfg["belt"]), Vector3(0, 0.06, 0))
	if cfg.has("robe"):
		_add(torso, Art.box(Vector3(0.62, 0.5, 0.4), cfg["robe"]), Vector3(0, -0.22, 0))
	# 머리
	var head := Node3D.new()
	head.position = Vector3(0, 0.54, 0.02)
	torso.add_child(head)
	_add(head, Art.box(Vector3(0.42, 0.4, 0.4), skin), Vector3(0, 0.2, 0))
	if cfg.has("eyes"):
		for ex: float in [-0.1, 0.1]:
			_add(head, Art.box(Vector3(0.07, 0.07, 0.03), cfg["eyes"], float(cfg.get("eye_glow", 0.0))), Vector3(ex, 0.2, 0.2))
	if cfg.has("hair"):
		var hc: Color = cfg["hair"]
		_add(head, Art.box(Vector3(0.46, 0.16, 0.44), hc), Vector3(0, 0.36, -0.01))
		_add(head, Art.box(Vector3(0.46, 0.3, 0.12), hc), Vector3(0, 0.22, -0.17))
		if int(cfg.get("gender", 0)) == 1:
			_add(head, Art.box(Vector3(0.14, 0.4, 0.14), hc), Vector3(0, 0.02, -0.24))
	if cfg.has("hood"):
		var oc: Color = cfg["hood"]
		_add(head, Art.box(Vector3(0.5, 0.2, 0.5), oc), Vector3(0, 0.36, -0.02))
		_add(head, Art.box(Vector3(0.5, 0.44, 0.14), oc), Vector3(0, 0.2, -0.2))
		_add(head, Art.box(Vector3(0.08, 0.4, 0.44), oc), Vector3(-0.23, 0.2, 0))
		_add(head, Art.box(Vector3(0.08, 0.4, 0.44), oc), Vector3(0.23, 0.2, 0))
	if cfg.has("beard"):
		_add(head, Art.box(Vector3(0.3, 0.26, 0.1), cfg["beard"]), Vector3(0, -0.02, 0.2))
	if cfg.has("helm"):
		_add(head, Art.box(Vector3(0.46, 0.2, 0.44), cfg["helm"]), Vector3(0, 0.34, 0))
	# 망토
	if cfg.has("cloak"):
		_add(torso, Art.box(Vector3(0.6, 0.78, 0.08), cfg["cloak"]), Vector3(0, 0.12, -0.21))
	# 팔
	arm_l = Node3D.new()
	arm_l.position = Vector3(-0.37, 0.47, 0)
	torso.add_child(arm_l)
	arm_r = Node3D.new()
	arm_r.position = Vector3(0.37, 0.47, 0)
	torso.add_child(arm_r)
	var sleeve: Color = cfg.get("sleeve", cloth)
	for am: Node3D in [arm_l, arm_r]:
		_add(am, Art.box(Vector3(0.16, 0.32, 0.18), sleeve), Vector3(0, -0.16, 0))
		_add(am, Art.box(Vector3(0.15, 0.16, 0.16), skin), Vector3(0, -0.4, 0))
	# 무기
	var weapon := String(cfg.get("weapon", ""))
	if weapon == "sword":
		_add(arm_r, Art.box(Vector3(0.07, 0.07, 0.78), cfg.get("blade", Color(0.78, 0.8, 0.84))), Vector3(0, -0.44, 0.44))
		_add(arm_r, Art.box(Vector3(0.26, 0.07, 0.07), Color(0.4, 0.33, 0.22)), Vector3(0, -0.44, 0.1))
	elif weapon == "shovel":
		_add(arm_r, Art.box(Vector3(0.07, 0.07, 1.5), Color(0.36, 0.26, 0.18)), Vector3(0, -0.44, 0.5))
		_add(arm_r, Art.box(Vector3(0.4, 0.06, 0.46), Color(0.42, 0.3, 0.24)), Vector3(0, -0.44, 1.4))
	elif weapon == "staff":
		_add(arm_r, Art.box(Vector3(0.07, 1.5, 0.07), Color(0.36, 0.26, 0.18)), Vector3(0, -0.1, 0.12))
		_add(arm_r, Art.box(Vector3(0.14, 0.18, 0.14), Color(0.5, 0.82, 1.0), 2.5), Vector3(0, 0.72, 0.12))
	elif weapon == "halberd":
		_add(arm_r, Art.box(Vector3(0.07, 2.0, 0.07), Color(0.3, 0.24, 0.18)), Vector3(0, 0.1, 0.12))
		_add(arm_r, Art.box(Vector3(0.06, 0.34, 0.3), Color(0.62, 0.64, 0.68)), Vector3(0, 0.95, 0.24))
	elif weapon == "hammer":
		_add(arm_r, Art.box(Vector3(0.06, 0.06, 0.5), Color(0.36, 0.26, 0.18)), Vector3(0, -0.44, 0.26))
		_add(arm_r, Art.box(Vector3(0.2, 0.2, 0.16), Color(0.45, 0.46, 0.5)), Vector3(0, -0.44, 0.52))
	if bool(cfg.get("shield", false)):
		var sh := Art.cyl(0.33, 0.07, Color(0.42, 0.28, 0.18))
		sh.rotation.x = PI * 0.5
		_add(arm_l, sh, Vector3(-0.02, -0.34, 0.14))
		var boss := Art.cyl(0.1, 0.1, Color(0.62, 0.64, 0.68))
		boss.rotation.x = PI * 0.5
		_add(arm_l, boss, Vector3(-0.02, -0.34, 0.17))
	# 랜턴
	var lantern := String(cfg.get("lantern", ""))
	if lantern != "":
		var lp := Vector3(0.3, 0.02, 0.16)
		_add(torso, Art.box(Vector3(0.16, 0.05, 0.16), Color(0.2, 0.2, 0.22)), lp + Vector3(0, 0.12, 0))
		_add(torso, Art.box(Vector3(0.16, 0.05, 0.16), Color(0.2, 0.2, 0.22)), lp + Vector3(0, -0.12, 0))
		if lantern == "lit":
			flame = _add(torso, Art.box(Vector3(0.12, 0.2, 0.12), Color(0.5, 0.82, 1.0), 3.0), lp)
		else:
			_add(torso, Art.box(Vector3(0.12, 0.2, 0.12), Color(0.12, 0.13, 0.15)), lp)
	# 보스 장식: 훔친 랜턴들
	if bool(cfg.get("stolen_lanterns", false)):
		for i in 6:
			var a := TAU * float(i) / 6.0
			_add(torso, Art.box(Vector3(0.1, 0.16, 0.1), Color(0.5, 0.82, 1.0), 2.5), Vector3(cos(a) * 0.42, -0.1 + 0.12 * float(i % 3), sin(a) * 0.3))

func _build_rat() -> void:
	var fur: Color = cfg.get("body", Color(0.34, 0.28, 0.24))
	_add(body, Art.box(Vector3(0.36, 0.3, 0.62), fur), Vector3(0, 0.2, 0))
	_add(body, Art.box(Vector3(0.26, 0.24, 0.28), fur.lightened(0.08)), Vector3(0, 0.24, 0.42))
	_add(body, Art.box(Vector3(0.1, 0.1, 0.12), Color(0.75, 0.5, 0.5)), Vector3(0, 0.2, 0.6))
	for ex: float in [-0.09, 0.09]:
		_add(body, Art.box(Vector3(0.06, 0.06, 0.03), Color(1.0, 0.25, 0.2), 3.0), Vector3(ex, 0.3, 0.57))
		_add(body, Art.box(Vector3(0.1, 0.12, 0.04), fur.darkened(0.2)), Vector3(ex * 1.4, 0.4, 0.36))
	_add(body, Art.box(Vector3(0.06, 0.06, 0.5), Color(0.7, 0.5, 0.5)), Vector3(0, 0.14, -0.52))

func play_attack(dur: float) -> void:
	attack_t = 0.0
	attack_dur = maxf(0.08, dur)

func play_combo(_step: int, t_hit: float, _chain: bool) -> void:
	play_attack(t_hit)

func play_spin() -> void:
	spin_t = 0.0

func hit_react(power: float) -> void:
	punch = maxf(punch, power)

func flash() -> void:
	flash_t = 0.12
	for mi in parts:
		mi.material_overlay = _flash_mat

func die() -> void:
	dead = true
	dead_t = 0.0

func revive() -> void:
	dead = false
	body.rotation = Vector3.ZERO
	body.position = Vector3.ZERO

func set_flame_scale(s: float) -> void:
	if flame:
		flame.scale = Vector3(s, s, s)

func _process(delta: float) -> void:
	if not Perf.on:
		_proc_body(delta)
		return
	var _t0 := Time.get_ticks_usec()
	_proc_body(delta)
	Perf.add("humanoid", Time.get_ticks_usec() - _t0)

func _proc_body(delta: float) -> void:
	if flash_t > 0.0:
		flash_t -= delta
		if flash_t <= 0.0:
			for mi in parts:
				mi.material_overlay = null
	if punch > 0.0:
		punch = maxf(0.0, punch - delta * 6.5)
		var pw := punch * punch
		scale = Vector3(base_s * (1.0 + 0.3 * pw), base_s * (1.0 - 0.22 * pw), base_s * (1.0 + 0.3 * pw))
	if dead:
		dead_t += delta
		body.rotation.x = lerpf(body.rotation.x, -PI * 0.5, minf(1.0, delta * 8.0))
		body.position.y = lerpf(body.position.y, 0.15, minf(1.0, delta * 8.0))
		return
	if moving:
		walk_t += delta * 11.0
	else:
		walk_t = lerpf(walk_t, roundf(walk_t / PI) * PI, minf(1.0, delta * 10.0))
	var sw := sin(walk_t) * (0.75 if moving else 0.0)
	body.position.y = absf(sin(walk_t)) * 0.05 if moving else sin(Time.get_ticks_msec() * 0.003) * 0.012
	if leg_l:
		leg_l.rotation.x = sw
		leg_r.rotation.x = -sw
	if spin_t >= 0.0:
		spin_t += delta / 0.35
		body.rotation.y = spin_t * TAU
		if spin_t >= 1.0:
			spin_t = -1.0
			body.rotation.y = 0.0
	if arm_r:
		var target_r := -sw * 0.6
		var target_l := sw * 0.6
		var yaw_r := 0.0
		if attack_t >= 0.0:
			attack_t += delta / attack_dur
			var k := clampf(attack_t, 0.0, 1.0)
			target_r = lerpf(-2.7, 0.3, k * k)
			yaw_r = lerpf(0.8, -0.8, k)
			if attack_t >= 1.25:
				attack_t = -1.0
			arm_r.rotation.x = target_r
		else:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, target_r - 0.15, minf(1.0, delta * 14.0))
		arm_r.rotation.y = lerpf(arm_r.rotation.y, yaw_r, minf(1.0, delta * 20.0))
		if blocking:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -1.35, minf(1.0, delta * 22.0))
			arm_l.rotation.y = lerpf(arm_l.rotation.y, 0.7, minf(1.0, delta * 22.0))
		else:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, target_l - 0.2, minf(1.0, delta * 14.0))
			arm_l.rotation.y = lerpf(arm_l.rotation.y, 0.0, minf(1.0, delta * 14.0))
	elif attack_t >= 0.0:
		# 쥐: 앞으로 튀어나오는 물기
		attack_t += delta / attack_dur
		body.position.z = sin(clampf(attack_t, 0.0, 1.0) * PI) * 0.35
		if attack_t >= 1.0:
			attack_t = -1.0
			body.position.z = 0.0
	if flame:
		var f := 1.0 + sin(Time.get_ticks_msec() * 0.012) * 0.08
		flame.scale.y = flame.scale.x * f

## 시야에 서서히 드러나기 (모형 캐릭터만 실제로 흐려진다)
func set_fade(_a: float) -> void:
	pass
