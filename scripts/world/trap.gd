class_name Trap
extends Node3D
## 미궁 함정. 눈여겨보면 미리 알아챌 수 있고, 몬스터도 함께 당한다 (유인해서 써먹을 수 있다).
##  spike  가시 바닥: 주기적으로 솟는다. 솟기 직전에 끝이 살짝 올라온다
##  flame  화염 분출구: 한 방향으로 불길을 뿜었다 쉬었다 한다
##  dart   발판: 밟으면 잠시 뒤 통로 저편에서 독침이 날아온다
##  poison 독 웅덩이: 들어가 있으면 느려지고 조금씩 다친다
##  alarm  경보 문양: 밟으면 주변 몬스터가 몰려온다 (한 번)
##  barrel 폭발 통: 때리면 잠시 뒤 터진다. 몬스터 옆에서 터뜨리면 이득

var main: Node
var zone: Zone
var kind := "spike"
var dir := Vector3(0, 0, 1)
var t := 0.0
var phase := 0
var hit_done := false
var used := false
var tick := 0.0
var parts: Array = []
var fuse := -1.0
var base_dmg := 12.0

func setup(m: Node, z: Zone, k: String, pos: Vector3, d := Vector3(0, 0, 1)) -> void:
	main = m
	zone = z
	kind = k
	dir = d.normalized()
	position = Vector3(pos.x, 0, pos.z)
	base_dmg = (12.0 + 2.0 * float(zone.floor_no - (Game.depth() - 1))) * Game.depth_power()   # 깊은 층일수록 함정도 아프다
	t = randf() * 2.0
	match kind:
		"spike":
			var plate := Art.box(Vector3(0.96, 0.05, 0.96), Color(0.2, 0.2, 0.23))
			plate.position.y = 0.03
			add_child(plate)
			for ix in 3:
				for iz in 3:
					var sp := Art.cyl(0.07, 0.7, Color(0.78, 0.8, 0.86), 0.2, 0.0)
					sp.position = Vector3(-0.3 + ix * 0.3, -0.3, -0.3 + iz * 0.3)
					add_child(sp)
					parts.append(sp)
		"flame":
			var vent := Art.cyl(0.32, 0.16, Color(0.16, 0.14, 0.14))
			vent.position.y = 0.08
			add_child(vent)
			var glow := Art.cyl(0.2, 0.04, Color(1.0, 0.5, 0.15, 0.9), 2.5)
			glow.position.y = 0.17
			add_child(glow)
			parts.append(glow)
			var fl := Art.box(Vector3(0.7, 0.5, 3.4), Color(1.0, 0.55, 0.15, 0.55), 3.0)
			fl.position = Vector3(0, 0.6, 1.9)
			fl.visible = false
			add_child(fl)
			parts.append(fl)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.55, 0.2)
			l.light_energy = 0.0
			l.omni_range = 5.0
			l.position = Vector3(0, 1.0, 1.6)
			add_child(l)
			parts.append(l)
			rotation.y = atan2(dir.x, dir.z)
		"dart":
			var pl := Art.box(Vector3(0.9, 0.04, 0.9), Color(0.3, 0.29, 0.31))
			pl.position.y = 0.035
			add_child(pl)
			parts.append(pl)
			var mark := Art.box(Vector3(0.3, 0.045, 0.3), Color(0.5, 0.75, 0.4), 0.6)
			mark.position.y = 0.04
			add_child(mark)
		"poison":
			var pool := Art.fan(1.6, 360.0, Color(0.35, 0.8, 0.3, 0.42))
			pool.position.y = 0.05
			add_child(pool)
			var inner := Art.fan(0.9, 360.0, Color(0.5, 0.95, 0.35, 0.4))
			inner.position.y = 0.06
			add_child(inner)
			parts.append(inner)
		"gas":
			# 독가스 분출구: 쉬다가(4초) 쉿 소리와 함께 새어 나오고(1초) 넓게 뿜어진다(3.5초)
			var vent := Art.cyl(0.4, 0.12, Color(0.2, 0.24, 0.18))
			vent.position.y = 0.06
			add_child(vent)
			var holes := Art.cyl(0.26, 0.02, Color(0.45, 0.9, 0.3, 0.9), 1.6)
			holes.position.y = 0.13
			add_child(holes)
			parts.append(holes)
			var cloud := Art.fan(3.2, 360.0, Color(0.45, 0.85, 0.25, 0.32))
			cloud.position.y = 0.08
			cloud.visible = false
			add_child(cloud)
			parts.append(cloud)
			var puff := Art.cyl(2.6, 1.6, Color(0.5, 0.9, 0.3, 0.16), 0.6, 2.9)
			puff.position.y = 0.8
			puff.visible = false
			add_child(puff)
			parts.append(puff)
			t = randf() * 8.5
		"alarm":
			var ring := Art.arc(0.85, 0.12, 360.0, Color(1.0, 0.3, 0.25, 0.75))
			ring.position.y = 0.05
			add_child(ring)
			var core := Art.fan(0.3, 360.0, Color(1.0, 0.4, 0.3, 0.8))
			core.position.y = 0.055
			add_child(core)
			parts.append(core)
		"barrel":
			var node: Node3D = zone.model("dungeon/barrel_small", Vector3.ZERO, 0.6) if ResourceLoader.exists("res://assets/models/dungeon/barrel_small.glb") else null
			if node:
				node.get_parent().remove_child(node)
				add_child(node)
				node.position = Vector3.ZERO
			else:
				node = Art.cyl(0.36, 0.8, Color(0.5, 0.3, 0.2))
				node.position.y = 0.4
				add_child(node)
			parts.append(node)
			var band := Art.cyl(0.42, 0.1, Color(1.0, 0.3, 0.15), 1.6)
			band.position.y = 0.5
			add_child(band)
			parts.append(band)
			zone.set_block(int(floor(position.x)), int(floor(position.z)), true)

