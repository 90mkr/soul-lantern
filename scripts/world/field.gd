class_name FieldZone
extends Zone
## 필드 「안개 낀 묘지 들판」 — 가벼운 사냥·자동사냥이 가능한 곳

func build() -> void:
	zone_id = "field"
	title = "안개 낀 묘지 들판"
	allow_auto = true
	init_grid(60, 50, false)
	spawn = Vector3(30.5, 0, 5.5)
	env_cfg = {
		"bg": Color(0.55, 0.78, 0.5), "ambient": Color(0.95, 0.98, 1.0), "ambient_energy": 0.34,
		"sun": Color(0.98, 0.97, 0.92), "sun_energy": 0.4, "fog": Color(0.86, 0.92, 0.95), "fog_density": 0.0025, "shadow": true,
	}
	ground(Color(0.55, 0.78, 0.4))
	patch(28.5, 0, 32.5, 30, Color(0.78, 0.6, 0.4), "dirt")
	patch(14, 26, 46, 29.5, Color(0.78, 0.6, 0.4), "dirt")
	block_rect(0, 0, 60, 1)
	block_rect(0, 49, 60, 50)
	block_rect(0, 0, 1, 50)
	block_rect(59, 0, 60, 50)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	# 외곽 나무
	for i in 70:
		var side := i % 4
		var t := rng.randf_range(2.0, 58.0)
		var pos := Vector3(t, 0, 1.5)
		if side == 1: pos = Vector3(t, 0, 48.5)
		elif side == 2: pos = Vector3(1.5, 0, minf(t, 48.0))
		elif side == 3: pos = Vector3(58.5, 0, minf(t, 48.0))
		if absf(pos.x - 30.5) < 3.0 and side == 0:
			continue
		tree(pos, rng.randf_range(2.6, 4.0), rng.randf())
	# 묘비 무리
	for c in 9:
		var cx := rng.randi_range(6, 53)
		var cz := rng.randi_range(12, 44)
		for i in rng.randi_range(4, 8):
			var x := cx + rng.randi_range(-3, 3)
			var z := cz + rng.randi_range(-2, 2)
			if absf(x - 30.5) < 3.0 or is_blocked(x, z):
				continue
			seed(x * 131 + z)
			tombstone(Vector3(x + 0.5, 0, z + 0.5))
	for i in 16:
		var x := rng.randi_range(4, 55)
		var z := rng.randi_range(10, 46)
		if absf(x - 30.5) < 3.0 or is_blocked(x, z):
			continue
		if i % 3 == 0:
			dead_tree(Vector3(x + 0.5, 0, z + 0.5), rng.randf_range(2.2, 3.0))
		else:
			tree(Vector3(x + 0.5, 0, z + 0.5), rng.randf_range(2.4, 3.4), rng.randf())
	randomize()
	# 폐예배당
	if has_models():
		model("village/building_church_blue", Vector3(47.5, 0, 34), 4.6, 0.0, true)
	else:
		put(Art.box(Vector3(5.0, 3.2, 6.0), Color(0.76, 0.76, 0.8)), Vector3(47.5, 1.6, 34))
		put(Art.prism(Vector3(5.4, 2.0, 6.4), Color(0.36, 0.44, 0.6)), Vector3(47.5, 4.2, 34))
		put(Art.box(Vector3(1.0, 1.8, 0.1), Color(0.15, 0.16, 0.26)), Vector3(47.5, 0.9, 37.05))
	block_rect(45, 31, 50, 37)
	# 빛나는 버섯
	for i in 24:
		var mp := Vector3(rng.randf_range(3, 57), 0.1, rng.randf_range(8, 47))
		put(Art.box(Vector3(0.16, 0.2, 0.16), Color(0.5, 0.9, 0.95)), mp)
	# 들어온 문 (여기로는 못 나간다)
	add_label(Vector3(30.5, 2.4, 2.6), "들어온 길", Color(0.6, 0.65, 0.75))
	# 탈출구 2곳 (매번 다른 곳)
	var exits := [Vector3(6.5, 0, 44.5), Vector3(54.5, 0, 45.0), Vector3(4.5, 0, 22.0), Vector3(56.0, 0, 18.0), Vector3(30.5, 0, 47.0)]
	exits.shuffle()
	for k in 2:
		var ep: Vector3 = exits[k]
		if not can_stand(ep, 0.5):
			ep = nearest_open(ep, spawn)
		add_exit(ep)
	# 보물 상자 4~6개
	for k in randi_range(4, 6):
		var cp := random_open(12.0)
		add_chest(Vector3(floorf(cp.x) + 0.5, 0, floorf(cp.z) + 0.5), randf() < 0.2)
	_spawn_all()

func _go_village() -> void:
	main.goto_zone("village")

func _spawn_all() -> void:
	for i in 8:
		main.spawn_monster("rat", 1, random_open(9.0), true)
	for i in 3:
		main.spawn_monster("thief", 2, random_open(20.0), true)
	for i in 8:
		var mp2 := random_open(16.0)
		main.spawn_monster("skeleton", 1 if mp2.z < 30.0 else 2, mp2, true)
