extends Node
## 게임 진행 총괄: 화면(저해상도 3D → 도트 느낌으로 확대), 지역 전환, 전투 판정, 전리품, 카메라.

const SHRINK := 2          # 3D 화면을 1/2 해상도로 그려 도트 느낌을 낸다
const CAM_DIST := 30.0

var svc: SubViewportContainer
var sv: SubViewport
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var zone: Zone
var player: Player
var hud: Hud
var drops: Array = []
var floaters: Array = []   # {pos, text, color, t, big}
var fxs: Array = []        # {node, t, dur, grow}
var respawns: Array = []   # {t, type, level, pos}
var shake := 0.0
var auto_hunt := false
var test_auto := false
var cam_target := Vector3.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_view()
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	Game.level_up.connect(_on_level_up)
	if Game.has_character:
		start_game()
	else:
		hud.show_create()
	if OS.get_cmdline_user_args().has("--autotest"):
		_autotest()

func _build_view() -> void:
	svc = SubViewportContainer.new()
	svc.stretch = true
	svc.stretch_shrink = SHRINK
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(svc)
	sv = SubViewport.new()
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.handle_input_locally = false
	sv.msaa_3d = Viewport.MSAA_DISABLED
	svc.add_child(sv)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 10.0
	cam.near = 1.0
	cam.far = 90.0
	cam.rotation_degrees = Vector3(-46, 0, 0)
	sv.add_child(cam)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var we := WorldEnvironment.new()
	we.environment = env
	sv.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = false
	sv.add_child(sun)

func start_game() -> void:
	if player == null:
		player = Player.new()
		sv.add_child(player)
		player.setup(self)
	else:
		player.rebuild_visual()
	goto_zone("village")

func _apply_env(c: Dictionary) -> void:
	env.background_color = c["bg"]
	env.ambient_light_color = c["ambient"]
	env.ambient_light_energy = float(c["ambient_energy"])
	sun.light_color = c["sun"]
	sun.light_energy = float(c["sun_energy"])
	env.fog_enabled = float(c.get("fog_density", 0.0)) > 0.0
	if env.fog_enabled:
		env.fog_light_color = c["fog"]
		env.fog_density = float(c["fog_density"])

func goto_zone(id: String, fl := 0) -> void:
	if zone:
		zone.queue_free()
	drops.clear()
	floaters.clear()
	fxs.clear()
	respawns.clear()
	match id:
		"field": zone = FieldZone.new()
		"dungeon": zone = DungeonZone.new()
		_: zone = VillageZone.new()
	zone.main = self
	zone.floor_no = fl
	sv.add_child(zone)
	zone.build()
	player.zone = zone
	player.position = zone.spawn
	player.reset_state()
	player.refresh_light()
	cam_target = player.position
	_apply_env(zone.env_cfg)
	auto_hunt = auto_hunt and zone.allow_auto
	if id == "dungeon":
		Game.p["best_floor"] = maxi(int(Game.p.get("best_floor", 0)), fl)
	hud.on_zone(zone)
	Game.save()

func spawn_monster(tid: String, lv: int, pos: Vector3, do_respawn: bool) -> Monster:
	var m := Monster.new()
	zone.add_child(m)
	m.setup(self, zone, tid, lv, pos, do_respawn)
	zone.monsters.append(m)
	return m

func nearest_monster(pos: Vector3, max_d: float) -> Monster:
	var best: Monster = null
	var bd := max_d
	for m: Monster in zone.monsters:
		var d := m.position.distance_to(pos) - m.radius
		if d < bd:
			bd = d
			best = m
	return best

func deal(m: Monster, mult: float, dir: Vector3, stun_t: float, knock: float) -> void:
	var r := Game.roll(Game.atk() * player.atk_mult(), mult, m.def)
	m.take_damage(float(r["dmg"]), bool(r["crit"]), dir, stun_t, knock)

func hit_cone(origin: Vector3, dir: Vector3, rng: float, angle_deg: float, mult: float, stun_t: float, knock: float) -> int:
	var n := 0
	for m: Monster in zone.monsters.duplicate():
		var d := m.position - origin
		d.y = 0
		var dist := d.length()
		if dist > rng + m.radius:
			continue
		var ok := dist < 0.5
		if not ok:
			var extra := rad_to_deg(atan2(m.radius, dist))
			ok = rad_to_deg(dir.angle_to(d / dist)) <= angle_deg * 0.5 + extra
		if ok:
			deal(m, mult, dir, stun_t, knock)
			n += 1
	return n