func _near(pos: Vector3, r: float) -> bool:
	return Vector2(pos.x - position.x, pos.z - position.z).length() <= r

func _hurt_player(dmg: float) -> void:
	var pl: Player = main.player
	if pl.dead:
		return
	var k := 1.0
	if Game.ins_on("sense"):
		k *= 0.7   # 직감 각인
	if Game.ins_on("calm") and kind in ["poison", "gas"]:
		k *= 0.7   # 침착 각인
	pl.take_damage(dmg * main.trap_mult() * k, null, false)

func _hurt_monsters(center: Vector3, r: float, dmg: float, push := 2.0) -> void:
	for m: Monster in zone.monsters.duplicate():
		var d := m.position - center
		d.y = 0
		if d.length() <= r + m.radius:
			m.take_damage(dmg, false, d.normalized() if d.length() > 0.01 else Vector3(0, 0, 1), 0.3, push)

func _process(delta: float) -> void:
	if not Perf.on:
		_proc_body(delta)
		return
	var _t0 := Time.get_ticks_usec()
	_proc_body(delta)
	Perf.add("trap", Time.get_ticks_usec() - _t0)

func _proc_body(delta: float) -> void:
	var pl: Player = main.player
	if pl == null:
		return
	# 멀리 있는 함정은 쉰다
	if absf(pl.position.x - position.x) > 26.0 or absf(pl.position.z - position.z) > 26.0:
		return
	t += delta
	match kind:
		"spike":
			# 0 내려감(2.4초) → 1 예고(0.7초) → 2 솟음(0.9초)
			var cyc := fmod(t, 4.0)
			var y := -0.3
			if cyc > 3.1:
				y = 0.35
				if phase != 2:
					phase = 2
					hit_done = false
					if visible:
						main.sfx.play("swing", -6.0)
				if not hit_done:
					hit_done = true
					if _near(pl.position, 0.75):
						_hurt_player(base_dmg)
					_hurt_monsters(position, 0.6, base_dmg * 1.5)
			elif cyc > 2.4:
				y = -0.16
				phase = 1
			else:
				phase = 0
			for sp: MeshInstance3D in parts:
				sp.position.y = lerpf(sp.position.y, y, minf(1.0, delta * 22.0))
		"flame":
			# 쉼(2.2초) → 예고(0.8초, 불씨가 커진다) → 분출(1.3초)
			var cyc2 := fmod(t, 4.3)
			var on := cyc2 > 3.0
			var warn := cyc2 > 2.2 and not on
			(parts[0] as MeshInstance3D).scale = Vector3.ONE * (1.9 if warn else (2.4 if on else 1.0))
			(parts[1] as MeshInstance3D).visible = on
			(parts[2] as OmniLight3D).light_energy = 2.6 if on else (0.7 if warn else 0.0)
			if on:
				if phase != 2 and visible:
					main.sfx.play("wave", -4.0)
				phase = 2
				(parts[1] as MeshInstance3D).scale = Vector3(1.0 + sin(t * 40.0) * 0.12, 1.0 + cos(t * 33.0) * 0.15, 1.0)
				tick -= delta
				if tick <= 0.0:
					tick = 0.35
					var side := Vector3(dir.z, 0, -dir.x)
					var rel := pl.position - position
					var along := rel.dot(dir)
					if along > 0.2 and along < 3.8 and absf(rel.dot(side)) < 0.65:
						_hurt_player(base_dmg * 0.6)
					for m: Monster in zone.monsters.duplicate():
						var r2 := m.position - position
						var al := r2.dot(dir)
						if al > 0.2 and al < 3.8 and absf(r2.dot(side)) < 0.65 + m.radius:
							m.take_damage(base_dmg, false, dir, 0.2, 2.0)
			else:
				phase = 0
				tick = 0.0
		"dart":
			if phase == 0 and _near(pl.position, 0.6):
				phase = 1
				tick = 0.55
				(parts[0] as MeshInstance3D).position.y = 0.012
				main.sfx.play("block", -4.0)
				main.add_floater(position + Vector3(0, 1.4, 0), "딸깍", Color(0.8, 1.0, 0.6), false)
			elif phase == 1:
				tick -= delta
				if tick <= 0.0:
					phase = 2
					tick = 5.0
					# 통로를 따라 가장 멀리 뚫린 쪽에서 세 발이 날아온다
					var from := position
					for i in range(1, 10):
						var c := position + dir * float(i)
						if zone.is_blocked(int(floor(c.x)), int(floor(c.z))):
							break
						from = c
					var back := (position - from)
					if back.length() < 1.0:
						back = -dir
					var side2 := Vector3(back.z, 0, -back.x).normalized()
					for k in 3:
						main.spawn_arrow(from + side2 * (float(k - 1) * 0.42), back, base_dmg * 0.8, null, true)
					main.sfx.play("swing_heavy", -3.0)
			elif phase == 2:
				tick -= delta
				if tick <= 0.0 and not _near(pl.position, 1.2):
					phase = 0
					(parts[0] as MeshInstance3D).position.y = 0.035
		"poison":
			(parts[0] as MeshInstance3D).scale = Vector3.ONE * (1.0 + sin(t * 2.4) * 0.12)
			tick -= delta
			if _near(pl.position, 1.5):
				if not Game.ins_on("wade"):
					pl.slow_t = 0.4   # 물살 각인이면 안 느려짐
				if tick <= 0.0:
					tick = 0.5
					_hurt_player(base_dmg * 0.3)
			elif tick <= 0.0:
				tick = 0.5
			if fmod(t, 0.5) < delta:
				for m: Monster in zone.monsters.duplicate():
					if _near(m.position, 1.5 + m.radius):
						m.take_damage(base_dmg * 0.4, false, Vector3.ZERO, 0.0, 0.0)
		"gas":
			var cyc3 := fmod(t, 8.5)
			var leak := cyc3 > 4.0 and cyc3 <= 5.0
			var burst := cyc3 > 5.0
			(parts[0] as MeshInstance3D).scale = Vector3.ONE * (1.6 if leak or burst else 1.0)
			var k := clampf((cyc3 - 5.0) / 0.5, 0.0, 1.0) if burst else (0.25 if leak else 0.0)
			(parts[1] as MeshInstance3D).visible = k > 0.0
			(parts[2] as MeshInstance3D).visible = k > 0.3
			(parts[1] as MeshInstance3D).scale = Vector3.ONE * maxf(0.2, k)
			(parts[2] as MeshInstance3D).scale = Vector3(k, 1.0 + sin(t * 3.0) * 0.08, k)
			if leak and phase != 1:
				phase = 1
				if visible:
					main.sfx.play("dash", -8.0)
					main.add_floater(position + Vector3(0, 1.3, 0), "쉬이익…", Color(0.6, 1.0, 0.45), false)
			elif not leak and not burst:
				phase = 0
			if burst:
				tick -= delta
				if tick <= 0.0:
					tick = 0.45
					var rr := 3.2 * k
					if _near(pl.position, rr):
						pl.slow_t = 0.6
						_hurt_player(base_dmg * 0.45)
					for m: Monster in zone.monsters.duplicate():
						if _near(m.position, rr + m.radius):
							m.take_damage(base_dmg * 0.4, false, Vector3.ZERO, 0.0, 0.0)
			else:
				tick = 0.0
		"alarm":
			(parts[0] as MeshInstance3D).scale = Vector3.ONE * (1.0 + sin(t * 5.0) * 0.2)
			if not used and _near(pl.position, 0.8):
				used = true
				main.alarm_at(position)
				for c2 in get_children():
					if c2 is MeshInstance3D:
						(c2 as MeshInstance3D).visible = false
		"barrel":
			if fuse >= 0.0:
				fuse -= delta
				(parts[1] as MeshInstance3D).scale = Vector3.ONE * (1.0 + absf(sin(t * 26.0)) * 0.5)
				if fuse <= 0.0:
					_explode()

## 폭발 통: 맞으면 불이 붙는다
func ignite() -> void:
	if kind == "barrel" and fuse < 0.0 and not used:
		fuse = 0.7
		main.sfx.play("block", -2.0)
		main.add_floater(position + Vector3(0, 1.5, 0), "치익…", Color(1.0, 0.6, 0.3), false)

func _explode() -> void:
	used = true
	fuse = -1.0
	zone.set_block(int(floor(position.x)), int(floor(position.z)), false)
	main.fx_ring(position, 2.8, Color(1.0, 0.55, 0.2, 0.75), 0.35)
	main.fx_sparks(position + Vector3(0, 0.6, 0), Vector3.ZERO, 22, Color(1.0, 0.7, 0.3), 9.0)
	main.add_shake(0.45)
	main.sfx.play("slam")
	if _near(main.player.position, 2.9):
		_hurt_player(base_dmg * 2.2)
	_hurt_monsters(position, 2.8, base_dmg * 5.0, 7.0)
	# 옆 통도 따라 터진다
	for o: Trap in zone.traps:
		if o != self and o.kind == "barrel" and _near(o.position, 3.2):
			o.ignite()
	zone.traps.erase(self)
	queue_free()
