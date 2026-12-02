class_name Arrow
extends Node3D
## 날아가는 화살·독침. 벽에 막히고, 방패로 막을 수 있다. 몬스터가 쏜 것은 플레이어만, 함정이 쏜 것은 몬스터도 맞는다.

var main: Node
var zone: Zone
var dir := Vector3(0, 0, 1)
var speed := 13.0
var dmg := 10.0
var shooter: Monster = null
var from_trap := false
var life := 2.2

func setup(m: Node, z: Zone, pos: Vector3, d: Vector3, damage: float, who: Monster, trap := false) -> void:
	main = m
	zone = z
	dir = d.normalized()
	dmg = damage
	shooter = who
	from_trap = trap
	position = Vector3(pos.x, 0, pos.z)
	var c := Color(0.75, 0.95, 0.6) if trap else Color(1.0, 0.82, 0.55)
	var shaft := Art.box(Vector3(0.07, 0.07, 0.85), c, 1.4)
	shaft.position.y = 1.0
	add_child(shaft)
	var tip := Art.box(Vector3(0.14, 0.14, 0.2), Color(1.0, 0.95, 0.85), 2.4)
	tip.position = Vector3(0, 1.0, 0.5)
	add_child(tip)
	var sh := Art.fan(0.16, 360.0, Color(0, 0, 0, 0.3))
	sh.position.y = 0.03
	add_child(sh)
	rotation.y = atan2(dir.x, dir.z)

func _process(delta: float) -> void:
	if not Perf.on:
		_proc_body(delta)
		return
	var _t0 := Time.get_ticks_usec()
	_proc_body(delta)
	Perf.add("arrow", Time.get_ticks_usec() - _t0)

func _proc_body(delta: float) -> void:
	life -= delta
	position += dir * speed * delta
	if life <= 0.0 or zone.is_blocked(int(floor(position.x)), int(floor(position.z))):
		main.fx_sparks(position + Vector3(0, 1.0, 0), -dir, 4, Color(1.0, 0.9, 0.7), 3.0)
		queue_free()
		return
	var pl: Player = main.player
	if not pl.dead and Vector2(pl.position.x - position.x, pl.position.z - position.z).length() < 0.6:
		var who: Monster = shooter if is_instance_valid(shooter) and not shooter.dead else null
		if who != null:
			pl.take_damage(dmg, who, true)
		else:
			pl.take_damage(dmg * main.trap_mult() * (0.7 if Game.ins_on("sense") else 1.0) * (0.7 if Game.ins_on("calm") else 1.0), null, false)   # 직감·침착 각인
		queue_free()
		return
	if from_trap:
		for m: Monster in zone.monsters:
			if Vector2(m.position.x - position.x, m.position.z - position.z).length() < m.radius + 0.3:
				m.take_damage(dmg * 1.5, false, dir, 0.2, 3.0)
				queue_free()
				return