func hit_circle(center: Vector3, radius: float, mult: float, stun_t: float, knock: float) -> int:
	var n := 0
	for m: Monster in zone.monsters.duplicate():
		var d := m.position - center
		d.y = 0
		if d.length() <= radius + m.radius:
			deal(m, mult, d.normalized() if d.length() > 0.01 else Vector3(0, 0, 1), stun_t, knock)
			n += 1
	return n

func spawn_drop(kind: String, pos: Vector3, amount := 0, item := {}) -> void:
	var p := pos + Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.9, 0.9))
	if not zone.can_stand(p, 0.3):
		p = pos
	var d := Drop.new()
	zone.add_child(d)
	d.setup(kind, p, amount, item)
	drops.append(d)

func on_monster_dead(m: Monster) -> void:
	var tt: Dictionary = m.t
	Game.add_exp(roundf(float(tt["exp"]) * (1.0 + 0.2 * float(m.level - 1))))
	var g: Array = tt["gold"]
	var ilvl := maxi(m.level, zone.floor_no)
	if m.is_boss:
		spawn_drop("gold", m.position, randi_range(int(g[0]), int(g[1])))
		spawn_drop("item", m.position, 0, ItemDB.make("sword_steel", 1, ilvl + 1, Game.next_uid()))
		for i in 3:
			spawn_drop("item", m.position, 0, ItemDB.random_drop(ilvl + 1, 0.6, Game.next_uid()))
		for i in 2:
			spawn_drop("potion", m.position, 1)
		add_shake(0.5)
		Game.message.emit("무덤지기를 쓰러뜨렸습니다! 귀환의 빛이 열립니다.", Color(1.0, 0.85, 0.4))
		Game.message.emit("더 깊은 층은 아직 준비 중입니다.", Color(0.75, 0.8, 0.9))
		if zone is DungeonZone:
			(zone as DungeonZone).on_boss_dead()
		Game.save()
		return
	if randf() < 0.75:
		spawn_drop("gold", m.position, randi_range(int(g[0]), int(g[1])) + zone.floor_no)
	var item_chance := 0.13 + (0.06 if zone.is_dark else 0.0)
	if randf() < item_chance:
		spawn_drop("item", m.position, 0, ItemDB.random_drop(ilvl, 0.22 if zone.is_dark else 0.12, Game.next_uid()))
	if randf() < 0.07:
		spawn_drop("potion", m.position, 1)
	if m.respawn:
		respawns.append({"t": 14.0, "type": m.type_id, "level": m.level, "pos": m.home})

func open_rift(pos: Vector3) -> void:
	fx_ring(pos, 4.0, Color(0.75, 0.45, 1.0, 0.7), 0.5)
	add_shake(0.3)
	Game.message.emit("균열에서 보물이 쏟아집니다!", Color(0.82, 0.62, 1.0))
	spawn_drop("gold", pos, randi_range(30, 60) + zone.floor_no * 10)
	for i in randi_range(3, 5):
		spawn_drop("item", pos, 0, ItemDB.random_drop(zone.floor_no + 1, 0.5, Game.next_uid()))
	spawn_drop("potion", pos, 1)

func on_player_dead() -> void:
	Game.message.emit("랜턴 불빛이 꺼져 갑니다…", Color(1.0, 0.5, 0.45))
	get_tree().create_timer(2.4, false).timeout.connect(_revive)

func _revive() -> void:
	Game.p["hp"] = Game.max_hp()
	goto_zone("village")
	Game.changed.emit()
	Game.message.emit("등불 신전에서 다시 눈을 떴습니다. (사망 페널티는 아직 적용 전)", Color(0.75, 0.85, 1.0))

func _on_level_up(_lv: int) -> void:
	if player:
		player.refresh_light()
		fx_ring(player.position, 3.0, Color(0.55, 0.85, 1.0, 0.7), 0.5)

func use_return_scroll() -> void:
	if int(Game.p["scrolls"]) <= 0:
		Game.message.emit("귀환 주문서가 없습니다.", Color(1, 0.6, 0.5))
		return
	Game.p["scrolls"] = int(Game.p["scrolls"]) - 1
	goto_zone("village")
	Game.message.emit("귀환 주문서를 사용했습니다.", Color(0.75, 0.85, 1.0))

func fx_slash(pos: Vector3, dir: Vector3, radius: float, angle: float, c: Color) -> void:
	var n := Art.fan(radius, angle, c)
	n.position = pos + Vector3(0, 0.1, 0)
	n.rotation.y = atan2(dir.x, dir.z)
	zone.add_child(n)
	fxs.append({"node": n, "t": 0.0, "dur": 0.18, "grow": false, "a": c.a})

func fx_ring(pos: Vector3, radius: float, c: Color, dur: float) -> void:
	var n := Art.fan(radius, 360.0, c)
	n.position = pos + Vector3(0, 0.1, 0)
	zone.add_child(n)
	fxs.append({"node": n, "t": 0.0, "dur": dur, "grow": true, "a": c.a})

func add_floater(pos: Vector3, text: String, c: Color, big: bool) -> void:
	floaters.append({"pos": pos, "text": text, "color": c, "t": 0.0, "big": big})

func add_shake(v: float) -> void:
	shake = maxf(shake, v)

func world_to_screen(p: Vector3) -> Vector2:
	return cam.unproject_position(p) * float(SHRINK)

func nearest_interact() -> Dictionary:
	if zone == null or player == null or player.dead:
		return {}
	var best := {}
	var bd := 999.0
	for it: Dictionary in zone.interactables:
		var d := player.position.distance_to(it["pos"])
		if d <= float(it["radius"]) and d < bd:
			bd = d
			best = it
	return best

func _process(delta: float) -> void:
	if player == null or zone == null:
		return
	_update_intent()
	# 카메라
	cam_target = cam_target.lerp(player.position, minf(1.0, delta * 8.0))
	var off := Vector3.ZERO
	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 1.4)
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.5
	cam.position = cam_target + Vector3(0, 0.8, 0) + cam.basis.z * CAM_DIST + cam.basis * off
	# 효과
	for f: Dictionary in fxs.duplicate():
		var node: MeshInstance3D = f["node"]
		if not is_instance_valid(node):
			fxs.erase(f)
			continue
		f["t"] = float(f["t"]) + delta
		var k := clampf(float(f["t"]) / float(f["dur"]), 0.0, 1.0)
		var m: StandardMaterial3D = node.material_override
		m.albedo_color.a = float(f["a"]) * (1.0 - k)
		if bool(f["grow"]):
			var s := lerpf(0.35, 1.0, k)
			node.scale = Vector3(s, 1, s)
		if k >= 1.0:
			fxs.erase(f)
			node.queue_free()
	for f: Dictionary in floaters.duplicate():
		f["t"] = float(f["t"]) + delta
		if float(f["t"]) > 0.9:
			floaters.erase(f)
	# 줍기
	if not player.dead:
		for d: Drop in drops.duplicate():
			if not is_instance_valid(d):
				drops.erase(d)
				continue
			if d.position.distance_to(player.position) < 1.5:
				_pickup(d)
	# 재등장 (들판)
	for r: Dictionary in respawns.duplicate():
		r["t"] = float(r["t"]) - delta
		if float(r["t"]) <= 0.0 and (r["pos"] as Vector3).distance_to(player.position) > 9.0:
			respawns.erase(r)
			spawn_monster(r["type"], int(r["level"]), r["pos"], true)

func _pickup(d: Drop) -> void:
	match d.kind:
		"gold":
			Game.add_gold(d.amount)
			add_floater(d.position + Vector3(0, 0.8, 0), "+%d 골드" % d.amount, Color(1.0, 0.85, 0.35), false)
		"potion":
			Game.p["potions"] = int(Game.p["potions"]) + 1
			Game.changed.emit()
			add_floater(d.position + Vector3(0, 0.8, 0), "생명 물약", Color(1.0, 0.5, 0.5), false)
		"item":
			var it: Dictionary = d.item
			var eq: Dictionary = Game.p["equip"]
			if not eq.has(it["slot"]):
				eq[it["slot"]] = it
				Game.changed.emit()
				Game.message.emit("%s 획득 · 바로 장착했습니다." % ItemDB.title(it), ItemDB.color(it))
			elif Game.add_item(it):
				Game.message.emit("%s 획득" % ItemDB.title(it), ItemDB.color(it))
			else:
				return
	drops.erase(d)
	d.queue_free()

func _update_intent() -> void:
	var it: Dictionary = player.intent
	if hud.has_modal():
		it["move"] = Vector2.ZERO
		it["attack"] = false
		it["block"] = false
		return
	var mv: Vector2 = hud.touch_move
	var attack: bool = hud.attack_held or Input.is_physical_key_pressed(KEY_J)
	var block: bool = hud.block_held or Input.is_physical_key_pressed(KEY_K) or Input.is_physical_key_pressed(KEY_SPACE) or (hud.pc_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	if mv.length() < 0.1:
		var kx := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		var kz := float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
		mv = Vector2(kx, kz)
		if mv.length() > 1.0:
			mv = mv.normalized()
	if mv.length() < 0.1 and not attack and not block and ((auto_hunt and zone.allow_auto) or test_auto) and not player.dead:
		var m := nearest_monster(player.position, 28.0)
		if m:
			var d := m.position - player.position
			d.y = 0
			var dist := d.length() - m.radius
			if dist > 1.5:
				var dn := d.normalized()
				mv = Vector2(dn.x, dn.z)
			else:
				attack = true
				for i in 4:
					if player.skill_cd[i] <= 0.0 and (i != 1 or dist > 0.8):
						it["skill"] = i
						break
				if player.orbs >= 3.0:
					it["awaken"] = true
		if float(Game.p["hp"]) < Game.max_hp() * 0.4:
			it["potion"] = true
	it["move"] = mv
	it["attack"] = attack
	it["block"] = block

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or player == null or hud.has_modal():
		return
	match k.physical_keycode:
		KEY_1: player.intent["skill"] = 0
		KEY_2: player.intent["skill"] = 1
		KEY_3: player.intent["skill"] = 2
		KEY_4: player.intent["skill"] = 3
		KEY_Q: player.intent["awaken"] = true
		KEY_R: player.intent["potion"] = true
		KEY_E: hud.do_interact()
		KEY_B, KEY_I: hud.show_inventory()
		KEY_T:
			if zone.allow_auto:
				hud._toggle_auto()
		KEY_F1: hud.show_guide = not hud.show_guide

# ───────── 자동 점검(개발용): 화면을 찍어 확인한다 ─────────
func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.substr(8)
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/" + shot_name + ".png")
	print("shot ", shot_name)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout

func _autotest() -> void:
	await _wait(0.5)
	if not Game.has_character:
		await _shot("00_create")
		hud.close_modal()
		Game.new_character("모험가", 0, 0)
		start_game()
	await _wait(1.0)
	await _shot("01_village")
	player.position = Vector3(20.5, 0, 10.5)
	await _wait(0.8)
	await _shot("02_village_gate")
	hud.show_inventory()
	await _wait(0.3)
	await _shot("03_bag")
	hud.close_modal()
	zone._talk_priest()
	await _wait(0.3)
	await _shot("04_dialog")
	hud.close_modal()
	goto_zone("field")
	auto_hunt = true
	await _wait(7.0)
	await _shot("05_field")
	auto_hunt = false
	goto_zone("dungeon", 1)
	test_auto = true
	await _wait(1.0)
	await _shot("06_dungeon_start")
	await _wait(7.0)
	await _shot("07_dungeon_fight")
	player.orbs = 3.0
	await _wait(2.5)
	await _shot("08_awaken")
	goto_zone("dungeon", 5)
	Game.p["hp"] = Game.max_hp()
	await _wait(5.0)
	await _shot("09_boss")
	await _wait(6.0)
	await _shot("10_boss2")
	test_auto = false
	hud.show_shop()
	await _wait(0.3)
	await _shot("11_shop")
	print("AUTOTEST DONE lv=", Game.level(), " gold=", Game.p["gold"], " bag=", (Game.p["bag"] as Array).size())
	get_tree().quit()
