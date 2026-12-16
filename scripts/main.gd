extends Node
## 게임 진행 총괄: 화면(저해상도 3D → 도트 느낌으로 확대), 지역 전환, 전투 판정, 전리품, 카메라.

const SHRINK := 1          # 원래 해상도로 선명하게 그린다 (2로 하면 절반 해상도 도트 느낌)
const CAM_DIST := 30.0
const CAM_YAW := 45.0      # 대각선에서 내려다보는 시점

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
var cam_kick := Vector3.ZERO
var sfx: Sfx
var music: Music
var sparks: Array = []     # {node, vel, t, dur, grav}
var hitstop_until := 0
var slowmo_until := 0
var hurt_flash := 0.0
# 마우스 조작(PC)
var move_path: Array = []
var auto_path: Array = []
var attack_target: Monster = null
var pending_interact: Dictionary = {}
var hover: Monster = null
var world_hold := false
var last_hold_ms := 0
var last_repath_ms := 0
var marker_pos := Vector3.ZERO
var marker_t := 9.0

func _ready() -> void:
	# (시험, 12-06) 검 전투 시험장: ?swordlab=1 · --swordlab — 본 게임 대신 시험장만 연다
	# (12-16) 새 게임 시험판 「이끼숲 섬」: ?tide=1 · --tidelab — 이슈 #40
	if TideGame.game_wanted():
		get_tree().root.add_child.call_deferred(TideGame.new())
		queue_free()
		return
	if TideLab.tide_wanted():
		get_tree().root.add_child.call_deferred(TideLab.new())
		queue_free()
		return
	if SwordLab.wanted():
		get_tree().root.add_child.call_deferred(SwordLab.new())
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_view()
	sfx = Sfx.new()
	add_child(sfx)
	music = Music.new()
	music.main = self
	add_child(music)
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	Game.level_up.connect(_on_level_up)
	Game.run_level_up.connect(_on_run_level_up)
	if Game.has_character:
		start_game()
	hud.show_title()
	if OS.get_cmdline_user_args().has("--autotest"):
		_autotest()
	elif OS.get_cmdline_user_args().has("--fogtest"):
		_fogtest()
	elif OS.get_cmdline_user_args().has("--updtest"):
		_updtest()
	elif OS.get_cmdline_user_args().has("--lanterntest"):
		_lanterntest()
	elif OS.get_cmdline_user_args().has("--lighttest"):
		_lighttest()
	elif OS.get_cmdline_user_args().has("--dusktest"):
		_dusktest()
	elif OS.get_cmdline_user_args().has("--potiontest"):
		_potiontest()
	elif OS.get_cmdline_user_args().has("--f1test"):
		_f1test()
	elif OS.get_cmdline_user_args().has("--discardtest"):
		_discardtest()
	elif OS.get_cmdline_user_args().has("--perftest"):
		_perftest()
	elif OS.get_cmdline_user_args().has("--casttest"):
		_casttest()
	elif OS.get_cmdline_user_args().has("--gatetest"):
		_gatetest()
	elif OS.get_cmdline_user_args().has("--depthtest"):
		_depthtest_alone()
	elif OS.get_cmdline_user_args().has("--timetest"):
		_timetest()
	elif OS.get_cmdline_user_args().has("--perktest"):
		_perktest()
	elif OS.get_cmdline_user_args().has("--droptest"):
		_droptest()
	elif OS.get_cmdline_user_args().has("--dbgtest"):
		_dbgtest()
	elif OS.get_cmdline_user_args().has("--geartest"):
		_geartest()
	elif OS.get_cmdline_user_args().has("--lantern2test"):
		_lantern2test()
	elif OS.get_cmdline_user_args().has("--lanternuitest"):
		_lanternuitest()
	elif OS.get_cmdline_user_args().has("--terraintest"):
		_terraintest()
	elif OS.get_cmdline_user_args().has("--soultest"):
		_soultest()
	elif OS.get_cmdline_user_args().has("--recipetest"):
		_recipetest()
	elif OS.get_cmdline_user_args().has("--invwtest"):
		_invwtest()
	elif OS.get_cmdline_user_args().has("--arkentest"):
		_arkentest()
	elif OS.get_cmdline_user_args().has("--stashtest"):
		_stashtest()
	elif OS.get_cmdline_user_args().has("--bagscrolltest"):
		_bagscrolltest()
	elif OS.get_cmdline_user_args().has("--bushtest"):
		_bushtest()
	elif OS.get_cmdline_user_args().has("--invbtest"):
		_invbtest()
	elif OS.get_cmdline_user_args().has("--frosttest"):
		_frosttest()
	elif OS.get_cmdline_user_args().has("--shopchesttest"):
		_shopchesttest()
	elif OS.get_cmdline_user_args().has("--bagcelltest"):
		_bagcelltest()
	elif OS.get_cmdline_user_args().has("--selltest"):
		_selltest()
	elif OS.get_cmdline_user_args().has("--dbg2test"):
		_dbg2test()
	elif OS.get_cmdline_user_args().has("--walltest"):
		_walltest()
	elif OS.get_cmdline_user_args().has("--swamptest"):
		_swamptest()
	elif OS.get_cmdline_user_args().has("--audiotest"):
		_audiotest()
	elif OS.get_cmdline_user_args().has("--introtest"):
		_introtest()
	elif OS.get_cmdline_user_args().has("--magetest"):
		_magetest()
	elif OS.get_cmdline_user_args().has("--wildstest"):
		_wildstest()
	elif OS.get_cmdline_user_args().has("--hideouttest"):
		_hideouttest()
	elif OS.get_cmdline_user_args().has("--gobtest"):
		_gobtest()

func _build_view() -> void:
	svc = SubViewportContainer.new()
	svc.stretch = true
	svc.stretch_shrink = SHRINK
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	_fit_view()
	get_viewport().size_changed.connect(_fit_view)
	sv = SubViewport.new()
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.handle_input_locally = false
	apply_quality()
	svc.add_child(sv)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 12.5
	cam.near = 1.0
	cam.far = 90.0
	cam.rotation_degrees = Vector3(-42, CAM_YAW, 0)
	sv.add_child(cam)
	# 디아블로식 어둠 판: 카메라 바로 앞에 화면을 덮는 판
	dark_quad = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(80, 80)
	dark_quad.mesh = qm
	dark_quad.position = Vector3(0, 0, -1.2)
	dark_mat = ShaderMaterial.new()
	dark_mat.shader = load("res://scripts/world/darkness.gdshader")
	dark_mat.render_priority = 100
	dark_quad.material_override = dark_mat
	dark_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dark_quad.extra_cull_margin = 16384.0
	dark_quad.visible = false
	cam.add_child(dark_quad)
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

## (12-05 팀장님 「흐려 보임」) 화면이 1280×720보다 크면 3D를 작게 그린 뒤 늘려서 흐렸다.
## 이제 실제 화면 점 수 그대로 그린다 (보통 최대 1.5배 · 높음 최대 2배까지).
var px_k := 1.0
func _fit_view() -> void:
	if svc == null:
		return
	var vr := get_viewport().get_visible_rect().size
	var win := Vector2(get_window().size)
	var k := win.x / maxf(1.0, vr.x)
	k = clampf(k, 1.0, 2.0 if bool(Game.settings.get("hq", false)) else 1.5)
	px_k = k
	svc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	svc.position = Vector2.ZERO
	svc.scale = Vector2.ONE / k
	svc.size = vr * k

## 그래픽 품질: 보통(가장자리 2배 다듬기) / 높음(4배). 4배는 컴퓨터·폰이 약하면 렉의 원인이 된다.
func apply_quality() -> void:
	_fit_view()
	if sv:
		sv.msaa_3d = Viewport.MSAA_4X if bool(Game.settings.get("hq", false)) else Viewport.MSAA_2X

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
	sun.shadow_enabled = bool(c.get("shadow", false))
	sun.rotation_degrees = c.get("sun_rot", Vector3(-55, -35, 0))
	ModelActor.sun_dir = -sun.global_basis.z
	ModelActor.blob_on = not sun.shadow_enabled
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = float(c.get("shadow_dist", 70.0))
	sun.shadow_opacity = float(c.get("shadow_opacity", 0.55))
	sun.shadow_blur = float(c.get("shadow_blur", 0.6))
	env.fog_enabled = float(c.get("fog_density", 0.0)) > 0.0
	if env.fog_enabled:
		env.fog_light_color = c["fog"]
		env.fog_density = float(c["fog_density"])

func goto_zone(id: String, fl := 0) -> void:
	Game.mods_off = id == "fork" or id == "special"   # 갈림길·특별한 방에는 미궁 특성이 적용되지 않는다
	lit_cells.clear()
	lit_torches.clear()
	in_dusk = false
	dusk_k = 0.0
	_dusk_reset()
	if zone:
		zone.queue_free()
	drops.clear()
	floaters.clear()
	fxs.clear()
	sparks.clear()
	_fx_pool_reset()
	move_path.clear()
	auto_path.clear()
	attack_target = null
	pending_interact = {}
	hover = null
	hitstop_until = 0
	slowmo_until = 0
	respawns.clear()
	chan_on = false
	creep_r = 0.0
	match id:
		"dungeon": zone = DungeonZone.new()
		"wilds": zone = WildsZone.new()
		"fork": zone = ForkZone.new()
		"special": zone = SpecialZone.new()
		"test": zone = TestZone.new()
		_: zone = HomeZone.new()
	zone.main = self
	zone.floor_no = fl
	sv.add_child(zone)
	zone.build()
	player.zone = zone
	player.position = zone.spawn
	player.reset_state()
	if zone is HomeZone:
		# (12-02 23:41 팀장님) 은신처에 오면 상처·상태이상이 모두 낫는다
		Game.p["hp"] = Game.max_hp()
		player.slow_t = 0.0
		player.hunt_t = 0.0
	player.refresh_light()
	cam_target = player.position + zone.cam_bias
	_apply_env(zone.env_cfg)
	auto_hunt = auto_hunt and zone.allow_auto
	if id == "dungeon" or id == "wilds":
		if id == "dungeon":
			Game.p["best_floor"] = maxi(int(Game.p.get("best_floor", 0)), Game.depth())   # 가장 깊이 내려간 층
		creep_el = 0.0
		creep_warned = false
		creep_span = maxf(120.0, float(Game.raid.get("oil", 0.0)) - CREEP_START)
		hunter_t = 8.0
		hunt_spawn_t = 30.0
	hud.on_zone(zone)
	_fx_warm()
	Game.save()

## (12-04 렉 줄이기) 웹판은 처음 보는 효과를 그릴 때 그릴 준비(셰이더)로 잠깐 끊긴다 →
## 방에 들어설 때 타격 효과(불꽃·번쩍임·고리)를 발밑 바닥 아래에서 아주 작게 한 번씩 미리 그려 둔다
func _fx_warm() -> void:
	if zone == null or player == null:
		return
	var p := player.position + Vector3(0, -0.6, 0)
	fx_impact(p, Color(1.0, 1.0, 1.0, 0.95), 0.05)
	fx_sparks(p, Vector3.ZERO, 2, Color(1.0, 0.95, 0.8), 0.0, 0.0, 0.2)
	fx_ring(p, 0.05, Color(0.5, 0.82, 1.0, 0.45), 0.2)

# ───────── 출격 (탈출형) ─────────
const RAID_INFO := {
	"dungeon": {"name": "어둠의 미궁", "oil": 840.0, "level": 2, "desc": "랜턴 기름 14분 · 2분 남으면 혼령이 달라붙는다\n정예가 섞여 나오고, 가끔 무덤지기가 산다\n내려가는 길로 더 깊은 층에 도전할 수 있다"},
	# (12-04 팀장님) 황야 시험판: 덕코프 + 알비온 미스트 참고. 구역 조각 4종을 2×2로 무작위 조립, 함정 없음, 고블린만
	"wilds": {"name": "황야", "oil": 840.0, "level": 2, "desc": "랜턴 기름 14분 · 2분 남으면 혼령이 달라붙는다\n넓은 들판에 고블린 무리가 야영한다 · 한 마리 한 마리가 강하다\n판마다 구역 배치가 바뀐다 · 탈출구 3곳 (시험판)"},
}
var dark_spawn_t := 0.0
var full_msg_ms := 0

# ───────── 시야 (덕코프식): 바라보는 쪽 부채꼴 + 몸 둘레만 보인다. 벽 뒤는 안 보인다. ─────────
const VIEW_RAYS := 120
# 디아블로식 시야: 내 둘레 둥근 빛 안만 보인다 (벽에 가린 곳은 안 보임). 횃불이 화면에 들어오면 횃불 둘레도 살짝 보인다.
const VIEW_HALF := 180.0    # (옛 부채꼴 반각) 이제 사방이 다 보인다
const VIEW_RANGE := 7.0     # 둥근 빛 반지름(m)
const VIEW_NEAR := 2.2      # 바로 옆은 벽과 상관없이 보인다
const TORCH_R := 4.6        # 횃불 빛이 닿는 반지름(m)
var view_on := false
var test_look := Vector3.ZERO   # 점검용: 바라보는 방향 고정
var view_ang := 0.0
var view_d := PackedFloat32Array()
var seen_t := 0.0

var _view_key := Vector4.INF
var dark_quad: MeshInstance3D
var dark_mat: ShaderMaterial
var test_no_dark := false   # 점검용 전경 화면: 어둠 판을 끈다
var _dark_r := 7.0

## 어둠 판 갱신: 내 빛 반지름(부드럽게 바뀜)·황혼의 안개 보랏빛·화면 안 횃불
func _dark_tick(delta: float) -> void:
	if dark_quad == null:
		return
	dark_quad.visible = view_on and player != null and not test_no_dark
	if not dark_quad.visible:
		return
	_dark_r = move_toward(_dark_r, light_radius(), delta * 10.0)
	dark_mat.set_shader_parameter("player_pos", player.position)
	dark_mat.set_shader_parameter("radius", _dark_r)
	var base := Color(0.008, 0.01, 0.02, 0.86)
	var dusk := Color(0.07, 0.03, 0.12, 0.93)
	dark_mat.set_shader_parameter("dark_col", base.lerp(dusk, dusk_k))
	var arr := PackedVector4Array()
	for tp: Vector3 in lit_torches:
		if arr.size() >= 24:
			break
		arr.append(Vector4(tp.x, tp.y, tp.z, TORCH_R))
	dark_mat.set_shader_parameter("torch_n", arr.size())
	if arr.size() > 0:
		arr.resize(24)
		dark_mat.set_shader_parameter("torches", arr)
# ───────── 황혼의 안개 (12-02 팀장님): 아무 데서나 갑자기 10초 동안 피어오르고, 안에 들어온 플레이어에게 센 혼령이 계속 나타난다 ─────────
const DUSK_VIEW := 3.6
const DUSK_R := 6.0             # 안개 반지름
const DUSK_LIFE := 10.0         # 안개가 피어 있는 시간
const DUSK_WARN := 1.5          # 피어오르기 전 바닥 징조
const DUSK_EVERY := Vector2(45.0, 75.0)   # 다음 안개까지
const DUSK_SPAWN := 0.7         # 안에 있는 동안 혼령이 나오는 간격 (팀장님 0.7초)
const DUSK_MAX := 6             # 한 번에 안개 혼령 최대 수
const DUSK_HP := 1.8            # 센 혼령: 생명 ×1.8
const DUSK_ATK := 1.3           #          공격 ×1.3
var in_dusk := false
var dusk_k := 0.0   # 화면 보랏빛 어둠 정도 (부드럽게 바뀐다)
var dusk_phase := ""            # "" 기다림 · "warn" 징조 · "on" 피어 있음
var dusk_t := 0.0
var dusk_next := 30.0
var dusk_spawn_t := 0.0
var dusk_at_pos := Vector3.ZERO
var dusk_node: Node3D = null
var dusk_mats: Array = []       # [재질, 처음 진하기]

func _dusk_reset() -> void:
	dusk_phase = ""
	dusk_t = 0.0
	dusk_next = randf_range(25.0, 45.0)
	if zone:
		zone.dusk_r = 0.0
	if is_instance_valid(dusk_node):
		dusk_node.queue_free()
	dusk_node = null
	dusk_mats.clear()

func _dusk_tick(delta: float) -> void:
	var on := Game.in_raid() and Game.has_mod("dusk") and zone.zone_id == "dungeon" and not zone.calm and not player.dead
	if not on:
		if dusk_phase != "" or zone.dusk_r > 0.0:
			_dusk_reset()
	else:
		match dusk_phase:
			"":
				dusk_next -= delta
				if dusk_next <= 0.0:
					_dusk_begin()
			"warn":
				dusk_t -= delta
				_dusk_fade(0.7 * (1.0 - dusk_t / DUSK_WARN) * (0.7 + 0.3 * sin(dusk_t * 14.0)))
				if dusk_t <= 0.0:
					dusk_phase = "on"
					dusk_t = DUSK_LIFE
					dusk_spawn_t = 0.2
					zone.dusk_c = dusk_at_pos
					zone.dusk_r = DUSK_R
					add_shake(0.2)
					sfx.play("omen", -2.0)
					Game.message.emit("황혼의 안개가 피어오릅니다! 안에 있으면 혼령이 끝없이 나타납니다.", Color(0.8, 0.65, 1.0))
			"on":
				dusk_t -= delta
				_dusk_fade(clampf((DUSK_LIFE - dusk_t) / 0.4, 0.35, 1.0) * clampf(dusk_t / 0.6, 0.0, 1.0))
				if zone.dusk_at(player.position) >= 0:
					dusk_spawn_t -= delta
					if dusk_spawn_t <= 0.0:
						dusk_spawn_t = DUSK_SPAWN
						_dusk_spawn()
				if dusk_t <= 0.0:
					zone.dusk_r = 0.0
					if is_instance_valid(dusk_node):
						dusk_node.queue_free()
					dusk_node = null
					dusk_mats.clear()
					dusk_phase = ""
					dusk_next = randf_range(DUSK_EVERY.x, DUSK_EVERY.y)
	var di := zone.dusk_at(player.position) if not player.dead else -1
	in_dusk = di >= 0
	dusk_k = move_toward(dusk_k, 1.0 if in_dusk else 0.0, delta * 2.5)

## 다음 안개 자리: 절반은 내 근처(내가 안에 들게), 절반은 미궁 아무 데나. 랜턴 2분 남은 뒤엔 내 근처에 안 생긴다.
func _dusk_begin() -> void:
	var pos := Vector3.INF
	if randf() < 0.5 and Game.time_stage() < 1:
		for tries in 30:
			var a := randf() * TAU
			var d := randf_range(0.0, 3.5)
			var sp := player.position + Vector3(sin(a) * d, 0, cos(a) * d)
			sp = Vector3(floorf(sp.x) + 0.5, 0, floorf(sp.z) + 0.5)
			if zone.can_stand(sp, 0.35):
				pos = sp
				break
	if pos == Vector3.INF:
		var avoid := Game.time_stage() >= 1
		for tries in 40:
			var sp := zone.random_open(0.0)
			if not avoid or sp.distance_to(player.position) > DUSK_R + 8.0:
				pos = sp
				break
	if pos == Vector3.INF:
		dusk_next = 10.0
		return
	dusk_at_pos = pos
	dusk_phase = "warn"
	dusk_t = DUSK_WARN
	_dusk_make_mist(pos)

## 둥근 보랏빛 안개 여러 겹 (가장자리가 흐려지는 동그라미)
func _dusk_make_mist(pos: Vector3) -> void:
	if is_instance_valid(dusk_node):
		dusk_node.queue_free()
	dusk_mats.clear()
	var root := Node3D.new()
	root.name = "DuskMist"
	root.position = pos
	zone.add_child(root)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.7, Color(1, 1, 1, 0.85))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var layers := [[0.12, 0.55], [0.55, 0.36], [1.1, 0.24], [1.8, 0.15]]
	for L: Array in layers:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(DUSK_R * 2.0 + 0.8, DUSK_R * 2.0 + 0.8)
		mi.mesh = pm
		mi.position = Vector3(0, float(L[0]), 0)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = tex
		m.albedo_color = Color(0.46, 0.38, 0.66, 0.0)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		dusk_mats.append([m, float(L[1])])
	var l := OmniLight3D.new()
	l.name = "DuskLight"
	l.light_color = Color(0.6, 0.45, 1.0)
	l.light_energy = 0.0
	l.omni_range = DUSK_R * 1.2
	l.position = Vector3(0, 2.0, 0)
	root.add_child(l)
	dusk_node = root

func _dusk_fade(f: float) -> void:
	for e: Array in dusk_mats:
		var m: StandardMaterial3D = e[0]
		m.albedo_color.a = float(e[1]) * f
	if is_instance_valid(dusk_node):
		var l := dusk_node.get_node_or_null("DuskLight") as OmniLight3D
		if l:
			l.light_energy = 0.7 * f
		dusk_node.rotation.y += 0.004

## 안개 안 플레이어 둘레에 센 황혼의 혼령 하나 (생명 ×1.8 · 공격 ×1.3, 한 번에 최대 6마리)
func _dusk_spawn() -> void:
	var cnt := 0
	for o: Monster in zone.monsters:
		if not o.dead and o.type_id == "wraith" and not o.hunter:
			cnt += 1
	if cnt >= DUSK_MAX:
		return
	for tries in 30:
		var a := randf() * TAU
		var d := randf_range(2.5, 5.0)
		var sp := player.position + Vector3(sin(a) * d, 0, cos(a) * d)
		sp = Vector3(floorf(sp.x) + 0.5, 0, floorf(sp.z) + 0.5)
		if zone.dusk_at(sp) < 0 or not zone.can_stand(sp, 0.35):
			continue
		var m := spawn_monster("wraith", floor_level(), sp, false)
		if m:
			m.make_wraith()
			m.max_hp = roundf(m.max_hp * DUSK_HP)
			m.hp = m.max_hp
			m.atk *= DUSK_ATK
		return

var _view_zone: Zone = null

## 지금 내 빛 반지름 (짙은 안개·밝은 눈·황혼의 안개 반영)
func light_radius() -> float:
	if in_dusk:
		return DUSK_VIEW   # 황혼의 안개 속: 바로 앞만 보인다
	return (VIEW_RANGE * (0.6 if Game.has_mod("fog") else 1.0) + Game.perk_val("eye") + Game.skill_val("light") + Game.ring_stat("light") + Game.core_light_at(Game.core_lv()))   # 랜턴 본체: 빛

# ───────── 횃불 빛: 화면에 들어온 횃불 둘레 칸은 살짝 보인다 (그 안의 몬스터·지형도) ─────────
var lit_cells: Dictionary = {}       # 지금 횃불 빛이 닿아 보이는 칸
var lit_torches: Array = []          # 지금 화면 안 횃불 위치 (어둠 그림용)
var _torch_cells: Dictionary = {}    # 횃불 번호 → 빛 닿는 칸 (한 번만 계산)
var _torch_zone: Zone = null
var _torch_t := 0.0

func _torch_tick(delta: float) -> void:
	_torch_t -= delta
	if _torch_t > 0.0 and _torch_zone == zone:
		return
	_torch_t = 0.2
	if _torch_zone != zone:
		_torch_zone = zone
		_torch_cells.clear()
	lit_cells.clear()
	lit_torches.clear()
	if in_dusk:
		return
	for ti in zone.torches.size():
		var tp: Vector3 = zone.torches[ti]
		if not cam.is_position_in_frustum(tp + Vector3(0, 0.5, 0)):
			continue
		lit_torches.append(tp)
		if not _torch_cells.has(ti):
			_torch_cells[ti] = _calc_torch_cells(tp)
		var cells: PackedInt32Array = _torch_cells[ti]
		for c in cells:
			lit_cells[c] = true
		zone.see_cells(cells)

func _calc_torch_cells(tp: Vector3) -> PackedInt32Array:
	var out := PackedInt32Array()
	var r := int(ceil(TORCH_R))
	var cx := int(floor(tp.x))
	var cz := int(floor(tp.z))
	for z in range(cz - r, cz + r + 1):
		for x in range(cx - r, cx + r + 1):
			if x < 0 or z < 0 or x >= zone.gw or z >= zone.gh:
				continue
			var c := Vector3(x + 0.5, 0, z + 0.5)
			if Vector2(c.x - tp.x, c.z - tp.z).length() > TORCH_R:
				continue
			if zone.is_blocked(x, z):
				# 벽은 빛 닿는 바닥 옆이면 함께 보인다
				out.append(z * zone.gw + x)
				continue
			if zone.line_clear(Vector3(tp.x, 0, tp.z), c, 0.02):
				out.append(z * zone.gw + x)
	return out

func _vision_tick(delta: float) -> void:
	view_on = Game.in_raid() and zone.zone_id != "village"
	if not view_on:
		for m0: Monster in zone.monsters:
			m0.visible = true
			if is_instance_valid(m0) and m0.vis is ModelActor:
				(m0.vis as ModelActor).set_active(true)
		_show_props(true)
		return
	# 보는 방향: PC는 마우스 쪽, 그 밖에는 캐릭터가 보는 쪽
	var want := atan2(player.facing.x, player.facing.z)
	if test_look != Vector3.ZERO:
		want = atan2(test_look.x, test_look.z)
	elif hud.pc_mode and not hud.has_modal() and not test_auto:
		var mg := mouse_ground() - player.position
		if Vector2(mg.x, mg.z).length() > 0.6:
			want = atan2(mg.x, mg.z)
	view_ang = lerp_angle(view_ang, want, minf(1.0, delta * 12.0))
	if view_d.size() != VIEW_RAYS:
		view_d.resize(VIEW_RAYS)
	var px := player.position.x
	var pz := player.position.z
	var half := deg_to_rad(VIEW_HALF)
	# 제자리에서 같은 쪽을 보고 있으면 시야 계산을 다시 하지 않는다 (렉 줄이기)
	_dusk_tick(delta)
	_torch_tick(delta)
	var vkey := Vector4(px, pz, view_ang, (Game.perk_val("eye") + Game.skill_val("light")) * 3.0 + Game.ring_stat("light") * 7.0 + float(Game.core_lv()) * 0.7 + (100.0 if Game.has_mod("fog") else 0.0) + (1000.0 if in_dusk else 0.0))
	var recompute := vkey.distance_to(_view_key) > 0.02 or _view_zone != zone
	_view_key = vkey
	_view_zone = zone
	var blk: PackedByteArray = zone.blocked
	var gw: int = zone.gw
	var gh: int = zone.gh
	var lim_far := light_radius()
	for i in (VIEW_RAYS if recompute else 0):
		var a := TAU * float(i) / float(VIEW_RAYS)
		var lim := lim_far
		var sx := sin(a)
		var sz := cos(a)
		var d := 0.3
		while d < lim:
			var bx := int(px + sx * d)
			var bz := int(pz + sz * d)
			if bx < 0 or bz < 0 or bx >= gw or bz >= gh or blk[bz * gw + bx] != 0:
				break
			d += 0.3
		view_d[i] = minf(lim, d + 0.45)   # 벽 면까지는 보이게 조금 더
	for m: Monster in zone.monsters:
		if not is_instance_valid(m):
			continue
		# 지형지물에 가리지 않고 보일 때만 바로 나타난다 (서서히 드러나는 효과 없음)
		m.visible = m.dead or (can_see(m.position, m.radius + 0.5) and not zone.bush_hides(m.position, player.position, 3.5 if Game.ins_on("darkeye") else Zone.BUSH_SPOT))   # 어둠눈 각인
		# 안 보이는 몬스터는 그림 그리기를 쉰다 (렉 줄이기)
		if m.vis is ModelActor:
			(m.vis as ModelActor).set_active(m.visible)
	# 탈출구·상자: 지금 시야에 들어와 있을 때만 보인다
	_show_props(false)
	# 지나간 곳 기록 (미니맵)
	seen_t -= delta
	if seen_t <= 0.0:
		seen_t = 0.25
		zone.reveal(view_d, player.position)

func _show_props(all: bool) -> void:
	for tr: Trap in zone.traps:
		if is_instance_valid(tr):
			# 함정 감각: 빛 밖(조금 더 먼 곳)의 함정도 어둠 너머로 희미하게 보인다
			tr.visible = all or can_see(tr.position, 0.9) or (Game.perk("trapwise") > 0 and tr.position.distance_to(player.position) < light_radius() + 5.0) or (Game.ins_on("sense") and tr.position.distance_to(player.position) < light_radius() + 2.0)
	for ab: Dictionary in zone.ambushes:
		var aon := all or can_see(ab["pos"], 0.9)
		for an in ab["nodes"]:
			if an is Node3D and is_instance_valid(an):
				(an as Node3D).visible = aon and not bool(ab["done"])
	for it: Dictionary in zone.interactables:
		if not it.has("nodes"):
			continue
		var on := all or can_see(it["pos"], 0.9)
		# 덤불에 숨은 상자: 그 덤불에 들어가거나 바로 옆(2m)에 와야 보인다
		if on and not all and it.has("bush") and zone.bush_at(player.position) != int(it["bush"]) and (it["pos"] as Vector3).distance_to(player.position) > Zone.BUSH_SPOT:
			on = false
		it["in_view"] = on
		for n in it["nodes"]:
			if n is Node3D and is_instance_valid(n) and (n as Node3D).visible != on:
				(n as Node3D).visible = on

# ───────── 시간이 걸리는 동작 (상자 열기): 움직이거나 맞으면 끊긴다 ─────────
var chan_on := false
var chan_t := 0.0
var chan_dur := 1.0
var chan_text := ""
var chan_fn := Callable()
var chan_pos := Vector3.ZERO
var chan_hp := 0.0

func start_channel(dur: float, text: String, fn: Callable) -> void:
	if chan_on:
		return
	chan_on = true
	chan_t = 0.0
	chan_dur = dur
	chan_text = text
	chan_fn = fn
	chan_pos = player.position
	chan_hp = float(Game.p["hp"])
	move_path.clear()
	attack_target = null

func _chan_tick(delta: float) -> void:
	if not chan_on:
		return
	if player.dead or hud.has_modal() or player.position.distance_to(chan_pos) > 0.35 or float(Game.p["hp"]) < chan_hp - 0.5:
		chan_on = false
		if not player.dead:
			Game.message.emit("상자 열기가 끊겼습니다.", Color(1, 0.6, 0.5))
		return
	chan_t += delta
	if chan_t >= chan_dur:
		chan_on = false
		if chan_fn.is_valid():
			chan_fn.call()

func can_see(pos: Vector3, pad := 0.5) -> bool:
	if not view_on or view_d.size() != VIEW_RAYS:
		return true
	if not lit_cells.is_empty() and lit_cells.has(int(floor(pos.z)) * zone.gw + int(floor(pos.x))):
		return true   # 횃불 빛이 닿는 곳
	if Vector2(pos.x - player.position.x, pos.z - player.position.z).length() < VIEW_NEAR * 0.6:
		return true
	var dx := pos.x - player.position.x
	var dz := pos.z - player.position.z
	var dist := sqrt(dx * dx + dz * dz)
	var idx := int(round(fposmod(atan2(dx, dz), TAU) / TAU * VIEW_RAYS)) % VIEW_RAYS
	return dist <= maxf(view_d[idx], maxf(view_d[(idx + 1) % VIEW_RAYS], view_d[(idx + VIEW_RAYS - 1) % VIEW_RAYS])) + pad

func ask_raid(map_id: String) -> void:
	hud.show_pick(map_id)

func start_raid(map_id: String) -> void:
	var info: Dictionary = RAID_INFO[map_id]
	player.rebuild_visual()
	last_fight_ms = 0
	Game.start_raid(map_id, float(info["oil"]))
	dark_spawn_t = 0.0
	swamp_told = false
	goto_zone(map_id, floor_level())
	Game.message.emit("출격! 랜턴 기름이 다 타기 전에 탈출구를 찾으세요.", Color(1.0, 0.86, 0.5))
	if Game.depth() > 1:
		_light_land()   # (12-03) 6층부터 시작: 빛과 함께 내려앉는다
	elif _intro_on():
		_raid_intro()
	else:
		_announce_mods(true)

# ───────── 미궁 첫 입장 연출 (12-02 팀장님): 검은 화면에서 밝아지며 웅장한 소리 → 다 밝아진 뒤 안내 창 ─────────
const INTRO_BLACK := 0.3        # 검은 화면으로 머무는 시간(초)
const INTRO_FADE := 1.5         # 밝아지는 데 걸리는 시간(초). 안내 창은 INTRO_BLACK + INTRO_FADE = 1.8초 뒤
const INTRO_MUSIC_HOLD := 2.5   # 소리가 울린 뒤 배경 음악이 쉬는 시간(초)
var intro_layer: CanvasLayer

## 자동 점검(--○○test)에서는 연출을 건너뛴다 (--introtest 만 예외)
func _intro_on() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.ends_with("test") and a != "--introtest":
			return false
	return true

func _raid_intro() -> void:
	if is_instance_valid(intro_layer):
		intro_layer.queue_free()
	intro_layer = CanvasLayer.new()
	intro_layer.layer = 60
	intro_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var cr := ColorRect.new()
	cr.color = Color(0, 0, 0, 1)
	cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_STOP
	intro_layer.add_child(cr)
	add_child(intro_layer)
	get_tree().paused = true      # 연출 동안 기름이 줄거나 몬스터가 움직이지 않게
	music.hold(INTRO_BLACK + INTRO_MUSIC_HOLD)
	var tw := intro_layer.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(INTRO_BLACK)
	tw.tween_callback(func() -> void: sfx.play("enter", 2.0))
	tw.tween_property(cr, "color:a", 0.0, INTRO_FADE)
	tw.tween_callback(func() -> void:
		if is_instance_valid(intro_layer):
			intro_layer.queue_free()
		get_tree().paused = false
		_announce_mods(true))

## 이번 미궁 특성 알리기
## first = 미궁에 막 들어섰을 때: 특성이 없어도 랜턴 안내는 꼭 보여 준다 (12-02 팀장님)
func _announce_mods(first := false) -> void:
	var mods: Array = Game.raid.get("mods", [])
	if mods.is_empty() and not first:
		return
	var lines: Array[String] = []
	if first:
		lines.append("랜턴 기름이 %d분 남으면 혼령이 하나둘 달라붙습니다.\n   한 번에 최대 %d마리 · 잡아도 다시 나옵니다 · 기름이 줄수록 더 자주 나옵니다\n" % [int(float(Game.TIME_STAGES[0]["at"]) / 60.0), Game.HUNTER_MAX])
		lines.append("이번 층의 미궁 특성" if not mods.is_empty() else "이번 층에는 미궁 특성이 없습니다. (특성은 층마다 바뀝니다)")
	for id: String in mods:
		var md: Dictionary = Game.MODS[id]
		lines.append("%s %s\n   %s" % ["▼" if bool(md["bad"]) else "▲", String(md["name"]), String(md["desc"])])
	var rk: float = Game.reward_mult()
	var tail := ""
	if rk > 1.001:
		tail = "\n\n험한 안개 속인 만큼 보상이 조금 붙습니다.\n골드 · 경험치 +%d%%" % int(roundf((rk - 1.0) * 100.0))
	elif rk < 0.999:
		tail = "\n\n편한 미궁이라 보상이 조금 줄어듭니다 (%d%%)." % int(roundf((rk - 1.0) * 100.0))
	if not (first and _intro_on()):      # 첫 입장은 입장 소리가 대신한다
		sfx.play("omen", -5.0)
	hud.show_dialog("미궁에 들어서며" if first else "%d층 미궁의 특성" % Game.depth(), "\n".join(lines) + tail, [["출발", Callable()]])

# ───────── 층 이동: 내려가는 길 → 갈림길(미궁 / ?) → 다음 층 ─────────
## 지금 층의 몬스터·아이템 기준 레벨 (1층 = 맵 기본 레벨, 한 층 내려갈 때마다 +1)
func floor_level() -> int:
	var info: Dictionary = RAID_INFO.get(String(Game.raid.get("map", "dungeon")), RAID_INFO["dungeon"])
	return int(info["level"]) + Game.depth() - 1

func ask_descend() -> void:
	if not Game.in_raid() or player.dead:
		return
	if Game.depth() == Game.GATE_FLOOR:
		# (12-03 팀장님) 5층 끝은 갈림길이 아니라 무덤지기의 관문
		hud.show_dialog("무덤지기의 관문", "5층의 끝, 무덤지기의 관문으로 갑니다. 이 층으로는 돌아올 수 없습니다.\n\n· 관문 안에는 성난 무덤지기가 기다립니다.\n· 문 앞 방에는 탈출구가 있어, 싸우지 않고 나갈 수도 있습니다.\n· 무덤지기를 쓰러뜨리면 빛의 길이 열려 6층으로 갑니다.\n· 한 번 넘으면 다음 출격부터 6층에서 바로 시작할 수 있습니다.", [["관문으로 간다", go_gate], ["아직 둘러본다", Callable()]])
		return
	var nd: int = Game.depth() + 1
	hud.show_dialog("내려가는 길", "%d층으로 내려갑니다. 이 층으로는 돌아올 수 없습니다.\n\n· 몬스터가 %s배 버겁고, 좋은 물건이 나올 확률은 %d배가 됩니다.\n· 탈출하면 메인 경험치를 +%d 더 받습니다.\n· 랜턴 기름을 %d분 채워 줍니다.\n· 가방 · 미궁 레벨 · 고른 능력 · 남은 기름은 그대로 이어집니다.\n· 미궁 특성은 층마다 새로 정해집니다.\n\n내려가면 갈림길이 나옵니다. 두 길 중 하나를 고르세요. 이름이 보이는 길도, 「?」로 가려진 길도 있습니다." % [nd, nd, nd, int(Game.DEPTH_EXP * float(nd)), int(Game.DEPTH_OIL / 60.0)], [["내려간다", descend], ["아직 둘러본다", Callable()]])

## (12-03) 5층 끝 → 무덤지기의 관문 (층은 그대로 5층)
func go_gate() -> void:
	if not Game.in_raid() or player.dead:
		return
	Game.raid["special"] = "gate"
	sfx.play("stairs")
	goto_zone("special", floor_level())
	hud.logs.clear()
	Game.message.emit("무덤지기의 관문 · 문 앞에서 숨을 고르세요. 이곳에서는 기름이 줄지 않습니다.", Color(1.0, 0.8, 0.6))

func ask_gate_enter() -> void:
	hud.show_dialog("관문 열기", "문을 열고 들어가면 무덤지기를 쓰러뜨리거나 쓰러질 때까지 나올 수 없습니다.\n쓰러지면 들고 온 것을 모두 잃습니다.", [["들어간다", _gate_enter], ["아직", Callable()]])

func _gate_enter() -> void:
	if not (zone is SpecialZone):
		return
	sfx.play("boss_roar", -2.0, 0.78)
	add_shake(0.4)
	(zone as SpecialZone).enter_gate()
	Game.message.emit("등 뒤에서 문이 닫혔다…", Color(1.0, 0.6, 0.5))

# ───────── 빛의 길 (12-03 팀장님: 「빛이 내려오고, 들어가면 사람이 빨려 올라가듯 다음 층으로」) ─────────
## 하늘에서 내려오는 빛기둥: 바깥 기둥 + 밝은 속기둥 + 바닥 빛 원 + 위쪽 빛 원판 + 떠오르는 빛 알갱이
func light_pillar(pos: Vector3, z: Node3D) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	z.add_child(root)
	var outer := Art.cyl(1.35, 16.0, Color(1.0, 0.94, 0.72, 0.3), 3.2, 1.9)
	outer.position.y = 8.0
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(outer)
	var inner := Art.cyl(0.6, 16.0, Color(1.0, 0.98, 0.9, 0.6), 6.0, 0.85)
	inner.position.y = 8.0
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(inner)
	var disk := Art.cyl(1.8, 0.04, Color(1.0, 0.92, 0.6, 0.7), 4.0)
	disk.position.y = 0.03
	root.add_child(disk)
	var top := Art.cyl(2.4, 0.2, Color(1.0, 0.96, 0.8, 0.6), 5.0)
	top.position.y = 15.5
	root.add_child(top)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.92, 0.7)
	l.light_energy = 4.5
	l.omni_range = 8.0
	l.position.y = 1.6
	root.add_child(l)
	# 빛 고리: 위에서 아래로 천천히 내려오는 고리 셋 (빨아들이는 느낌)
	for k in 3:
		var ring := Art.cyl(1.5, 0.05, Color(1.0, 0.95, 0.75, 0.55), 4.0, 1.5)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		var rt := ring.create_tween().set_loops()
		rt.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		rt.tween_interval(float(k) * 0.7)
		rt.tween_property(ring, "position:y", 0.2, 2.1).from(9.0)
		rt.tween_interval(0.0)
	# 빛 알갱이: 바닥에서 위로 끝없이 올라간다
	for i in 10:
		var mote := Art.box(Vector3(0.08, 0.08, 0.08), Color(1.0, 0.95, 0.75), 4.0)
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mote)
		var a := randf() * TAU
		var r := randf_range(0.2, 1.1)
		mote.position = Vector3(cos(a) * r, 0.0, sin(a) * r)
		var tw := mote.create_tween().set_loops()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_interval(randf() * 1.5)
		tw.tween_property(mote, "position:y", 6.0, randf_range(1.6, 2.6)).from(0.0)
	# 은은한 숨쉬기
	var bt := inner.create_tween().set_loops()
	bt.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	bt.tween_property(inner, "scale", Vector3(1.25, 1.0, 1.25), 0.9).set_trans(Tween.TRANS_SINE)
	bt.tween_property(inner, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_SINE)
	return root

var _light_layer: CanvasLayer
## 빛 속으로: 몸이 떠오르며 돌다가 빛에 빨려 올라간다 → 하얗게 번쩍 → 6층에 빛과 함께 내려앉는다
func light_ascend() -> void:
	if not Game.in_raid() or player.dead or is_instance_valid(_light_layer):
		return
	var cr := _light_overlay()
	get_tree().paused = true
	sfx.play("lantern_up", 0.0, 0.8)
	var v: Node3D = player.vis
	var tw := _light_layer.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	if zone is SpecialZone and (zone as SpecialZone).light_pos != Vector3.INF:
		tw.tween_property(player, "position", (zone as SpecialZone).light_pos, 0.35).set_trans(Tween.TRANS_SINE)   # 빛 가운데로 끌려간다
	tw.tween_property(v, "position:y", 7.5, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(v, "rotation:y", v.rotation.y + TAU * 2.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(v, "scale", Vector3(0.7, 1.25, 0.7), 1.5)
	tw.tween_property(cr, "color:a", 1.0, 0.5).set_delay(1.1)
	tw.chain().tween_callback(func() -> void:
		v.position.y = 0.0
		v.rotation.y = 0.0
		v.scale = Vector3.ONE
		var r: Dictionary = Game.go_deeper()
		goto_zone("dungeon", floor_level())
		hud.logs.clear()
		Game.message.emit("%d층 · 빛의 길을 지나 내려앉았습니다 · 기름 +%d분 · 경험치 +%d" % [int(r["depth"]), int(float(r["oil"]) / 60.0), int(r["exp"])], Color(1.0, 0.92, 0.65))
		_light_land(cr))

## 빛과 함께 내려앉기 (빛의 길 · 「6층부터 시작」 둘 다)
func _light_land(cr: ColorRect = null) -> void:
	if cr == null:
		cr = _light_overlay()
		cr.color.a = 1.0
	get_tree().paused = true
	var lp := light_pillar(player.position, zone)
	var v: Node3D = player.vis
	v.position.y = 6.0
	sfx.play("enter", 0.0)
	var tw := _light_layer.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(cr, "color:a", 0.0, 0.9)
	tw.tween_property(v, "position:y", 0.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void:
		add_shake(0.25)
		fx_ring(player.position, 2.4, Color(1.0, 0.92, 0.6, 0.8), 0.5)
		if is_instance_valid(_light_layer):
			_light_layer.queue_free()
		get_tree().paused = false
		# 빛기둥은 잠시 남았다가 사라진다
		var ft := lp.create_tween()
		ft.tween_interval(1.6)
		ft.tween_property(lp, "scale", Vector3(0.05, 1.0, 0.05), 0.6)
		ft.tween_callback(lp.queue_free)
		_announce_mods(true))

func _light_overlay() -> ColorRect:
	if is_instance_valid(_light_layer):
		_light_layer.queue_free()
	_light_layer = CanvasLayer.new()
	_light_layer.layer = 60
	_light_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var cr := ColorRect.new()
	cr.color = Color(1.0, 0.98, 0.9, 0.0)
	cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_STOP
	_light_layer.add_child(cr)
	add_child(_light_layer)
	return cr

## 한 층 내려가 갈림길에 선다
func descend() -> void:
	if not Game.in_raid() or player.dead:
		return
	var r: Dictionary = Game.go_deeper()
	sfx.play("stairs")
	goto_zone("fork", floor_level())
	hud.logs.clear()   # 갈림길 표지를 가리지 않게 지난 알림은 지운다
	Game.message.emit("%d층 갈림길 · 기름 +%d분 · 경험치 +%d" % [int(r["depth"]), int(float(r["oil"]) / 60.0), int(r["exp"])], Color(0.65, 0.85, 1.0))
	Game.message.emit("두 길 중 하나를 고르세요. 「?」는 들어가 봐야 압니다.", Color(0.86, 0.9, 1.0))

## 갈림길의 「미궁」 쪽, 또는 「?」 방을 지난 뒤: 이번 층 미궁으로 들어간다
func enter_floor() -> void:
	if not Game.in_raid() or player.dead:
		return
	goto_zone("dungeon", floor_level())
	var d: int = Game.depth()
	if d > 1:
		Game.message.emit("미궁 %d층 · 몬스터가 %s배 버겁고, 좋은 물건이 나올 확률은 %d배입니다." % [d, str(Game.depth_k(d)), d], Color(1.0, 0.86, 0.5))
	if d == Game.GATE_FLOOR:
		Game.message.emit("5층 · 이 층의 끝에는 무덤지기의 관문이 있습니다.", Color(1.0, 0.7, 0.6))
	var mt: String = Game.mods_text()
	if mt != "":
		Game.message.emit("이번 층 특성: " + mt, Color(0.86, 0.9, 1.0))
		if d >= 2:
			_announce_mods()
	elif d >= 2:
		Game.message.emit("이번 층에는 미궁 특성이 없습니다.", Color(0.86, 0.9, 1.0))

## 갈림길의 문 하나로 들어간다 (12-02 팀장님: 두 길 모두 무작위, 이름이 가려져 있을 수도 있다)
var _fork_hidden := false
func enter_fork(idx: int) -> void:
	if not Game.in_raid() or player.dead:
		return
	var fk: Array = Game.raid.get("fork", [])
	if idx < 0 or idx >= fk.size():
		enter_floor()
		return
	var kind := String(fk[idx]["kind"])
	_fork_hidden = not bool(fk[idx]["shown"])
	if kind == "maze":
		enter_floor()
		if _fork_hidden:
			Game.message.emit("「?」의 정체는… 미궁이었습니다.", Color(0.8, 0.84, 0.95))
		return
	Game.raid["special"] = kind
	Game.raid["last_special"] = kind
	enter_special()

## 갈림길의 「?」 쪽: 들어가 봐야 무엇인지 안다
func enter_special() -> void:
	if not Game.in_raid() or player.dead:
		return
	if String(Game.raid.get("special", "")) == "maze":
		# 「?」의 정체가 그냥 미궁: 바로 이번 층 미궁으로 들어간다
		enter_floor()
		Game.message.emit("「?」의 정체는… 그냥 미궁이었습니다.", Color(0.8, 0.84, 0.95))
		return
	goto_zone("special", floor_level())
	var pre := "「?」의 정체는 " if _fork_hidden else ""
	var sz := zone as SpecialZone
	match sz.kind:
		"shop": Game.message.emit(pre + "떠돌이 상인의 방. 기름·장비를 사고, 가방 물건을 팔 수 있습니다.", Color(1.0, 0.86, 0.5))
		"vault": Game.message.emit(pre + "잊힌 보물 창고! 지키는 놈이 없습니다.", Color(1.0, 0.86, 0.5))
		"spring": Game.message.emit(pre + "등불 샘. 생명과 랜턴 기름을 채울 수 있습니다.", Color(0.6, 0.85, 1.0))
		"boss":
			sfx.play("boss_roar")
			add_shake(0.4)
			Game.message.emit(pre + "성난 무덤지기의 방! 쓰러뜨려야 길이 열립니다.", Color(1.0, 0.5, 0.45))

## 탈출구에 들어서면 바로 나가지 않고 한 번 묻는다
func ask_extract() -> void:
	if not Game.in_raid() or player.dead:
		return
	hud.show_dialog("탈출구", "탈출하시겠습니까?\n\n가방 속 물건과 이번 판 영혼을 챙겨 은신처로 돌아갑니다.", [["예", extract], ["아니요", Callable()]])

func extract() -> void:
	if not Game.in_raid() or player.dead:
		return
	var r := Game.finish_raid()
	sfx.play("extract")
	music.sting("extract", 6.0)
	goto_zone("village")
	var lvs := int(r.get("levels", 0))
	var deep_txt := " (깊이 내려간 보너스 +%d 포함)" % int(r.get("deep_gain", 0)) if int(r.get("deep_gain", 0)) > 0 else ""
	var txt := ("출격 배율  %s ×%s\n" % [String(r.get("risk_name", "보통")), str(r.get("risk", 1.0))] if float(r.get("risk", 1.0)) > 1.0 else "") + "무사히 돌아왔습니다.\n\n잡은 몬스터  %d (정예 %d)\n내려간 층  %d층\n도달한 미궁 레벨  %d\n얻은 메인 경험치  +%d%s\n주운 장비  %d개 (가방에 있음)" % [int(r.get("kills", 0)), int(r.get("elites", 0)), int(r.get("depth", 1)), int(r.get("rlv", 1)), int(r.get("gain_exp", 0)), deep_txt, int(r.get("items", 0))]
	txt += "\n확정된 영혼  +%d  (가진 영혼 %d · 모르칸에게 가져가 랜턴에 새기세요)" % [int(r.get("souls", 0)), Game.souls()]
	var vals := 0
	var vgold := 0
	for vb: Dictionary in Game.p["bag"]:
		if ItemDB.is_valuable(vb) and not ItemDB.is_junk(vb):
			vals += 1
			vgold += ItemDB.sell_price(vb)
	if vals > 0:
		txt += "\n가져온 귀중품  %d개 (상인에게 팔면 %d 골드)" % [vals, vgold]
	var orb_n := (Game.p["bag"] as Array).filter(func(o: Dictionary) -> bool: return ItemDB.is_orb(o)).size()
	if orb_n > 0:
		txt += "\n가져온 영혼 구슬  %d개 (가진 구슬 %d · 랜턴 7단계부터 재료)" % [orb_n, Game.orbs()]
	var ash_n := Game.count_base("spirit_ash")
	var core_n := Game.count_base("elite_core")
	if ash_n + core_n > 0:
		txt += "\n제련 재료  혼령의 재 %d · 정예의 핵 %d (모르칸에게 가져가 중형·대형 영혼으로)" % [ash_n, core_n]
	if int(r.get("to_stash", 0)) > 0:
		txt += "\n짐꾼 칸이 끝나 넘친 물건 %d개는 창고로 옮겼습니다." % int(r["to_stash"])
	if lvs > 0:
		txt += "\n\n메인 레벨이 %d 올랐습니다! 능력 포인트 %d개를 쓸 수 있습니다." % [lvs, Game.skill_points()]
	var opts: Array = [["확인", Callable()]]
	if Game.skill_points() > 0:
		opts.push_front(["능력 올리기 (포인트 %d)" % Game.skill_points(), Callable(hud, "show_skills")])
	if Game.can_any_lantern():
		opts.push_front(["소울 랜턴 강화", Callable(hud, "show_lantern")])
	hud.show_dialog("탈출 성공", txt, opts)

## 상자 속 정하기: 골드·물약은 바로 챙기고, 장비는 상자 칸에 담아 돌려준다
## tier: 0 나무 상자(일반) / 1 고급 상자 / 2 희귀 상자
func roll_chest(pos: Vector3, tier: int) -> Array:
	sfx.play("chest")
	fx_ring(pos, 2.0, Zone.CHEST_COLORS[tier], 0.4)
	# 탐욕: 15% 확률로 한 등급 좋은 상자가 된다
	if tier < 2 and Game.perk("greed") > 0 and randf() < Game.GREED_CHEST:
		tier += 1
		add_floater(pos + Vector3(0, 2.0, 0), "탐욕: 상자 등급 상승!", Color(1.0, 0.5, 0.45), true)
	var lv: int = zone.floor_no + tier
	if Game.ring_special() == "treasure":
		Game.heal(Game.max_hp() * 0.07)   # 보물 사냥 반지
		add_floater(pos + Vector3(0, 1.6, 0), "보물 사냥 +생명", Color(0.5, 1.0, 0.6), false)
	# (12-01 팀장님 「템이 너무 잘 나온다」 → 대폭 하향. 일반·고급 상자는 꽝도 있다. 잡동사니는 조금 잘 나와도 되고, 중요한 건 귀하게)
	var dm: float = Game.depth_mult()
	var sd := sqrt(dm)
	# 꽝: 일반 35% · 고급 15% (희귀 상자는 꽝 없음). 꽝이면 35% 확률로 잡동사니만
	# (12-01 팀장님) 상자에서는 골드가 나오지 않는다 — 골드는 귀중품·잡동사니를 팔아서
	# (12-02 23:17) 1층은 일반 상자 꽝 65%
	if randf() < [0.65 if Game.depth() <= 1 else 0.35, 0.15, 0.0][tier]:
		var items0: Array = []
		if randf() < 0.35:
			Game.fill_loot(items0, ItemDB.random_junk(Game.next_uid()))
		Game.message.emit("텅 빈 상자… 쓸 만한 건 없었습니다.", Color(0.75, 0.72, 0.68))
		return items0
	var items: Array = []
	# (12-04 이슈 #36) 완제품 물약 대신 물약 재료: 혈빛 약초 30%(1~2개) · 생명의 이끼 18% · 마물의 정수 고급 15% / 희귀 30%
	if randf() < 0.3:
		var hb := ItemDB.make_mat("blood_herb", Game.next_uid())
		hb["n"] = randi_range(1, 2)
		Game.fill_loot(items, hb)
	if randf() < 0.18:
		Game.fill_loot(items, ItemDB.make_mat("life_moss", Game.next_uid()))
	if randf() < [0.0, 0.15, 0.3][tier]:
		Game.fill_loot(items, ItemDB.make_mat("beast_essence", Game.next_uid()))
	# 장비: 일반 상자 1개 · 고급 1~2개 · 희귀 2~3개
	var cnt: int = [1, randi_range(1, 2), randi_range(2, 3)][tier]
	# 잡동사니: 일반 40% · 고급 30% · 희귀 20% (12-01 하향)
	if randf() < [0.4, 0.3, 0.2][tier]:
		Game.fill_loot(items, ItemDB.random_junk(Game.next_uid()))
	# 귀중품: 3 / 6 / 15% (깊을수록 √배, 황금 손 능력만큼 더, 상한 30%)
	if randf() < minf(0.3, [0.03, 0.06, 0.15][tier] * sd * (1.0 + 0.01 * Game.perk_val("gold"))):
		Game.fill_loot(items, ItemDB.random_valuable(Game.next_uid(), dm * (1.0 + float(tier))))
	# 강화 핵심 재료는 정말 귀하게: 혼령의 재 4/7/12% · 정예의 핵 0/2/6% · 영혼 구슬(희귀 상자만) 4%
	if Game.depth() >= Game.ASH_FROM and randf() < minf(0.3, [0.04, 0.07, 0.12][tier] * sd):   # 상자의 재도 4층부터 (12-03 00:51)
		Game.fill_loot(items, ItemDB.make_mat("spirit_ash", Game.next_uid()))
	if randf() < minf(0.15, [0.0, 0.02, 0.06][tier] * sd):
		Game.fill_loot(items, ItemDB.make_mat("elite_core", Game.next_uid()))
	if tier == 2 and randf() < minf(0.12, 0.04 * sd):
		Game.fill_loot(items, ItemDB.make_orb(Game.next_uid()))
	# 장비 등급: 고급 4 / 15 / 35% · 희귀 0 / 1 / 8% (×층수·출격 배율, 상한 고급 60% · 희귀 30%)
	for i in cnt:
		Game.fill_loot(items, ItemDB.random_drop(lv, clampf([0.04, 0.15, 0.35][tier] * dm, 0.0, 0.6), Game.next_uid(), clampf([0.0, 0.01, 0.08][tier] * dm, 0.0, 0.3)))
	return items

# ───────── 몰려오는 독안개: 1분 뒤부터 입구 쪽에서 원이 점점 커진다. 안에 있으면 계속 다친다 ─────────
var creep_r := 0.0
var creep_tick_t := 0.0
var creep_disk: MeshInstance3D
var creep_warned := false
var creep_el := 0.0        # 이 층에 들어온 뒤 흐른 시간 (층을 내려가면 독안개도 처음부터 다시 퍼진다)
var creep_span := 780.0
const CREEP_START := 60.0

func _creep_tick(delta: float) -> void:
	if not Game.creep_on() or zone.zone_id != "dungeon":
		return
	creep_el += delta
	var el := creep_el
	if el < CREEP_START:
		if not creep_warned and el > CREEP_START - 10.0:
			creep_warned = true
			Game.message.emit("입구 쪽에서 독안개가 밀려오기 시작합니다!", Color(0.6, 1.0, 0.45))
		return
	# 기름이 다 타는 시점까지 미궁 대부분을 덮을 만큼 퍼진다
	var span: float = maxf(60.0, creep_span)
	creep_r = lerpf(4.0, float(maxi(zone.gw, zone.gh)) * 1.05, clampf((el - CREEP_START) / span, 0.0, 1.0))
	if creep_disk == null or not is_instance_valid(creep_disk):
		creep_disk = Art.fan(1.0, 360.0, Color(0.42, 0.85, 0.25, 0.26))
		zone.add_child(creep_disk)
	creep_disk.position = zone.spawn + Vector3(0, 0.12, 0)
	creep_disk.scale = Vector3(creep_r, 1.0, creep_r)
	creep_tick_t -= delta
	if creep_tick_t <= 0.0:
		creep_tick_t = 0.5
		if player.position.distance_to(zone.spawn) < creep_r and not player.dead:
			player.slow_t = 0.6
			player.take_damage(Game.max_hp() * 0.035 * (0.7 if Game.ins_on("calm") else 1.0), null, false)   # 침착 각인
			if randf() < 0.25:
				add_floater(player.position + Vector3(0, 2.2, 0), "독안개!", Color(0.6, 1.0, 0.45), false)

# ───────── 지형: 내가 든 덤불은 비쳐 보이고, 물에서는 물결이 인다 ─────────
var swamp_told := false   # 이번 출격에서 늪 안내를 했나
var bubble_t := 0.0
var cur_bush := -1
var splash_t := 0.0
var _terrain_zone: Zone
func _terrain_tick(delta: float) -> void:
	if _terrain_zone != zone:
		_terrain_zone = zone
		cur_bush = -1
	var b: int = zone.bush_at(player.position)
	if b != cur_bush:
		if cur_bush >= 0:
			zone.set_bush_clear(cur_bush, false)
		if b >= 0:
			zone.set_bush_clear(b, true)
			sfx.play("bush", -6.0)
		cur_bush = b
	splash_t -= delta
	var tk: int = zone.terrain_at(player.position)
	# 늪 거품: 보이는 늪 어딘가에서 가끔 보글거린다
	bubble_t -= delta
	if bubble_t <= 0.0 and not zone.swamp_cells.is_empty():
		bubble_t = randf_range(0.35, 0.8)
		var bc: Vector3 = zone.swamp_cells[randi() % zone.swamp_cells.size()]
		if bc.distance_to(player.position) < 9.0 and can_see(bc, 0.5):
			fx_ring(bc + Vector3(randf_range(-0.35, 0.35), 0.0, randf_range(-0.35, 0.35)), randf_range(0.1, 0.2), Color(0.55, 0.62, 0.3, 0.55), 0.6)
	if tk == Zone.T_SWAMP:
		# 늪: 탁한 진흙 물결. 처음 밟으면 한 번 알려 준다
		if not swamp_told:
			swamp_told = true
			Game.message.emit("늪입니다. 오래 있을수록 발이 빠져 느려집니다.", Color(0.72, 0.85, 0.5))
		if splash_t <= 0.0 and player.vis.moving:
			splash_t = 0.45
			fx_ring(player.position + Vector3(0, 0.03, 0), 0.5, Color(0.5, 0.6, 0.28, 0.5), 0.55)
	elif tk >= Zone.T_SHALLOW and splash_t <= 0.0 and (player.vis.moving or tk == Zone.T_STREAM):
		splash_t = 0.32
		fx_ring(player.position + Vector3(0, 0.03, 0), 0.55, Color(0.75, 0.9, 1.0, 0.45), 0.4)

# ───────── 발소리: 걸은 거리 1.7m마다 한 번, 밟은 바닥(돌·물·늪)에 따라 다른 소리 ─────────
const STEP_LEN := 1.7
var _step_acc := 0.0
var _step_last := Vector3.INF
func _step_tick() -> void:
	var p := player.position
	var d := 0.0 if _step_last == Vector3.INF else Vector2(p.x - _step_last.x, p.z - _step_last.z).length()
	_step_last = p
	if player.dead or d <= 0.0005 or d > 1.5 or player.dash_t > 0.0:   # 돌진·순간 이동은 발소리 없음
		return
	_step_acc += d
	if _step_acc < STEP_LEN:
		return
	_step_acc = 0.0
	var tk: int = zone.terrain_at(p)
	if tk == Zone.T_SWAMP:
		sfx.play("step_swamp", -7.0)
	elif tk >= Zone.T_SHALLOW:
		sfx.play("step_water", -8.0)
	else:
		sfx.play("step", -11.0)

# ───────── 랜턴 시간 기믹 (2분: 달라붙는 혼령) ─────────
var hunter_t := 8.0
func _time_stage_tick(oil: float, delta: float) -> void:
	var st := Game.time_stage()
	if st < Game.TIME_STAGES.size() and oil <= float(Game.TIME_STAGES[st]["at"]) and zone.zone_id == "dungeon":
		st += 1
		Game.raid["tstage"] = st
		var ts: Dictionary = Game.TIME_STAGES[st - 1]
		Game.message.emit("랜턴이 흔들린다 — %s: %s" % [String(ts["name"]), String(ts["desc"])], Color(1.0, 0.6, 0.4))
		add_floater(player.position + Vector3(0, 2.6, 0), String(ts["name"]), Color(1.0, 0.6, 0.4), true)
		sfx.play("dusk")
		add_shake(0.25)
		hunter_t = 5.0
		Game.changed.emit()
	if st >= 1 and zone.zone_id == "dungeon":
		hunter_t -= delta
		if hunter_t <= 0.0:
			hunter_t = Game.hunter_every(oil)
			_spawn_hunters()

## 달라붙는 혼령 (랜턴 2분 남음부터): 내 빛 바로 바깥에서 1마리씩(4층부터 가끔 2마리) 피어올라 쫓아온다.
## 잡을 만하게 약하다 (공격 11·이동 3.8), 한 번에 최대 5마리, 영혼은 안 준다
const HUNTER_ATK := 11.0
const HUNTER_SPEED := 3.8
func _spawn_hunters() -> void:
	var alive := 0
	for o: Monster in zone.monsters:
		if not o.dead and o.hunter:
			alive += 1
	var n := mini(1 + (1 if Game.depth() >= 4 and randf() < 0.35 else 0), Game.HUNTER_MAX - alive)
	var made := 0
	for tries in 60:
		if made >= n:
			break
		var a := randf() * TAU
		var d := light_radius() + randf_range(1.0, 3.0)
		var sp := player.position + Vector3(sin(a) * d, 0, cos(a) * d)
		sp = Vector3(floorf(sp.x) + 0.5, 0, floorf(sp.z) + 0.5)
		if not zone.can_stand(sp, 0.35):
			continue
		var m := spawn_monster("wraith", floor_level(), sp, false)
		if m:
			m.make_wraith()
			m.hunter = true
			m.no_soul = true
			m.atk *= HUNTER_ATK / float(Monster.TYPES["wraith"]["atk"])
			m.spd_mul = HUNTER_SPEED / float(Monster.TYPES["wraith"]["speed"])
			made += 1
	if made > 0:
		sfx.play("wraith", -4.0)

func in_creep(pos: Vector3) -> bool:
	return Game.creep_on() and zone.zone_id == "dungeon" and creep_r > 0.0 and pos.distance_to(zone.spawn) < creep_r

func _raid_tick(delta: float) -> void:
	if not Game.in_raid() or player.dead or zone.zone_id == "village" or zone.calm:
		return   # 갈림길·상인 방 같은 쉬어 가는 곳에서는 기름이 줄지 않는다
	var oil := float(Game.raid["oil"]) - (0.0 if Game.debug_oil_hold else delta) * (1.35 if Game.has_mod("blackout") else 1.0) * (1.0 - 0.01 * Game.perk_val("oilsave"))
	Game.raid["oil"] = oil
	_time_stage_tick(oil, delta)
	_creep_tick(delta)
	_terrain_tick(delta)
	if oil <= 0.0:
		if not bool(Game.raid.get("dark", false)):
			Game.raid["dark"] = true
			Game.message.emit("랜턴이 꺼졌다! 어둠 속에서 강한 놈들이 몰려온다.", Color(1.0, 0.45, 0.4))
			sfx.play("lantern_out")
			add_shake(0.3)
		dark_spawn_t -= delta
		if dark_spawn_t <= 0.0:
			dark_spawn_t = 14.0
			var a := randf() * TAU
			var sp := player.position + Vector3(cos(a), 0, sin(a)) * 9.0
			if zone.can_stand(sp, 0.45):
				var mm := spawn_monster("goblin", 1, sp, false, true, true) if (zone is WildsZone or (zone is DungeonZone and (zone as DungeonZone).f1_new())) else spawn_monster("skeleton" if randf() < 0.6 else "thief", zone.floor_no + 1, sp, false, true)
				mm.state = "chase"

func spawn_monster(tid: String, lv: int, pos: Vector3, do_respawn: bool, elite := false, exact := false) -> Monster:
	var m: Monster = Goblin.new() if tid.begins_with("goblin") else Monster.new()   # (12-04) 황야 고블린은 따로 움직인다
	zone.add_child(m)
	# 출격 중이면 일정 확률로 정예가 섞여 나온다 (exact: 디버그 소환 — 정예 여부를 시킨 그대로)
	if tid == "spider":
		elite = false
	elif not exact and not elite and Game.in_raid() and tid != "boss" and tid != "wraith":
		elite = randf() < minf(0.55, (0.4 if Game.has_mod("elites") else (0.16 if zone.is_dark else 0.1)) + 0.03 * float(Game.depth() - 1))
	if not exact and Game.in_raid():
		lv = (1 if Game.depth() <= 1 else 2) if tid == "boss" else mon_level(lv)   # 무덤지기는 레벨 표시만 (세기는 층 배율)
	m.setup(self, zone, tid, lv, pos, do_respawn, elite)
	zone.monsters.append(m)
	return m

## (12-02 23:17 팀장님) 미궁 몬스터 레벨: 1층은 모두 1렙. 2층부터 확률로 2렙 (Game.roll_mon_level)
## 넘겨받는 값은 예전 방식(층에 따라 오르는 레벨)이라, 층 덕에 오른 만큼을 빼고 본다: 보통 2 · 한 단계 센 놈 3
func mon_level(lv: int) -> int:
	var rel := lv - (Game.depth() - 1)
	if rel <= 1:
		return maxi(1, lv)   # 이미 새 방식 레벨 (되살아나는 몬스터 등)
	if Game.depth() <= 1:
		return 1
	return 2 if rel >= 3 else Game.roll_mon_level()

func nearest_monster(pos: Vector3, max_d: float) -> Monster:
	var best: Monster = null
	var bd := max_d
	for m: Monster in zone.monsters:
		var d := m.position.distance_to(pos) - m.radius
		if d < bd:
			bd = d
			best = m
	return best

## 마지막으로 싸운 시각: 싸우는 중에는 능력 고르기 창을 자동으로 띄우지 않는다 (막 누르다 잘못 고르는 일 방지)
var last_fight_ms := 0

## 능력 고르기를 막는 「전투 중」: 최근 1.8초 안에 때리거나 맞음, 또는 덤비는 몹이 가까이 있음 (누르고 있는 버튼은 안 셈)
func fighting_now() -> bool:
	if Time.get_ticks_msec() - last_fight_ms < 1800:
		return true
	for m: Monster in zone.monsters:
		if m.dead or m.state == "idle" or m.state == "lurk" or m.state == "stalk":
			continue
		var md := m.position.distance_to(player.position)
		if md < 4.5 or (md < 14.0 and m.visible):
			return true
	return false

func in_combat() -> bool:
	if Time.get_ticks_msec() - last_fight_ms < 1800:
		return true
	if hud.attack_held or Input.is_physical_key_pressed(KEY_A):
		return true
	# (12-03 팀장님) 마우스를 누르고 걷는 중은 싸움이 아니다 — 몬스터를 찍어 치러 가는 중일 때만 싸움으로 본다
	if (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) and _valid_target():
		return true
	for m: Monster in zone.monsters:
		if m.dead or m.state == "idle" or m.state == "lurk" or m.state == "stalk":
			continue
		# 보이는 곳에서 덤비는 놈, 또는 아주 가까이 붙은 놈만 친다 (벽 너머에서 길을 못 찾는 놈 때문에 창이 영영 안 뜨는 일 방지)
		var md := m.position.distance_to(player.position)
		if md < 4.5 or (md < 14.0 and m.visible):
			return true
	return false

## 덤불 속에서 공격하면 이 시각까지 들킨 상태 (3초)
var bush_reveal_ms := 0
const BUSH_REVEAL_SEC := 3.0
func deal(m: Monster, mult: float, dir: Vector3, stun_t: float, knock: float) -> void:
	last_fight_ms = Time.get_ticks_msec()
	if zone.bush_at(player.position) >= 0:
		bush_reveal_ms = Time.get_ticks_msec() + int(BUSH_REVEAL_SEC * 1000.0)
	m.bush_hide = false
	# 사냥 본능(정예·보스) · 처형자(생명 30% 이하) · 위기의 힘(내 생명 40% 이하)
	var pm := 1.0
	if m.elite or m.is_boss:
		pm += 0.01 * Game.perk_val("hunter") + 0.01 * Game.elite_bonus() + (0.12 if Game.ins_on("prey") else 0.0)   # 사냥 본능 + 멸의 룬 + 사냥 각인
	if m.hp <= m.max_hp * 0.3:
		pm += 0.01 * Game.perk_val("execute") + (0.2 if Game.ins_on("execute") else 0.0)   # 처형 각인
	pm += Game.blood_bonus()   # 피 냄새 각인
	if float(Game.p["hp"]) <= Game.max_hp() * 0.4:
		pm += 0.01 * Game.perk_val("crisis")
	var r := Game.roll(Game.atk() * player.atk_mult() * pm, mult, m.def * (1.0 - Game.pen_rate()), Game.crit_chance(), Game.crit_mult())   # 멸의 룬: 방어 무시
	var crit := bool(r["crit"])
	if crit and Game.ins_on("rapid"):
		Game.rapid_ms = Time.get_ticks_msec() + 3000   # 연타 각인
	var hit_pos := m.position + Vector3(0, 0.95 * m.vis.base_s, 0)
	var boss := m.is_boss
	m.take_damage(float(r["dmg"]), crit, dir, stun_t, knock)
	# 서리의 반지: 확률로 적 이동 -40% 1.5초 (정예·보스는 절반 시간)
	if not m.dead and Game.frost_chance() > 0.0 and randf() < Game.frost_chance():
		m.chill(0.75 if (m.elite or m.is_boss) else 1.5)
	_hit_feedback(hit_pos, dir, mult >= 1.4, crit, m.dead, boss)

## 타격감: 순간 멈춤 + 화면 흔들림 + 불꽃 + 번쩍임 + 소리를 타격 무게에 맞춰 한꺼번에 준다.
func _hit_feedback(pos: Vector3, dir: Vector3, heavy: bool, crit: bool, killed: bool, boss: bool) -> void:
	var d := dir
	d.y = 0
	if d.length() < 0.01:
		d = Vector3(0, 0, 1)
	d = d.normalized()
	if crit:
		fx_impact(pos, Color(1.0, 0.85, 0.4, 1.0), 2.0)
		fx_sparks(pos, d, 12, Color(1.0, 0.85, 0.4), 8.0)
		add_shake(0.24)
		cam_kick += d * 0.34
		hitstop(0.06)
		sfx.play("crit")
	elif heavy:
		fx_impact(pos, Color(1.0, 0.95, 0.8, 1.0), 1.6)
		fx_sparks(pos, d, 9, Color(1.0, 0.9, 0.65), 7.0)
		add_shake(0.18)
		cam_kick += d * 0.26
		hitstop(0.045)
		sfx.play("hit_heavy")
	else:
		fx_impact(pos, Color(1.0, 1.0, 1.0, 0.95), 1.1)
		fx_sparks(pos, d, 5, Color(1.0, 0.95, 0.8), 5.5)
		add_shake(0.09)
		cam_kick += d * 0.13
		hitstop(0.03)
		sfx.play("hit")
	if killed:
		fx_sparks(pos, Vector3.ZERO, 7, Color(0.5, 0.82, 1.0), 2.2, -3.0, 0.75)
		fx_ring(pos * Vector3(1, 0, 1), 1.5, Color(0.5, 0.82, 1.0, 0.45), 0.3)
		sfx.play("kill")
		hitstop(0.06)
		add_shake(0.2)
		if boss:
			slowmo_until = Time.get_ticks_msec() + 1100
			add_shake(0.7)

## (12-04 렉 줄이기) 순간 멈춤: 최대 0.08초 · 게임 속도 0.2배 · 한 번 멈춘 뒤 0.25초 안의 멈춤은 건너뜀
## (범위 기술로 여러 마리를 쳐도 시전 한 번에 한 번만 멈춘다) · 설정에서 끌 수 있음
const HITSTOP_SCALE := 0.2
const HITSTOP_MAX := 0.08
const HITSTOP_GAP_MS := 250
var _hitstop_from := -100000
func hitstop(sec: float) -> void:
	if not bool(Game.settings.get("hitstop", true)):
		return
	var now := Time.get_ticks_msec()
	if now < hitstop_until:
		return   # 이미 멈춰 있으면 늘리지 않는다
	if now - _hitstop_from < HITSTOP_GAP_MS:
		return
	_hitstop_from = now
	hitstop_until = now + int(minf(sec, HITSTOP_MAX) * 1000.0)

func on_player_hurt(ratio: float) -> void:
	last_fight_ms = Time.get_ticks_msec()
	hurt_flash = clampf(0.45 + ratio * 3.0, 0.45, 1.0)
	add_shake(0.16 + minf(0.25, ratio * 1.2))
	sfx.play("hurt")   # (12-04) 맞을 때 순간 멈춤 없음 — 흔들림·붉은 번쩍임만

func fx_impact(pos: Vector3, c: Color, size: float) -> void:
	var n := Art.flash_quad(Color(c.r, c.g, c.b, 0.8))
	n.position = pos
	zone.add_child(n)
	fxs.append({"node": n, "t": 0.0, "dur": 0.09, "grow": false, "a": 0.8, "s0": size * 0.5, "s1": size * 0.12, "uniform": true})
	# 가로·세로로 길게 뻗는 빛줄기
	for k in 2:
		var st := Art.flash_quad(Color(c.r, c.g, c.b, 0.7))
		st.position = pos
		zone.add_child(st)
		var e := {"node": st, "t": 0.0, "dur": 0.13, "grow": false, "a": 0.7, "streak": k, "len": size * 1.1}
		st.scale = Vector3(0.1, 0.1, 0.1)
		fxs.append(e)

## (12-04 렉 줄이기) 불꽃: 미리 만든 조각을 돌려 쓴다 (최대 200개 · 한 프레임 40개까지)
const SPARK_POOL_MAX := 200
const SPARK_PER_FRAME := 40
var _spark_free: Array = []
var _spark_total := 0
var _spark_budget := SPARK_PER_FRAME

func _spark_get() -> MeshInstance3D:
	while not _spark_free.is_empty():
		var n0: MeshInstance3D = _spark_free.pop_back()
		if is_instance_valid(n0):
			n0.visible = true
			return n0
	if _spark_total >= SPARK_POOL_MAX:
		return null
	_spark_total += 1
	var n := MeshInstance3D.new()
	n.mesh = Art.unit_box()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zone.add_child(n)
	return n

func _spark_put(n: MeshInstance3D) -> void:
	if is_instance_valid(n):
		n.visible = false
		_spark_free.append(n)

func _fx_pool_reset() -> void:
	_spark_free.clear()
	_spark_total = 0

func fx_sparks(pos: Vector3, dir: Vector3, count: int, c: Color, speed: float, grav := 16.0, dur := 0.38) -> void:
	for i in mini(count, _spark_budget):
		var s := randf_range(0.07, 0.15)
		var n := _spark_get()
		if n == null:
			return
		_spark_budget -= 1
		n.material_override = Art.mat(c, 0.0, true)
		n.scale = Vector3(s, s, s)
		n.position = pos + Vector3(randf_range(-0.15, 0.15), randf_range(-0.2, 0.2), randf_range(-0.15, 0.15))
		var spread := Vector3(randf_range(-1, 1), randf_range(-0.2, 1.0), randf_range(-1, 1))
		var v := (dir * randf_range(0.5, 1.2) + spread * 0.6) * speed
		if grav > 0.0:
			v.y = absf(v.y) * 0.6 + randf_range(1.0, 3.5)
		sparks.append({"node": n, "vel": v, "t": 0.0, "dur": dur * randf_range(0.7, 1.2), "grav": grav, "sz": s})

func hit_cone(origin: Vector3, dir: Vector3, rng: float, angle_deg: float, mult: float, stun_t: float, knock: float) -> int:
	var n := 0
	for tr: Trap in zone.traps:
		if tr.kind == "barrel":
			var bd := tr.position - origin
			bd.y = 0
			if bd.length() <= rng + 0.5 and (bd.length() < 0.6 or rad_to_deg(dir.angle_to(bd.normalized())) <= angle_deg * 0.5 + 20.0):
				tr.ignite()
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
		# 벽·지형지물 너머의 몬스터는 맞지 않는다 (몬스터도 똑같이 벽 너머로는 못 때린다)
		if ok and dist > 0.9 and not zone.line_clear(origin, m.position, 0.05):
			ok = false
		if ok:
			deal(m, mult, dir, stun_t, knock)
			n += 1
	return n

func hit_circle(center: Vector3, radius: float, mult: float, stun_t: float, knock: float) -> int:
	var n := 0
	_hit_barrels(center, radius)
	for m: Monster in zone.monsters.duplicate():
		var d := m.position - center
		d.y = 0
		if d.length() <= radius + m.radius and (d.length() < 0.9 or zone.line_clear(center, m.position, 0.05)):
			deal(m, mult, d.normalized() if d.length() > 0.01 else Vector3(0, 0, 1), stun_t, knock)
			n += 1
	return n

func spawn_drop(kind: String, pos: Vector3, amount := 0, item := {}) -> Drop:
	var p := pos + Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.9, 0.9))
	if not zone.can_stand(p, 0.3):
		p = pos
	var d := Drop.new()
	zone.add_child(d)
	d.setup(kind, p, amount, item)
	drops.append(d)
	return d

## 영혼 빛 조각: 쓰러진 몬스터에서 피어올라 내게 빨려 들어온다
func soul_wisp(from: Vector3, n: int) -> void:
	sfx.play("soul", -6.0)
	var cnt := clampi(n, 1, 6)
	for i in cnt:
		var w := Art.box(Vector3(0.16, 0.16, 0.16), Color(0.72, 0.52, 1.0), 3.0)
		w.position = from + Vector3(randf_range(-0.4, 0.4), 1.0 + randf_range(0.0, 0.5), randf_range(-0.4, 0.4))
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		zone.add_child(w)
		var tw := create_tween()
		tw.tween_interval(0.15 + 0.08 * i)
		tw.tween_method(func(k: float) -> void:
			if is_instance_valid(w) and player:
				var target := player.position + Vector3(0, 1.2, 0)
				w.position = w.position.lerp(target, k)
				w.scale = Vector3.ONE * (1.0 - 0.6 * k), 0.0, 1.0, 0.55)
		tw.tween_callback(w.queue_free)
	add_floater(from + Vector3(0, 2.2, 0), "영혼 +%d" % n, Color(0.78, 0.6, 1.0), false)

func on_monster_dead(m: Monster) -> void:
	var tt: Dictionary = m.t
	var xk := 4.0 if m.elite else 1.0
	# 잡으면 미궁 레벨 경험치를 얻는다. 메인 경험치는 탈출해야 들어온다
	# 경험치 레벨 = 몬스터 레벨 + (층 - 1) — 레벨이 1·2렙으로 바뀌어도 깊은 층 경험치가 줄지 않게
	Game.add_run_exp(roundf(float(tt["exp"]) * (1.0 + 0.2 * float(m.level + Game.depth() - 2)) * xk))
	if Game.perk("leech") > 0 and not player.dead:
		Game.heal(Game.max_hp() * 0.01 * Game.perk_val("leech") * (3.0 if m.elite or m.is_boss else 1.0))
	if Game.ring_special() == "hunt" and player and not player.dead:
		player.hunt_t = 3.0   # 사냥꾼 반지: 3초 동안 빨라짐
	if Game.ring_stat("killheal") > 0.0 and player and not player.dead:
		Game.heal(Game.max_hp() * 0.01 * Game.ring_stat("killheal"))   # 맹수의 반지: 처치할 때마다 회복
	if Game.ins_on("blood"):
		Game.blood_n = mini(3, (Game.blood_n if Time.get_ticks_msec() < Game.blood_ms else 0) + 1)   # 피 냄새 각인
		Game.blood_ms = Time.get_ticks_msec() + 3000
	if Game.in_raid():
		Game.raid["kills"] = int(Game.raid.get("kills", 0)) + 1
		if m.elite and Game.ins_on("harvest") and not m.no_soul and not m.respawn:
			Game.add_raid_souls(2)   # 수확 각인
		# 영혼: 일반 1 · 정예 5 · 무덤지기 30 · 성난 무덤지기 60 (불려 나온 것·되살아난 것은 없음)
		if not m.no_soul and not m.respawn:
			var sn := Game.SOUL_MEGA if m.mega else (Game.SOUL_BOSS if m.is_boss else (Game.SOUL_SPIDER if m.heavy else (Game.SOUL_ELITE if m.elite else Game.SOUL_NORMAL)))
			Game.add_raid_souls(sn)
			soul_wisp(m.position, sn)
		if m.elite:
			Game.raid["elites"] = int(Game.raid.get("elites", 0)) + 1
	if m.heavy:
		# 강철 거미: 정예의 핵 1개 확정 · 장비 12% ×배율(상한 60%, 고급 60% — 정예의 2배) · 물약 30%
		spawn_drop("item", m.position, 0, ItemDB.make_mat("elite_core", Game.next_uid()))
		if randf() < minf(0.6, 0.12 * Game.depth_mult()):
			spawn_drop("item", m.position, 0, ItemDB.random_drop(maxi(m.level, zone.floor_no) + 1, 0.6, Game.next_uid(), clampf(0.02 * Game.depth_mult(), 0.0, 0.1)))
		if randf() < 0.3:   # (12-04) 물약 30% → 마물의 정수 30%
			spawn_drop("item", m.position, 0, ItemDB.make_mat("beast_essence", Game.next_uid()))
		add_shake(0.35)
		Game.message.emit("강철 거미가 멈춰 섰습니다.", Color(1.0, 0.8, 0.5))
		return
	# (12-02 23:17) 1층은 몬스터가 장비·귀중품을 떨어뜨릴 확률 1/4
	var fk := 0.25 if Game.depth() <= 1 else 1.0
	if m.elite:
		# 혼령의 재 3~5개 묶음 (12-02 23:17: 중형 영혼 재료가 50개로 늘어서)
		if not m.no_soul and not m.respawn and Game.depth() >= Game.ASH_FROM:
			# (12-03 00:51) 정예의 재 묶음: 1~3층 없음 · 4층 1~2개 · 5층부터 3~5개
			var ash := ItemDB.make_mat("spirit_ash", Game.next_uid())
			ash["n"] = randi_range(1, 2) if Game.depth() == Game.ASH_FROM else randi_range(3, 5)
			spawn_drop("item", m.position, 0, ash)
		# (12-01 대폭 하향) 장비 6% ×배율(상한 30%, 고급 30% · 희귀 1%) · 물약 15% · 귀중품 4% · 정예의 핵 8% · 잡동사니 15% (골드 없음)
		if randf() < minf(0.3, 0.06 * Game.depth_mult()) * fk:
			spawn_drop("item", m.position, 0, ItemDB.random_drop(maxi(m.level, zone.floor_no) + 1, 0.3, Game.next_uid(), clampf(0.01 * Game.depth_mult(), 0.0, 0.05)))
		if randf() < 0.15:
			spawn_drop("item", m.position, 0, ItemDB.random_junk(Game.next_uid()))
		if not m.no_soul and not m.respawn and randf() < 0.25:   # (12-04) 물약 15% → 마물의 정수 25%
			spawn_drop("item", m.position, 0, ItemDB.make_mat("beast_essence", Game.next_uid()))
		if randf() < minf(0.15, 0.04 * sqrt(Game.depth_mult()) * (1.0 + 0.01 * Game.perk_val("gold"))) * fk:
			spawn_drop("item", m.position, 0, ItemDB.random_valuable(Game.next_uid(), Game.depth_mult()))
		if not m.no_soul and not m.respawn and randf() < minf(0.2, 0.08 * sqrt(Game.depth_mult())):
			spawn_drop("item", m.position, 0, ItemDB.make_mat("elite_core", Game.next_uid()))
		add_shake(0.2)
		return
	# (12-01 팀장님) 몬스터는 골드를 떨어뜨리지 않는다 — 골드는 상자·귀중품·잡동사니 판매로
	var ilvl := maxi(m.level, zone.floor_no)
	if m.is_boss:
		sfx.play("boss_roar", -2.0, 0.78)
		spawn_drop("item", m.position, 0, ItemDB.random_rune(2 if m.mega else 1, Game.next_uid()))
		# (12-01 하향) 장비 1/2개(고급 40%, 희귀 5/15% ×배율) · 물약 1 · 영혼 구슬 25% / 1개 · 정예의 핵 1/2 · 귀중품 50% / 1개
		for i in (2 if m.mega else 1):
			spawn_drop("item", m.position, 0, ItemDB.random_drop(ilvl + 1, 0.4, Game.next_uid(), clampf((0.15 if m.mega else 0.05) * Game.depth_mult(), 0.0, 0.5)))
		spawn_drop("item", m.position, 0, ItemDB.make_mat("beast_essence", Game.next_uid()))   # (12-04) 물약 1 → 마물의 정수 1
		if m.mega or randf() < minf(0.5, 0.25 * sqrt(Game.depth_mult())):
			spawn_drop("item", m.position, 0, ItemDB.make_orb(Game.next_uid()))
		for i in (2 if m.mega else 1):
			spawn_drop("item", m.position, 0, ItemDB.make_mat("elite_core", Game.next_uid()))
		if m.mega or randf() < 0.5:
			spawn_drop("item", m.position, 0, ItemDB.random_valuable(Game.next_uid(), Game.depth_mult() * 2.0))
		add_shake(0.5)
		Game.message.emit("%s를 쓰러뜨렸습니다!" % m.display_name(), Color(1.0, 0.85, 0.4))
		if zone is SpecialZone and (zone as SpecialZone).kind == "gate":
			# (12-02 23:41 팀장님) 5층 관문: 무덤지기를 쓰러뜨리면 6층 길이 열리고, 다음 출격부터 6층에서 바로 시작할 수 있다
			Game.raid["gate_open"] = true
			Game.p["gate5"] = true
			Game.message.emit("관문을 넘었습니다! 다음 출격부터 6층에서 바로 시작할 수 있습니다.", Color(1.0, 0.85, 0.4))
		if zone is DungeonZone:
			(zone as DungeonZone).on_boss_dead()
		Game.save()
		return
	# (12-01 대폭 하향) 일반 몬스터: 골드 없음 · 잡동사니 3% · 귀중품 0.3% · 혼령의 재 1.5% · 장비 0.4% ×배율 · 물약 1.5%
	if randf() < 0.03:
		spawn_drop("item", m.position, 0, ItemDB.random_junk(Game.next_uid()))
	if randf() < minf(0.02, 0.003 * sqrt(Game.depth_mult()) * (1.0 + 0.01 * Game.perk_val("gold"))) * fk:
		spawn_drop("item", m.position, 0, ItemDB.random_valuable(Game.next_uid(), Game.depth_mult()))
	if not m.no_soul and not m.respawn and randf() < Game.ash_chance():   # 혼령의 재: 1~3층 없음 · 4층 4.5% · 5층 6% · 6층부터 8% (12-03 00:51)
		spawn_drop("item", m.position, 0, ItemDB.make_mat("spirit_ash", Game.next_uid()))
	var item_chance := minf(0.03, 0.004 * Game.depth_mult()) * fk   # 장비는 주로 상자에서
	if randf() < item_chance:
		spawn_drop("item", m.position, 0, ItemDB.random_drop(ilvl, clampf((0.1 if zone.is_dark else 0.05) * Game.depth_mult(), 0.0, 0.4), Game.next_uid()))
	# (12-04 이슈 #36) 물약 1.5% → 혈빛 약초 4% · 생명의 이끼 2.5%
	if not m.no_soul and not m.respawn:
		if randf() < 0.04:
			spawn_drop("item", m.position, 0, ItemDB.make_mat("blood_herb", Game.next_uid()))
		if randf() < 0.025:
			spawn_drop("item", m.position, 0, ItemDB.make_mat("life_moss", Game.next_uid()))
	if m.respawn:
		respawns.append({"t": 40.0, "type": m.type_id, "level": m.level, "pos": m.home})

func open_rift(pos: Vector3) -> void:
	fx_ring(pos, 4.0, Color(0.75, 0.45, 1.0, 0.7), 0.5)
	add_shake(0.3)
	Game.message.emit("균열에서 보물이 쏟아집니다!", Color(0.82, 0.62, 1.0))
	for i in randi_range(1, 2):
		spawn_drop("item", pos, 0, ItemDB.random_drop(zone.floor_no + 1, 0.3, Game.next_uid()))
	if randf() < 0.5:
		spawn_drop("item", pos, 0, ItemDB.random_junk(Game.next_uid()))
	var hb := ItemDB.make_mat("blood_herb", Game.next_uid())   # (12-04) 물약 50% → 혈빛 약초 1~2개
	hb["n"] = randi_range(1, 2)
	spawn_drop("item", pos, 0, hb)
	if randf() < 0.3:
		spawn_drop("item", pos, 0, ItemDB.random_valuable(Game.next_uid(), Game.depth_mult() * 1.5))

func on_player_dead() -> void:
	sfx.play("death")
	music.sting("death", 7.5)
	if hud.modal_kind == "inventory":
		hud.close_modal()
	Game.message.emit("랜턴 불빛이 꺼져 갑니다…", Color(1.0, 0.5, 0.45))
	if Game.in_raid() and Game.skill("soul") > 0 and player:
		# 떠나지 않는 혼: 몸에서 푸른 빛이 번져 랜턴으로 모인다
		fx_ring(player.position, 2.2, Color(0.47, 0.71, 0.88, 0.55), 0.9)
		fx_ring(player.position, 1.1, Color(0.75, 0.9, 1.0, 0.6), 1.4)
	get_tree().create_timer(2.4, false).timeout.connect(_revive)

# ───────── 디버그 도구 (12-02 팀장님): 소환 · 미궁 특성 · 시험방. 디버그 패널(debug_panel.gd)이 부른다 ─────────
## 내 앞 d미터 (막혀 있으면 가까운 빈 자리, 그래도 없으면 내 자리)
func dbg_front(d: float, spread := 0.0) -> Vector3:
	var f := player.facing
	f.y = 0
	if f.length() < 0.1:
		f = Vector3(0, 0, 1)
	f = f.normalized()
	for tries in 24:
		var dd := maxf(0.8, d - 0.25 * float(tries / 6))
		var a := randf() * TAU
		var sp := player.position + f * dd + Vector3(sin(a), 0, cos(a)) * (spread + 0.3 * float(tries / 4))
		if zone.can_stand(sp, 0.4):
			return Vector3(sp.x, 0, sp.z)
	return player.position

func dbg_spawn(tid: String, n: int, elite: bool) -> int:
	if not Monster.TYPES.has(tid) or zone == null or player.dead:
		return 0
	if tid == "boss":
		n = 1
	for i in n:
		var m := spawn_monster(tid, floor_level(), dbg_front(3.0, 0.4 * float(mini(n, 6))), false, elite, true)
		m.state = "chase"
		m.hunt_t = 20.0
	Game.message.emit("[디버그] %s%s %d마리 소환" % ["정예 " if elite and tid != "boss" and tid != "spider" else "", String(Monster.TYPES[tid]["name"]), n], Color(0.6, 0.95, 0.7))
	return n

func dbg_trap(kind: String) -> void:
	if zone == null:
		return
	var pos := dbg_front(2.0)
	pos = Vector3(floorf(pos.x) + 0.5, 0, floorf(pos.z) + 0.5)
	var dir := player.position - pos
	dir.y = 0
	zone.add_trap(kind, pos, dir if dir.length() > 0.1 else Vector3(0, 0, 1))
	Game.message.emit("[디버그] 함정 설치: %s" % kind, Color(0.6, 0.95, 0.7))

func dbg_chest(tier: int) -> void:
	if zone == null:
		return
	var pos := dbg_front(2.0)
	zone.add_chest(Vector3(floorf(pos.x) + 0.5, 0, floorf(pos.z) + 0.5), tier)

## 덤불 3×3 (내 앞). 물은 한꺼번에 그리는 구조라 시험방에 미리 놓아 둔다
func dbg_bush() -> void:
	if zone == null:
		return
	var c := dbg_front(3.0)
	zone.bush_n += 1
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var x := int(floorf(c.x)) + dx
			var zc := int(floorf(c.z)) + dz
			if not zone.is_blocked(x, zc) and zone.bush_at(Vector3(x + 0.5, 0, zc + 0.5)) < 0:
				zone.set_terrain(x, zc, Zone.T_BUSH, Vector3.ZERO, zone.bush_n)

func dbg_mod(id: String) -> void:
	if not Game.in_raid():
		return
	var mods: Array = (Game.raid.get("mods", []) as Array).duplicate()
	if mods.has(id):
		mods.erase(id)
	else:
		mods.append(id)
	Game.raid["mods"] = mods
	Game.changed.emit()

func dbg_oil(sec: float) -> void:
	if Game.in_raid():
		Game.raid["oil"] = sec
		Game.changed.emit()

func dbg_depth(d: int) -> void:
	if Game.in_raid():
		Game.raid["depth"] = clampi(d, 1, 30)
		Game.changed.emit()

## 황혼의 안개를 지금 내 자리에 (특성이 꺼져 있으면 켠다)
func dbg_dusk_here() -> void:
	if not Game.in_raid() or zone == null or zone.zone_id != "dungeon":
		return
	if not Game.has_mod("dusk"):
		dbg_mod("dusk")
	_dusk_reset()
	dusk_at_pos = Vector3(floorf(player.position.x) + 0.5, 0, floorf(player.position.z) + 0.5)
	dusk_phase = "warn"
	dusk_t = DUSK_WARN
	_dusk_make_mist(dusk_at_pos)

func dbg_clear(what: String) -> int:
	var n := 0
	match what:
		"monsters":
			for m: Monster in zone.monsters.duplicate():
				if is_instance_valid(m):
					m.queue_free()
					n += 1
			zone.monsters.clear()
			attack_target = null
			hover = null
		"traps":
			for tr: Trap in zone.traps.duplicate():
				if is_instance_valid(tr):
					tr.queue_free()
					n += 1
			zone.traps.clear()
		"drops":
			for d in drops.duplicate():
				if is_instance_valid(d):
					(d as Node).queue_free()
					n += 1
			drops.clear()
	return n

func dbg_die() -> void:
	if player == null or player.dead:
		return
	var god := Game.debug_god
	Game.debug_god = false
	player.invuln = 0.0
	player.take_damage(Game.max_hp() * 50.0, null, false)
	Game.debug_god = god

## 이 층을 다시 만든다 (층을 만들 때 정해지는 특성 — 함정 지대·정예 소굴·보물 풍년 등 — 을 바로 보려고)
func dbg_rebuild() -> void:
	if not Game.in_raid() or player.dead:
		return
	goto_zone("test" if zone is TestZone else ("wilds" if zone is WildsZone else "dungeon"), floor_level())

## 시험방: 벽으로 둘러싼 빈 방. 시험 모드(저장 안 함)로 들어간다
func dbg_enter_test() -> bool:
	if player == null or player.dead:
		return false
	if Game.in_raid() and not Game.debug_test:
		Game.message.emit("[디버그] 시험방은 은신처에서 들어갈 수 있습니다. (진짜 출격 중에는 못 들어감)", Color(1, 0.6, 0.5))
		return false
	Game.debug_test_begin()
	Game.p["hp"] = Game.max_hp()
	Game.start_raid("dungeon", 840.0)
	Game.raid["mods"] = []
	Game.debug_oil_hold = true
	goto_zone("test", floor_level())
	player.rebuild_visual()
	Game.message.emit("[시험방] 여기서 한 일은 저장되지 않습니다. 끝내면 들어오기 전 그대로 돌아갑니다.", Color(0.6, 0.95, 0.7))
	return true

func dbg_exit_test() -> void:
	if not Game.debug_test:
		return
	Game.debug_test_end()
	Game.p["hp"] = Game.max_hp()
	goto_zone("village")
	player.rebuild_visual()
	Game.changed.emit()
	Game.message.emit("[시험방] 시험을 끝냈습니다. 들어오기 전 상태로 되돌렸습니다.", Color(0.6, 0.95, 0.7))

## 포기하고 탈출 (메뉴): 들고 간 것을 모두 잃고 보상 없이 은신처로
func give_up() -> void:
	if not Game.in_raid() or player.dead:
		return
	var r := Game.give_up_raid()
	Game.p["hp"] = Game.max_hp()
	goto_zone("village")
	player.rebuild_visual()
	Game.changed.emit()
	hud.show_dialog("출격 포기", "랜턴을 끄고 은신처로 돌아왔습니다.\n\n" + _souls_kept_text(r.get("souls_kept", [])) + "잃은 것\n· 장비와 가방 속 물건(금화 포함) %d개\n· 물약 %d개\n· 이번 판 영혼 %d\n· 이번 출격 경험치 전부 (포기라서 메인 경험치는 깎이지 않음)\n\n지킨 것: 창고(창고 금화 포함)" % [int(r.get("lost_items", 0)), int(r.get("lost_potions", 0)), int(r.get("lost_souls", 0))], [["확인", Callable()]])

## 죽거나 포기했을 때 랜턴에 남은 혼 안내 (없으면 빈 글)
func _souls_kept_text(kept: Array) -> String:
	if kept.is_empty():
		return ""
	return "랜턴에 남은 혼 %d개 (낀 자리에 그대로 · 능력 꺼짐)\n· %s\n→ 은신처 모르칸의 「혼 되살리기」로 원래 물건으로 되돌리세요.\n\n" % [kept.size(), "\n· ".join(kept)]

func _revive() -> void:
	var r := {}
	var was_raid := Game.in_raid()
	if was_raid:
		r = Game.die_in_raid()
	Game.p["hp"] = Game.max_hp()
	goto_zone("village")
	player.rebuild_visual()
	Game.changed.emit()
	if was_raid:
		var kept: Array = r.get("souls_kept", [])
		for kn: String in kept:
			Game.message.emit("%s이 랜턴에 남았습니다." % kn, ItemDB.SOUL_COLOR.lightened(0.2))
		hud.show_dialog("출격 실패", "등불 신전에서 다시 눈을 떴습니다.\n\n" + _souls_kept_text(kept) + "잃은 것\n· 장비와 가방 속 물건(금화 포함) %d개\n· 물약 %d개\n· 이번 판 영혼 %d (새긴 각인과 확정된 영혼은 그대로)\n· 이번 출격 경험치 전부 + 메인 경험치 %d\n\n지킨 것: 창고(창고 금화 포함) · 부위 영혼\n잡화점에서 초심자 장비를 사 입고 다시 나가세요." % [int(r.get("lost_items", 0)), int(r.get("lost_potions", 0)), int(r.get("lost_souls", 0)), int(r.get("lost_exp", 0))], [["확인", Callable()]])

func _on_run_level_up(lv: int) -> void:
	if player:
		sfx.play("levelup")
		fx_ring(player.position, 2.6, Color(1.0, 0.85, 0.4, 0.7), 0.45)
		add_floater(player.position + Vector3(0, 2.2, 0), "미궁 레벨 %d!" % lv, Color(1.0, 0.88, 0.45), true)

## 함정 피해 배율 (함정 감각)
func trap_mult() -> float:
	return 1.0 - 0.01 * Game.perk_val("trapwise")

func spawn_arrow(pos: Vector3, dir: Vector3, dmg: float, who: Monster, trap := false) -> void:
	var a := Arrow.new()
	zone.add_child(a)
	a.setup(self, zone, pos, dir, dmg, who, trap)

## 보이지 않는 자리 찾기: 플레이어에게서 d0~d1 떨어지고, 지금 시야에 안 들어오는 곳
func hidden_spot(d0: float, d1: float, need_path := true) -> Vector3:
	for i in 40:
		var a := randf() * TAU
		var sp := player.position + Vector3(sin(a), 0, cos(a)) * randf_range(d0, d1)
		sp = Vector3(floorf(sp.x) + 0.5, 0, floorf(sp.z) + 0.5)
		if not zone.can_stand(sp, 0.45) or can_see(sp, 0.2):
			continue
		# 몬스터는 곧장 달려오므로, 사이에 벽이 없는 사각(등 뒤·시야각 밖)을 고른다
		if need_path and not zone.line_clear(sp, player.position, 0.3):
			continue
		return sp
	return Vector3.INF

func _pounce(m: Monster, burst: float) -> void:
	m.state = "chase"
	m.burst_t = burst
	m.hunt_t = 12.0
	m.cd = 0.35

## 매복: 금 간 바닥 근처를 지나면 몬스터가 등 뒤·사각에서 튀어나와 덮친다
func _ambush_tick(delta: float) -> void:
	if not Game.in_raid() or player.dead or zone.zone_id == "village":
		return
	for ab: Dictionary in zone.ambushes:
		if bool(ab["done"]) or (ab["pos"] as Vector3).distance_to(player.position) > 3.6:
			continue
		ab["done"] = true
		var made := 0
		for k in int(ab["n"]):
			var sp := hidden_spot(2.4, 5.0)
			if sp == Vector3.INF:
				sp = (ab["pos"] as Vector3)
			var m := spawn_monster(["rat", "thief", "skeleton"][randi() % 3] if zone.floor_no >= 2 else ["rat", "skeleton"][randi() % 2], zone.floor_no, sp, false)
			_pounce(m, 1.6)
			fx_ring(sp, 1.4, Color(0.5, 0.3, 0.7, 0.7), 0.35)
			made += 1
		if made > 0:
			sfx.play("ambush")
			add_shake(0.22)
			add_floater(player.position + Vector3(0, 2.3, 0), "매복이다!", Color(1.0, 0.5, 0.4), true)
	# 가끔 등 뒤에서 조용히 쫓아오는 놈들 (보이지 않는 곳에서 생긴다). 미궁 본 층에서만
	if zone.zone_id != "dungeon":
		return
	if zone is DungeonZone and (zone as DungeonZone).f1_new():
		return   # (12-04) 새 1층: 몰래 쫓아오는 놈 없음 (고블린 소수 정예만)
	hunt_spawn_t -= delta
	if hunt_spawn_t <= 0.0:
		hunt_spawn_t = randf_range(38.0, 62.0)
		if zone.monsters.size() < 90:
			for k in randi_range(1, 2):
				var sp2 := hidden_spot(7.0, 11.0)
				if sp2 != Vector3.INF:
					var types := ["skeleton", "thief", "archer"] if zone.floor_no >= 2 else ["rat", "skeleton"]
					if randf() < 0.5:
						# 그림자 추적자: 내가 안 보고 있을 때만 다가온다. 쳐다보면 멈춘다
						var st := spawn_monster("thief", zone.floor_no, sp2, false)
						st.make_stalker()
					else:
						var m2 := spawn_monster(types[randi() % types.size()], zone.floor_no, sp2, false)
						_pounce(m2, 0.0)
var hunt_spawn_t := 30.0

## 경보 문양: 주변 몬스터가 전부 몰려온다
func alarm_at(pos: Vector3) -> void:
	sfx.play("alarm")
	add_shake(0.3)
	fx_ring(pos, 5.0, Color(1.0, 0.3, 0.25, 0.6), 0.5)
	Game.message.emit("경보가 울렸다! 주변 몬스터가 몰려옵니다.", Color(1.0, 0.45, 0.4))
	for m: Monster in zone.monsters:
		if m.position.distance_to(pos) < 24.0 and not m.is_boss:
			_pounce(m, 0.0)
	for k in 2:
		var sp := hidden_spot(6.0, 10.0)
		if sp != Vector3.INF:
			_pounce(spawn_monster("skeleton", zone.floor_no, sp, false), 0.0)

## 폭발 통: 내 공격이 닿으면 불이 붙는다
func _hit_barrels(origin: Vector3, rng: float) -> void:
	for tr: Trap in zone.traps:
		if tr.kind == "barrel" and Vector2(tr.position.x - origin.x, tr.position.z - origin.z).length() <= rng + 0.5:
			tr.ignite()

func _on_level_up(_lv: int) -> void:
	if player:
		player.refresh_light()
		sfx.play("levelup")
		fx_sparks(player.position + Vector3(0, 1.0, 0), Vector3.ZERO, 14, Color(0.55, 0.85, 1.0), 3.0, -4.0, 0.9)
		fx_ring(player.position, 3.0, Color(0.55, 0.85, 1.0, 0.7), 0.5)

func use_return_scroll() -> void:
	if Game.in_raid():
		Game.message.emit("출격 중에는 탈출구로만 나갈 수 있습니다.", Color(1, 0.6, 0.5))
		return
	if int(Game.p["scrolls"]) <= 0:
		Game.message.emit("귀환 주문서가 없습니다.", Color(1, 0.6, 0.5))
		return
	Game.p["scrolls"] = int(Game.p["scrolls"]) - 1
	goto_zone("village")
	Game.message.emit("귀환 주문서를 사용했습니다.", Color(0.75, 0.85, 1.0))

func fx_slash(pos: Vector3, dir: Vector3, radius: float, angle: float, c: Color, side := 1.0, heavy := false) -> void:
	# 바닥의 범위 표시(옅게)
	var n := Art.fan(radius, minf(angle, 360.0), Color(c.r, c.g, c.b, c.a * 0.22))
	n.position = pos + Vector3(0, 0.08, 0)
	n.rotation.y = atan2(dir.x, dir.z)
	zone.add_child(n)
	fxs.append({"node": n, "t": 0.0, "dur": 0.16, "grow": false, "a": c.a * 0.22})
	# 허리 높이에서 휘둘러지는 칼자국
	var base := atan2(dir.x, dir.z)
	var sweep := deg_to_rad(70.0 if not heavy else 95.0) * side
	if angle > 300.0:
		sweep = TAU * 0.6
	var arc := Art.arc(radius * 0.98, radius * (0.42 if heavy else 0.3), minf(angle, 340.0) * 0.8, c)
	arc.position = pos + Vector3(0, 0.95, 0)
	zone.add_child(arc)
	fxs.append({"node": arc, "t": 0.0, "dur": 0.2 if heavy else 0.15, "grow": false, "a": c.a, "s0": 0.82, "s1": 1.08, "r0": base + sweep * 0.5, "r1": base - sweep * 0.5})
	if angle > 300.0:
		(arc.material_override as StandardMaterial3D).albedo_color.a = c.a * 0.55
		fxs[fxs.size() - 1]["a"] = c.a * 0.55
		return
	var arc2 := Art.arc(radius * 0.8, radius * 0.14, minf(angle, 340.0) * 0.6, Color(1, 1, 1, c.a))
	arc2.position = pos + Vector3(0, 1.0, 0)
	zone.add_child(arc2)
	fxs.append({"node": arc2, "t": 0.0, "dur": 0.12, "grow": false, "a": c.a, "s0": 0.9, "s1": 1.12, "r0": base + sweep * 0.5, "r1": base - sweep * 0.5})

## 강철 거미의 레이저: 붉은 빛줄기가 잠깐 번쩍이고 가늘어지며 사라진다
func fx_laser(from: Vector3, dir: Vector3, length: float) -> void:
	for spec: Array in [[0.34, Color(1.0, 0.15, 0.08, 0.5)], [0.12, Color(1.0, 0.85, 0.7, 0.95)]]:
		var b := Art.box(Vector3(float(spec[0]), float(spec[0]), length), spec[1], 3.0)
		b.material_override = Art.glow_mat(spec[1])
		b.position = from + dir * (length * 0.5)
		b.rotation.y = atan2(dir.x, dir.z)
		zone.add_child(b)
		var tw := create_tween()
		tw.tween_property(b, "scale", Vector3(0.05, 0.05, 1.0), 0.28).set_delay(0.08)
		tw.tween_callback(b.queue_free)
	fx_sparks(from + dir * length, -dir, 10, Color(1.0, 0.5, 0.3), 5.0)

func fx_ring(pos: Vector3, radius: float, c: Color, dur: float) -> void:
	# (12-04 렉 줄이기) 반지름 1짜리 원 모양 하나를 같이 쓰고 크기만 바꾼다
	var n := MeshInstance3D.new()
	n.mesh = Art.unit_fan(360.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = pos + Vector3(0, 0.1, 0)
	n.scale = Vector3(radius * 0.35, 1, radius * 0.35)
	zone.add_child(n)
	fxs.append({"node": n, "t": 0.0, "dur": dur, "grow": true, "a": c.a, "rad": radius})

func add_floater(pos: Vector3, text: String, c: Color, big: bool) -> void:
	floaters.append({"pos": pos, "text": text, "color": c, "t": 0.0, "big": big})

func add_shake(v: float) -> void:
	if bool(Game.settings.get("shake", true)):
		shake = maxf(shake, v)

func world_to_screen(p: Vector3) -> Vector2:
	return cam.unproject_position(p) * float(SHRINK) / px_k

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
	# 순간 멈춤(타격감)·느린 화면(보스 처치)
	var now := Time.get_ticks_msec()
	_spark_budget = SPARK_PER_FRAME
	if now < hitstop_until:
		Engine.time_scale = HITSTOP_SCALE
	elif now < slowmo_until:
		Engine.time_scale = 0.3
	else:
		Engine.time_scale = 1.0
	hurt_flash = maxf(0.0, hurt_flash - delta * 2.6)
	var _t := Time.get_ticks_usec()
	_raid_tick(delta)
	_step_tick()
	if Perf.on: Perf.add("m_raid", Time.get_ticks_usec() - _t); _t = Time.get_ticks_usec()
	_vision_tick(delta)
	_dark_tick(delta)
	if Perf.on: Perf.add("m_vision", Time.get_ticks_usec() - _t); _t = Time.get_ticks_usec()
	_chan_tick(delta)
	_ambush_tick(delta)
	if Perf.on: Perf.add("m_ambush", Time.get_ticks_usec() - _t); _t = Time.get_ticks_usec()
	marker_t += delta
	_update_intent()
	# 카메라
	cam_target = cam_target.lerp(player.position + zone.cam_bias, minf(1.0, delta * 8.0))
	cam_kick = cam_kick.lerp(Vector3.ZERO, minf(1.0, delta * 11.0))
	if cam_kick.length() > 0.6:
		cam_kick = cam_kick.normalized() * 0.6
	var off := Vector3.ZERO
	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 1.9)
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.55
	cam.position = cam_target + cam_kick + Vector3(0, 0.8, 0) + cam.basis.z * CAM_DIST + cam.basis * off
	# 불꽃 조각
	for sp: Dictionary in sparks.duplicate():
		var sn: MeshInstance3D = sp["node"]
		if not is_instance_valid(sn):
			sparks.erase(sp)
			continue
		sp["t"] = float(sp["t"]) + delta
		var sv2: Vector3 = sp["vel"]
		sv2.y -= float(sp["grav"]) * delta
		if float(sp["grav"]) > 0.0:
			sv2.x *= 1.0 - minf(1.0, delta * 3.0)
			sv2.z *= 1.0 - minf(1.0, delta * 3.0)
		sp["vel"] = sv2
		sn.position += sv2 * delta
		if sn.position.y < 0.05 and float(sp["grav"]) > 0.0:
			sn.position.y = 0.05
			sv2.y = absf(sv2.y) * 0.35
			sp["vel"] = sv2
		var sk := float(sp["t"]) / float(sp["dur"])
		var ss := maxf(0.0, 1.0 - sk * sk) * float(sp.get("sz", 1.0))
		sn.scale = Vector3(ss, ss, ss)
		if sk >= 1.0:
			sparks.erase(sp)
			_spark_put(sn)
	# 효과
	for f: Dictionary in fxs.duplicate():
		var node: MeshInstance3D = f["node"]
		if not is_instance_valid(node):
			fxs.erase(f)
			continue
		f["t"] = float(f["t"]) + delta
		var k := clampf(float(f["t"]) / float(f["dur"]), 0.0, 1.0)
		var m: StandardMaterial3D = node.material_override
		m.albedo_color.a = float(f["a"]) * (1.0 - k * k)
		if f.has("s0"):
			var e := 1.0 - (1.0 - k) * (1.0 - k)
			var sc := lerpf(float(f["s0"]), float(f["s1"]), e)
			node.scale = Vector3(sc, sc, sc) if f.has("uniform") else Vector3(sc, 1, sc)
		if f.has("streak"):
			var ln := float(f["len"]) * (0.4 + 0.6 * k)
			var th := 0.09 * (1.0 - k)
			node.scale = Vector3(ln, th, 1) if int(f["streak"]) == 0 else Vector3(th, ln, 1)
		if f.has("r0"):
			node.rotation.y = lerpf(float(f["r0"]), float(f["r1"]), 1.0 - (1.0 - k) * (1.0 - k))
		if bool(f["grow"]):
			var s := lerpf(0.35, 1.0, k) * float(f.get("rad", 1.0))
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
			var dd := d.position.distance_to(player.position)
			if d.hold:
				if dd > 2.6:
					d.hold = false
			elif dd < 1.5:
				_pickup(d)
	# 재등장 (들판)
	for r: Dictionary in respawns.duplicate():
		r["t"] = float(r["t"]) - delta
		if float(r["t"]) <= 0.0 and float(r["t"]) > -999.0 and (r["pos"] as Vector3).distance_to(player.position) > 9.0:
			respawns.erase(r)
			spawn_monster(r["type"], int(r["level"]), r["pos"], true)

func _pickup(d: Drop) -> void:
	match d.kind:
		"gold":
			# (12-04) 금화는 가방에 들어간다. 자리가 없으면 남은 만큼 바닥에 둔다
			var g := Game.raid_gold(d.amount) if Game.in_raid() and not d.hold_scaled else d.amount
			var left := Game.give_gold(g, ["bag"])
			if left >= g:
				if Time.get_ticks_msec() - full_msg_ms > 2500:
					full_msg_ms = Time.get_ticks_msec()
					Game.message.emit("가방에 금화를 넣을 자리가 없습니다.", Color(1, 0.6, 0.5))
				d.amount = left
				d.hold_scaled = true
				return
			sfx.play("coin", -5.0)
			add_floater(d.position + Vector3(0, 0.8, 0), "+%d 금화" % (g - left), Color(1.0, 0.85, 0.35), false)
			if left > 0:
				d.amount = left
				d.hold_scaled = true
				return
		"item":
			var it: Dictionary = d.item
			var eq: Dictionary = Game.p["equip"]
			var free_slot := ""
			if ItemDB.is_rune(it):
				# 룬 판에 빈자리가 있으면 바로 낀다
				if Game.find_spot_rot(Game._list("rune"), it, ItemDB.RUNE_DIMS).x >= 0:
					free_slot = "rune"
			elif ItemDB.SLOTS.has(String(it["slot"])) and not eq.has(it["slot"]):
				free_slot = String(it["slot"])
			if free_slot == "rune":
				Game._place("rune", it)
				Game.changed.emit()
				Game.message.emit("%s 획득 · 룬 판에 바로 꼈습니다." % ItemDB.title(it), ItemDB.color(it))
			elif free_slot != "":
				eq[free_slot] = it
				Game.changed.emit()
				Game.message.emit("%s 획득 · 바로 장착했습니다." % ItemDB.title(it), ItemDB.color(it))
			elif not Game.has_room(it):
				# 가방에 자리가 없으면 바닥에 둔다 (알림은 가끔만)
				if Time.get_ticks_msec() - full_msg_ms > 2500:
					full_msg_ms = Time.get_ticks_msec()
					Game.message.emit("가방에 자리가 없습니다. (B: 칸 정리·버리기)", Color(1, 0.6, 0.5))
				return
			elif Game.add_item(it):
				if ItemDB.is_orb(it):
					Game.message.emit("영혼 구슬 획득! 가지고 탈출하면 모르칸이 랜턴 7단계부터 씁니다.", ItemDB.ORB_COLOR)
				else:
					Game.message.emit("%s 획득" % ItemDB.title(it), ItemDB.color(it))
			else:
				return
			sfx.play("pickup", -2.0)
			if Game.in_raid():
				Game.raid["items"] = int(Game.raid.get("items", 0)) + 1
				if ItemDB.is_valuable(it) and not ItemDB.is_junk(it):
					Game.raid["valuables"] = int(Game.raid.get("valuables", 0)) + 1
	drops.erase(d)
	d.queue_free()

# ───────── 마우스 조작(PC): 찍은 곳으로 이동, 몬스터를 찍으면 따라가 공격 ─────────
func mouse_ground() -> Vector3:
	var mp := get_viewport().get_mouse_position() / float(SHRINK) * px_k
	var o := cam.project_ray_origin(mp)
	var d := cam.project_ray_normal(mp)
	if absf(d.y) < 0.001:
		return player.position
	var g := o + d * (-o.y / d.y)
	g.y = 0
	return g

func pick_monster(screen_pos: Vector2) -> Monster:
	var best: Monster = null
	var bd := 1e9
	for m: Monster in zone.monsters:
		if not m.visible:
			continue
		var s: float = m.vis.base_s
		var sp := world_to_screen(m.position + Vector3(0, 0.75 * s, 0))
		var d := sp.distance_to(screen_pos)
		if d < 34.0 + 30.0 * s and d < bd:
			bd = d
			best = m
	return best

## 스페이스 공격 대상: 내 기본 사거리(근접 1.55m · 마법사 6.8m) 안, 보이는 몬스터 중 가장 가까운 것
func _space_target() -> Monster:
	var best: Monster = null
	var bd := player.reach() + 0.05
	for m: Monster in zone.monsters:
		if m.dead:
			continue
		var d := m.position.distance_to(player.position) - m.radius
		if d <= bd and can_see(m.position) and zone.line_clear(player.position, m.position, 0.05):
			bd = d
			best = m
	return best

func _valid_target() -> bool:
	return attack_target != null and is_instance_valid(attack_target) and not attack_target.dead

func _world_click(screen_pos: Vector2, fresh: bool) -> void:
	var m := pick_monster(screen_pos) if fresh else null
	pending_interact = {}
	if m:
		attack_target = m
		move_path.clear()
		world_hold = false
		return
	attack_target = null
	var g := mouse_ground()
	for it: Dictionary in zone.interactables:
		if (it["pos"] as Vector3).distance_to(g) < 1.4:
			pending_interact = it
			g = it["pos"]
			break
	move_path = zone.find_path(player.position, g, Player.RADIUS)
	if fresh and not move_path.is_empty():
		marker_pos = move_path[move_path.size() - 1]
		marker_t = 0.0

func _follow(path: Array) -> Vector2:
	while not path.is_empty():
		var d: Vector3 = path[0] - player.position
		d.y = 0
		if d.length() < 0.2:
			path.pop_front()
			continue
		return Vector2(d.x, d.z).normalized()
	return Vector2.ZERO

func _path_dir() -> Vector2:
	return _follow(move_path)

func _unhandled_input(event: InputEvent) -> void:
	if player == null or zone == null or not hud.pc_mode or hud.has_modal() or player.dead or hud.map_open:
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_wheel_zoom(mb.button_index == MOUSE_BUTTON_WHEEL_UP)
		get_viewport().set_input_as_handled()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
		return
	if hud.point_on_button(mb.position):
		return
	if pending_cast >= 0:
		# 일반 시전: 왼쪽 클릭 = 시전 · 오른쪽 클릭 = 취소
		if mb.button_index == MOUSE_BUTTON_LEFT:
			player.intent["skill"] = pending_cast
		pending_cast = -1
		world_hold = false
		get_viewport().set_input_as_handled()
		return
	world_hold = true
	last_hold_ms = Time.get_ticks_msec()
	_world_click(mb.position, true)

## (임시, 이슈 #33 아르켄 확인용) 마우스 휠로 화면 확대·축소. 휠 위 = 확대. 기본 12.5 기준 0.35배 ~ 1.4배
const CAM_SIZE := 12.5
var cam_zoom := 1.0
var _zoom_tw: Tween
func _wheel_zoom(zoom_in: bool) -> void:
	cam_zoom = clampf(cam_zoom * (0.88 if zoom_in else 1.0 / 0.88), 0.35, 1.0)   # (12-05 팀장님) 기본이 가장 멀리 본 것
	if _zoom_tw and _zoom_tw.is_valid():
		_zoom_tw.kill()
	_zoom_tw = create_tween()
	_zoom_tw.tween_property(cam, "size", CAM_SIZE * cam_zoom, 0.12)

func _update_intent() -> void:
	var it: Dictionary = player.intent
	it["aim"] = Vector3.ZERO
	it["aim_atk"] = Vector3.ZERO
	it["aim_pt_ok"] = false
	if hud.has_modal():
		it["move"] = Vector2.ZERO
		it["attack"] = false
		it["block"] = false
		world_hold = false
		return
	var pc: bool = hud.pc_mode
	var mv: Vector2 = hud.touch_move
	var attack: bool = hud.attack_held or Input.is_physical_key_pressed(KEY_J)
	var block := false   # 방어는 없앴다 (2026-12-01)
	var manual := false
	var now := Time.get_ticks_msec()
	# 방향키 이동(찍어 둔 이동은 취소)
	if mv.length() < 0.1:
		var kx := float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT))
		var kz := float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP))
		mv = Vector2(kx, kz)
		if mv.length() > 1.0:
			mv = mv.normalized()
	if mv.length() >= 0.1:
		mv = mv.rotated(-deg_to_rad(CAM_YAW))   # 화면 기준 방향 → 세계 방향
		move_path.clear()
		attack_target = null
		pending_interact = {}
		manual = true
	if pc and not player.dead:
		var mg := mouse_ground()
		var to_m := mg - player.position
		to_m.y = 0
		var aim := to_m.normalized() if to_m.length() > 0.2 else player.facing
		it["aim_pt"] = mg   # 마우스가 가리키는 땅 (마법사 순간이동·마법진)
		it["aim_pt_ok"] = true
		hover = pick_monster(get_viewport().get_mouse_position())
		# 누르고 있으면 계속 따라온다
		var held := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if not held:
			world_hold = false
		elif world_hold and now - last_hold_ms > 120:
			last_hold_ms = now
			_world_click(get_viewport().get_mouse_position(), false)
		if Input.is_physical_key_pressed(KEY_A):
			# (12-04 팀장님) 기본 공격을 다시 A로 (12-02 전 방식): 마우스 쪽으로 친다. 스페이스는 구르기
			attack = true
			move_path.clear()
			attack_target = null
			it["aim_atk"] = aim
			manual = true
		if block:
			move_path.clear()
			manual = true
		if _valid_target():
			manual = true
			var d := attack_target.position - player.position
			d.y = 0
			var dist := d.length() - attack_target.radius
			if dist > player.reach() or (player.is_mage() and not zone.line_clear(player.position, attack_target.position, 0.05)):
				if now - last_repath_ms > 200 or move_path.is_empty():
					last_repath_ms = now
					move_path = zone.find_path(player.position, attack_target.position, Player.RADIUS)
				if mv.length() < 0.1:
					mv = _path_dir()
			else:
				move_path.clear()
				attack = true
				it["aim_atk"] = d.normalized() if d.length() > 0.05 else aim
		else:
			attack_target = null
			if not move_path.is_empty() and mv.length() < 0.1:
				manual = true
				mv = _path_dir()
		if not pending_interact.is_empty():
			var ip: Vector3 = pending_interact["pos"]
			if player.position.distance_to(ip) <= float(pending_interact["radius"]):
				move_path.clear()
				mv = Vector2.ZERO
				hud.cur_interact = pending_interact
				pending_interact = {}
				hud.do_interact()
				return
		it["aim"] = aim
	if mv.length() < 0.1 and not attack and not block and not manual and ((auto_hunt and zone.allow_auto) or test_auto) and not player.dead:
		it["aim"] = Vector3.ZERO
		var m := nearest_monster(player.position, 28.0)
		if m:
			var d2 := m.position - player.position
			d2.y = 0
			var dist2 := d2.length() - m.radius
			if dist2 > player.reach() - 0.05 or (player.is_mage() and not zone.line_clear(player.position, m.position, 0.05)):
				if now - last_repath_ms > 250 or auto_path.is_empty():
					last_repath_ms = now
					auto_path = zone.find_path(player.position, m.position, Player.RADIUS)
				mv = _follow(auto_path)
			else:
				attack = true
				for i in ([3, 1, 0, 2] if player.is_mage() else [0, 1, 2, 3]):
					if player.auto_skill_ok(i, dist2):
						it["skill"] = i
						if player.is_mage():
							# 마법진은 적 발밑에, 균열은 적 반대쪽으로
							it["aim"] = d2.normalized()
							it["aim_pt"] = m.position if i != 2 else player.position - d2.normalized() * 6.0
							it["aim_pt_ok"] = true
						break
				if player.orbs >= 3.0:
					it["awaken"] = true
		if float(Game.p["hp"]) < Game.max_hp() * 0.4:
			it["potion"] = true
	it["move"] = mv
	it["attack"] = attack
	it["block"] = block

# ───────── 기술 시전 방식 (12-03 팀장님): 즉시 시전(기본) · 일반 시전(범위를 보고 클릭) ─────────
## 일반 시전에서 범위를 보여 주는 중인 기술 칸 (-1 = 없음)
var pending_cast := -1

## 조준이 필요한 기술인가: 마법사는 넷 다, 검사는 강타·방패 돌진만
func cast_aimed(i: int) -> bool:
	return true if player.is_mage() else i <= 1

func normal_cast_on() -> bool:
	return hud.pc_mode and bool(Game.settings.get("normal_cast", false))

func _skill_key(i: int) -> void:
	if not normal_cast_on() or not cast_aimed(i) or player.dead:
		player.intent["skill"] = i
		return
	if pending_cast == i or float(player.skill_cd[i]) > 0.0:
		pending_cast = -1
		player.intent["skill"] = i   # 같은 키 한 번 더 = 시전 (대기 중이면 평소처럼 「아직」 안내)
		return
	pending_cast = i

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or player == null or hud.has_modal():
		return
	match k.physical_keycode:
		KEY_Q: _skill_key(0)
		KEY_W: _skill_key(1)
		KEY_E: _skill_key(2)
		KEY_R: _skill_key(3)
		KEY_D: player.intent["awaken"] = true
		KEY_1: player.intent["potion"] = true
		KEY_SPACE: player.intent["roll"] = true   # (12-04 팀장님) 구르기
		KEY_2: Game.cycle_potion_sel()   # (12-04) 하급·중급 바꾸기
		KEY_F: hud.do_interact()
		KEY_S:
			move_path.clear()
			attack_target = null
			pending_interact = {}
		KEY_B, KEY_I, KEY_TAB: hud.show_inventory()
		KEY_U: hud.show_equipment()
		KEY_F1: hud.show_guide = not hud.show_guide
		KEY_K: hud.show_job_skills()
		KEY_L: hud.show_lantern("", true)   # 소울 랜턴 보기 (강화는 모르칸에게서만)
		KEY_M: hud.toggle_map()
		KEY_C: hud.open_perk_choice()
		KEY_ESCAPE:
			if pending_cast >= 0:
				pending_cast = -1   # 일반 시전: 범위 표시 취소
			elif hud.map_open:
				hud.toggle_map()
			else:
				hud.show_menu()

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

func _key(kc: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = kc
	ev.keycode = kc
	ev.pressed = true
	hud._input(ev)

## 이번 보완(능력 선택창·시야·잠복꾼·추적자·복리 능력·K 설명·보상 배율·귀중품) 점검
func _updtest() -> void:
	Game.lantern_sure = true
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.5)
	# ── 복리 능력
	var line := ""
	for n in [1, 3, 5, 10]:
		line += " gloves%d=%.1f%% armor%d=%.0f%% ring%d=%.1f%%" % [n, Game.lantern_value_at("gloves", n), n, Game.lantern_value_at("armor", n), n, Game.lantern_value_at("ring", n)]
	print("T skills", line, " | oil5=", Game.skill_value_at("oil", 5))
	Game.p["level"] = 12
	for i in 5:
		Game.skill_up("oil")
	print("T skills oil rank=", Game.skill("oil"), " oil=", Game.skill_val("oil"))
	hud.show_skills()
	await _wait(0.3)
	await _shot("u1_skills")
	Game.skill_reset()
	Game.p["level"] = 1
	hud.close_modal()
	# ── 보상 배율 고르기 화면
	Game.p["risk_i"] = 2
	ask_raid("dungeon")
	await _wait(0.5)
	await _shot("u2_pick_risk")
	hud.close_modal()
	# ── 배율별 몬스터 세기·상자 등급·귀중품
	for ri in [0, 3]:
		Game.p["risk_i"] = ri
		start_raid("dungeon")
		hud.close_modal()
		Game.raid["mods"] = []
		var dz := zone as DungeonZone
		var vc := 0
		var vv := 0
		var tot := 0
		for k in 300:
			for it: Dictionary in roll_chest(Vector3(1, 0, 1), k % 3):
				tot += 1
				if ItemDB.is_valuable(it):
					vc += 1
					vv += ItemDB.sell_price(it)
		print("T risk ", Game.raid["risk_name"], " x", Game.risk(), " power=", snappedf(Game.depth_power(), 0.01), " ", _mon_stats(), " tier ", _tier_stats(dz), " chest_valuables=", vc, "/300 avg_value=", vv / maxi(1, vc), " lurkers=", dz.lurker_count)
		Game.raid["gold"] = 0
		Game.p["pot_lo"] = 3
		extract()
		hud.close_modal()
	Game.p["risk_i"] = 0
	# ── 귀중품: 가방에 넣고 팔기
	for sb: Dictionary in (Game.p["bag"] as Array).duplicate():
		Game.discard(int(sb["uid"]))
	for i in 5:
		Game.add_item(ItemDB.random_valuable(Game.next_uid(), 3.0))
	var eqok := true
	for vb: Dictionary in Game.p["bag"]:
		eqok = eqok and not Game.equip(int(vb["uid"]))
	hud.show_inventory()
	await _wait(0.3)
	if (Game.p["bag"] as Array).size() > 0:
		hud._select_item(int(Game.p["bag"][0]["uid"]), "bag")
		await _wait(0.2)
	await _shot("u3_bag_valuables")
	hud.close_modal()
	var g0 := Game.gold()
	var expect := 0
	hud._shop_sell_open()
	for vb2: Dictionary in (Game.p["bag"] as Array).duplicate():
		expect += ItemDB.sell_price(vb2)
		hud._quick(int(vb2["uid"]), "bag")
	await _wait(0.2)
	await _shot("u4_sell_valuables")
	hud._sell_all()
	print("T valuables cannot_equip=", eqok, " sold +", Game.gold() - g0, " expect=", expect, " bag=", (Game.p["bag"] as Array).size())
	hud.close_modal()
	# ── 출격: 시야·잠복꾼·추적자·능력 선택창
	start_raid("dungeon")
	hud.close_modal()
	Game.raid["mods"] = []
	player.invuln = 99.0
	var dz2 := zone as DungeonZone
	var lurkers: Array = []
	for m: Monster in zone.monsters:
		if m.lurker:
			lurkers.append(m)
	var amb := zone.ambushes.size()
	print("T lurkers=", lurkers.size(), " ambush_spots=", amb, " turns=", dz2.turns.size())
	# K 설명창
	_key_unhandled(KEY_K)
	await _wait(0.3)
	await _shot("u5_job_skills")
	print("T K modal=", hud.modal_kind)
	_key_unhandled(KEY_K)
	print("T K again modal=", hud.modal_kind)
	# 시야 화면
	test_look = Vector3(1, 0, 0)
	await _wait(0.8)
	await _shot("u6_vision120")
	# 잠복꾼: 모퉁이 뒤에서 걸어 들어가 본다
	var sprung := 0
	var tried := 0
	for lm: Monster in lurkers:
		if tried >= 4 or not is_instance_valid(lm):
			break
		# 잠복꾼에게서 6~9칸 떨어져 있고 벽에 가려 안 보이지만 걸어서 갈 수 있는 자리
		var start := Vector3.INF
		for a in 64:
			var ang := TAU * float(a) / 64.0
			for rr: float in [7.0, 8.0, 6.0, 9.0]:
				var c := lm.position + Vector3(sin(ang), 0, cos(ang)) * rr
				c = Vector3(floorf(c.x) + 0.5, 0, floorf(c.z) + 0.5)
				if zone.can_stand(c, 0.45) and not zone.line_clear(c, lm.position, 0.05):
					var pth := zone.find_path(c, lm.position, Player.RADIUS)
					if pth.size() > 0 and pth.size() < 6:
						start = c
						break
			if start != Vector3.INF:
				break
		if start == Vector3.INF:
			continue
		tried += 1
		player.position = start
		cam_target = start
		await _wait(0.4)
		var seen_far := lm.visible
		move_path = zone.find_path(player.position, lm.position, Player.RADIUS)
		var t0 := 0.0
		var spring_d := -1.0
		while t0 < 6.0:
			test_look = (lm.position - player.position).normalized() if (lm.position - player.position).length() > 0.1 else test_look
			await _wait(0.05)
			t0 += 0.05
			if lm.state != "lurk":
				spring_d = lm.position.distance_to(player.position)
				break
		if spring_d >= 0.0:
			sprung += 1
			move_path.clear()
			if sprung == 1:
				await _wait(0.12)
				await _shot("u7_lurker_spring")
		print("T lurker ", tried, " hidden_from_start=", not seen_far, " sprung_at=", snappedf(spring_d, 0.1), " state=", lm.state, " quick=", lm.quick_first, " end_dist=", snappedf(lm.position.distance_to(player.position), 0.1), " los=", zone.line_clear(lm.position, player.position, 0.2), " path_left=", move_path.size())
	# 추적자: 등 뒤에 두고 안 보면 다가오고, 쳐다보면 멈춘다
	for m3: Monster in zone.monsters:
		if m3.position.distance_to(player.position) < 14.0:
			m3.queue_free()
			zone.monsters.erase(m3)
	test_look = Vector3(1, 0, 0)
	await _wait(0.3)
	var sp := player.position - Vector3(1, 0, 0) * 7.0
	sp = Vector3(floorf(sp.x) + 0.5, 0, floorf(sp.z) + 0.5)
	if not zone.can_stand(sp, 0.45) or not zone.line_clear(sp, player.position, 0.3):
		sp = hidden_spot(6.0, 9.0)
	if sp != Vector3.INF:
		var st := spawn_monster("thief", zone.floor_no, sp, false)
		st.make_stalker()
		test_look = (player.position - sp).normalized()   # 추적자 반대쪽(앞)을 본다 → 등 뒤
		test_look.y = 0
		await _wait(0.3)
		var d0 := st.position.distance_to(player.position)
		await _wait(1.0)
		var d1 := st.position.distance_to(player.position)
		test_look = (st.position - player.position).normalized()
		await _wait(0.4)
		var d2 := st.position.distance_to(player.position)
		await _wait(1.0)
		var d3 := st.position.distance_to(player.position)
		await _shot("u8_stalker_seen")
		print("T stalker unseen ", snappedf(d0, 0.1), "->", snappedf(d1, 0.1), " | seen ", snappedf(d2, 0.1), "->", snappedf(d3, 0.1), " state=", st.state, " visible=", st.visible)
		await _wait(2.0)
		print("T stalker after stare state=", st.state)
	# 능력 선택창: 싸우는 중에는 안 뜨고, 조용해지면 뜨고, 뜬 직후에는 눌러도 안 고른다
	test_look = Vector3.ZERO
	for m4: Monster in zone.monsters.duplicate():
		if m4.position.distance_to(player.position) < 20.0:
			m4.queue_free()
			zone.monsters.erase(m4)
	Game.raid["pending"] = 0
	Game.add_run_exp(Game.run_exp_need() + 1.0)
	for i in 8:
		last_fight_ms = Time.get_ticks_msec()
		await _wait(0.15)
	print("T perk during fight modal=", hud.modal_kind, " button=", hud.btn_perk.visible)
	await _shot("u9_perk_button")
	last_fight_ms = 0
	var tw := 0
	while hud.modal_kind != "perk" and tw < 200:
		await get_tree().process_frame
		tw += 1
	print("T perk after calm modal=", hud.modal_kind)
	var pk0 := str(Game.raid["perks"])
	print("T perk lock left ms=", hud.perk_lock_ms - Time.get_ticks_msec())
	_key(KEY_1)
	print("T perk locked press -> taken=", str(Game.raid["perks"]) != pk0, " modal=", hud.modal_kind)
	await _shot("u10_perk_locked")
	await _wait(0.8)
	_key(KEY_1)
	print("T perk after lock press -> taken=", str(Game.raid["perks"]) != pk0, " modal=", hud.modal_kind)
	# 전투 중 단추·C 로 열기 → 막혀야 한다 / 조용할 때는 열린다
	Game.add_run_exp(Game.run_exp_need() + 1.0)
	last_fight_ms = Time.get_ticks_msec()
	hud.open_perk_choice()
	print("T perk manual open during fight blocked=", hud.modal_kind != "perk")
	last_fight_ms = 0
	hud.open_perk_choice()
	print("T perk manual open when calm modal=", hud.modal_kind)
	hud.close_modal()
	Game.raid["pending"] = 0
	print("UPDTEST DONE")
	get_tree().quit()

## 안 가 본 곳 가리기 · 전체 지도 · 「?」의 그냥 미궁 · 3연타 동작 점검
func _fogtest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.3)
	start_raid("dungeon")
	hud.close_modal()
	Game.raid["mods"] = []
	player.invuln = 99.0
	for m0: Monster in zone.monsters.duplicate():
		m0.queue_free()
	zone.monsters.clear()
	test_look = Vector3(0, 0, 1)
	await _wait(0.9)
	var seen_n := 0
	for v in zone.seen:
		seen_n += int(v)
	var hidden := 0
	for c in zone.fog_decor:
		hidden += (zone.fog_decor[c] as Array).size()
	print("T fog on=", zone.fog_on, " cells=", zone.fog_total, " seen=", seen_n, " hidden_decor=", hidden)
	await _shot("f1_fog_start")
	# 미궁을 좀 걸어 본다: 가까운 방 몇 곳을 차례로
	var dz := zone as DungeonZone
	var order: Array = dz.rooms.slice(1, 5)
	order.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return dz._center(a).distance_to(player.position) < dz._center(b).distance_to(player.position))
	for r: Rect2i in order.slice(0, 2):
		move_path = zone.find_path(player.position, dz._center(r), Player.RADIUS)
		var t := 0.0
		while not move_path.is_empty() and t < 12.0:
			if move_path.size() > 0:
				var dd: Vector3 = (move_path[0] as Vector3) - player.position
				if dd.length() > 0.2:
					test_look = dd.normalized()
			await _wait(0.1)
			t += 0.1
	seen_n = 0
	for v in zone.seen:
		seen_n += int(v)
	print("T fog after walk seen=", seen_n, " decor_left=", zone.fog_decor.size())
	await _shot("f2_fog_walked")
	_key_unhandled(KEY_M)
	await _wait(0.3)
	print("T map open=", hud.map_open)
	await _shot("f3_map")
	_key_unhandled(KEY_M)
	print("T map closed=", not hud.map_open)
	# 3연타: 동작 이름과 이어짐
	var ma := player.vis as ModelActor
	var log := []
	Game.p["hp"] = Game.max_hp()
	hud.attack_held = true
	var last_cd := 0.0
	for i in 6:
		var tt := 0.0
		# 다음 타가 나갈 때까지 기다린다 (재사용 시간이 다시 차오르는 순간)
		while tt < 1.5:
			await get_tree().process_frame
			tt += get_process_delta_time()
			if player.atk_cd > last_cd + 0.05:
				break
			last_cd = player.atk_cd
		last_cd = player.atk_cd
		log.append("%d:%s@%.2f(x%.1f)" % [i, ma.cur.replace("_Melee_Attack", ""), ma.anim.current_animation_position, ma.anim.speed_scale])
		if i == 1:
			await _wait(0.06)
			await _shot("f4_combo_2")
		if i == 2:
			await _wait(0.1)
			await _shot("f5_combo_3")
	hud.attack_held = false
	print("T combo ", " ".join(log))
	await _wait(1.2)
	print("T combo end anim=", ma.cur, " recovering=", ma.recovering)
	# 「?」가 그냥 미궁일 때
	descend()
	Game.raid["special"] = "maze"
	enter_special()
	await _wait(0.4)
	print("T maze ? -> zone=", zone.zone_id, " depth=", Game.depth(), " fog=", zone.fog_on)
	var cnt := {}
	Game.raid["special"] = ""
	for i in 2000:
		var k2: String = Game._roll_special(3)
		cnt[k2] = int(cnt.get(k2, 0)) + 1
	print("T special spread ", cnt)
	print("FOGTEST DONE")
	get_tree().quit()

func _key_unhandled(kc: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = kc
	ev.keycode = kc
	ev.pressed = true
	if hud.modal != null:
		hud._input(ev)
	else:
		_unhandled_key_input(ev)

## 층 이동 점검만 따로 돌리기
func _depthtest_alone() -> void:
	await _wait(0.5)
	if not Game.has_character:
		hud.close_modal()
		Game.new_character("모험가", "knight", 0)
		start_game()
	hud.close_modal()
	await _wait(0.5)
	start_raid("dungeon")
	hud.close_modal()
	await _wait(0.5)
	await _depthtest()
	extract()
	await _wait(0.5)
	await _shot("d9_extract")
	print("T extract exp=", Game.p["exp"], " lv=", Game.level(), " in_raid=", Game.in_raid())
	hud.close_modal()
	# 깊은 층에서 쓰러지면: 전부 잃고 은신처로
	start_raid("dungeon")
	hud.close_modal()
	descend()
	enter_floor()
	await _wait(1.0)
	player.invuln = 0.0
	player.take_damage(99999.0, null, false)
	await _wait(3.5)
	print("T death-at-depth zone=", zone.zone_id, " in_raid=", Game.in_raid(), " depth=", Game.depth())
	print("DEPTHTEST DONE")
	get_tree().quit()

func _mon_stats() -> String:
	var hp := 0.0
	var at := 0.0
	var lv := 0
	var n := 0
	var el := 0
	for m: Monster in zone.monsters:
		if m.is_boss:
			continue
		if m.elite:
			el += 1
			continue
		hp += m.max_hp
		at += m.atk
		lv += m.level
		n += 1
	return "n=%d elites=%d avg_lv=%.1f avg_hp=%.1f avg_atk=%.1f" % [n + el, el, float(lv) / maxf(1, n), hp / maxf(1, n), at / maxf(1, n)]

func _tier_stats(dz: DungeonZone, bonus := 0.0) -> String:
	var c := [0, 0, 0]
	for i in 4000:
		c[dz.roll_chest_tier(bonus)] += 1
	return "일반 %.0f%% 고급 %.0f%% 희귀 %.0f%%" % [c[0] / 40.0, c[1] / 40.0, c[2] / 40.0]

func _descent_it() -> Dictionary:
	for it: Dictionary in zone.interactables:
		if it.has("descent"):
			return it
	return {}

func _depthtest() -> void:
	test_auto = false
	Game.raid["mods"] = ["fog"]
	Game.raid["pending"] = 0
	player.invuln = 99.0
	var dz := zone as DungeonZone
	var st0 := {"bag": (Game.p["bag"] as Array).size(), "rlv": Game.run_level(), "perks": str(Game.raid["perks"]), "mods": str(Game.raid["mods"]), "equip": (Game.p["equip"] as Dictionary).size()}
	print("T d1 zone=", zone.zone_id, " title=", zone.title, " depth=", Game.depth(), " floor_lv=", zone.floor_no, " ", _mon_stats())
	print("T d1 chest-tier ", _tier_stats(dz))
	# 내려가는 길: 탈출구·상자와 겹치지 않는지
	var dit := _descent_it()
	if dit.is_empty():
		print("T d1 descent: 이 층에는 내려가는 길이 없음 (12-04 새 1층) — 깊이 점검 건너뜀")
		return
	var near := 999.0
	var exits := 0
	for it: Dictionary in zone.interactables:
		if it == dit:
			continue
		near = minf(near, (it["pos"] as Vector3).distance_to(dit["pos"]))
		if String(it["label"]).begins_with("탈출"):
			exits += 1
	var bossd := 999.0
	for m: Monster in zone.monsters:
		if m.is_boss:
			bossd = m.position.distance_to(dit["pos"])
	print("T d1 descent=", not dit.is_empty(), " exits=", exits, " nearest_other=", snappedf(near, 0.1), " boss_dist=", snappedf(bossd, 0.1), " path=", zone.find_path(zone.spawn, dit["pos"], Player.RADIUS).size() > 0)
	player.position = (dit["pos"] as Vector3) + Vector3(1.2, 0, 1.2)
	await _wait(0.6)
	await _shot("d1_descent")
	(dit["action"] as Callable).call()
	await _wait(0.3)
	await _shot("d2_ask")
	hud.close_modal()
	var oil0 := float(Game.raid["oil"])
	descend()
	var fz := zone as ForkZone
	print("T fork ok=", fz != null, " depth=", Game.depth(), " oil+", snappedf(float(Game.raid["oil"]) - oil0, 0.1), " deep_exp=", Game.deep_exp(), " calm=", zone.calm, " special=", Game.raid["special"], " maze_left=", Game.raid["maze_left"])
	print("T carry bag=", (Game.p["bag"] as Array).size() == st0["bag"], " rlv=", Game.run_level() == st0["rlv"], " perks=", str(Game.raid["perks"]) == st0["perks"], " mods=", str(Game.raid["mods"]) == st0["mods"], " equip=", (Game.p["equip"] as Dictionary).size() == st0["equip"])
	var oil1 := float(Game.raid["oil"])
	await _wait(1.5)
	print("T fork oil frozen=", is_equal_approx(oil1, float(Game.raid["oil"])), " monsters=", zone.monsters.size())
	await _shot("d3_fork")
	var doors: Array = []
	for it: Dictionary in zone.interactables:
		doors.append(String(it["label"]))
		print("T fork door ", it["label"], " at ", it["pos"], " reach=", zone.find_path(zone.spawn, it["pos"], Player.RADIUS).size() > 0)
	move_path = zone.find_path(player.position, Vector3(12.0, 0, 15.5), Player.RADIUS)
	await _wait(1.6)
	await _shot("d3b_fork_mid")
	# 「?」 방 네 가지를 차례로
	for kind: String in ["shop", "vault", "spring", "boss"]:
		Game.raid["special"] = kind
		enter_special()
		var sz := zone as SpecialZone
		await _wait(0.8)
		await _shot("d4_" + kind)
		print("T special ", kind, " title=", zone.title, " calm=", zone.calm, " depth=", Game.depth(), " interact=", zone.interactables.size())
		match kind:
			"shop":
				var gsave := Game.gold()
				Game.debug_set_gold(2000)
				var oilb := float(Game.raid["oil"])
				var pot := Game.potions_total()
				var bagn := (Game.p["bag"] as Array).size()
				hud.show_deep_shop(sz)
				await _wait(0.3)
				await _shot("d4_shop_open")
				var res: Array = []
				for i in sz.stock.size():
					res.append(sz.buy(i))
				res.append(sz.buy(0))
				hud.show_deep_shop(sz)
				await _wait(0.3)
				await _shot("d4_shop_bought")
				hud.close_modal()
				print("T shop results=", res, " oil+", float(Game.raid["oil"]) - oilb, " potions+", Game.potions_total() - pot, " bag+", (Game.p["bag"] as Array).size() - bagn, " gold_left=", Game.gold(), " reroll=", Game.raid["reroll"])
				Game.debug_set_gold(0)
				print("T shop no-gold -> ", sz.buy(1))
				# 떠돌이 상인에게 팔기: 가방만, 판 돈은 금고로 (죽어도 남음)
				Game.p["bag"].append(ItemDB.random_valuable(Game.next_uid(), 1.0))
				hud._shop_sell_open()
				for vb3: Dictionary in (Game.p["bag"] as Array).duplicate():
					hud._quick(int(vb3["uid"]), "bag")
				await _wait(0.3)
				await _shot("d4_shop_sell")
				var sold := Game.sell_total()
				hud._sell_all()
				hud.close_modal()
				var g_after := Game.gold()
				var rsave := Game.raid.duplicate(true)
				Game.die_in_raid()
				Game.raid = rsave
				print("T deep sell sold=", sold, " gold=", g_after, " gold_after_death=", Game.gold(), " kept=", Game.gold() == g_after and sold > 0)
				Game.debug_set_gold(gsave)
				for sb: Dictionary in (Game.p["bag"] as Array).duplicate():
					if (Game.p["bag"] as Array).size() > st0["bag"]:
						Game.discard(int(sb["uid"]))
			"vault":
				var tiers: Array = []
				for it: Dictionary in zone.interactables:
					if it.has("chest"):
						tiers.append(it["tier"])
				print("T vault tiers=", tiers, " odds ", _tier_stats(sz, 0.15))
			"spring":
				Game.p["hp"] = 10.0
				var oils := float(Game.raid["oil"])
				for it: Dictionary in zone.interactables:
					if not it.has("descent"):
						(it["action"] as Callable).call()
						(it["action"] as Callable).call()
				print("T spring hp=", Game.p["hp"], "/", Game.max_hp(), " oil+", float(Game.raid["oil"]) - oils)
			"boss":
				var bm: Monster = null
				for m: Monster in zone.monsters:
					if m.is_boss:
						bm = m
				print("T boss name=", bm.display_name(), " hp=", bm.max_hp, " atk=", snappedf(bm.atk, 0.1), " side_path=", not _descent_it().is_empty())
				await _wait(1.0)
				var oilc := float(Game.raid["oil"])
				await _wait(1.0)
				print("T boss oil ticking=", float(Game.raid["oil"]) < oilc)
				bm.take_damage(999999.0, false, Vector3(0, 0, 1), 0.0, 0.0)
				await _wait(2.0)
				var ch := 0
				var ex := 0
				for it: Dictionary in zone.interactables:
					if it.has("chest"):
						ch += 1
					if String(it["label"]).begins_with("탈출"):
						ex += 1
				print("T boss dead chests=", ch, " exits=", ex, " interact=", zone.interactables.size(), " player_free=", zone.can_stand(player.position, Player.RADIUS), " drops=", drops.size())
				player.position = Vector3(14.0, 0, 15.0)
				await _wait(0.5)
				await _shot("d4_boss_dead")
		hud.close_modal()
	# 방을 지나 2층 미궁으로
	enter_floor()
	await _wait(1.0)
	dz = zone as DungeonZone
	print("T d2 zone=", zone.zone_id, " title=", zone.title, " depth=", Game.depth(), " floor_lv=", zone.floor_no, " ", _mon_stats(), " mods=", Game.raid["mods"], " fog_env=", zone.env_cfg.get("fog_density"))
	print("T d2 chest-tier ", _tier_stats(dz), " gold_mult=", Game.depth_gold(), " descent=", not _descent_it().is_empty())
	print("T carry2 rlv=", Game.run_level() == st0["rlv"], " perks=", str(Game.raid["perks"]) == st0["perks"], " mods=", str(Game.raid["mods"]) == st0["mods"])
	await _shot("d5_floor2")
	# 2층에서 실제로 싸워 본다
	Game.raid["pending"] = 0
	hud.close_modal()
	player.invuln = 0.0
	Game.p["hp"] = Game.max_hp()
	test_auto = true
	var k0 := int(Game.raid["kills"])
	var hp_a := float(Game.p["hp"])
	await _wait(8.0)
	print("T d2 fight kills+", int(Game.raid["kills"]) - k0, " hp ", hp_a, "->", Game.p["hp"], " dead=", player.dead, " pots=", Game.potions_total())
	await _shot("d5b_floor2_fight")
	test_auto = false
	player.invuln = 99.0
	Game.raid["pending"] = 0
	hud.close_modal()
	# 3~6층까지 계속: 5층으로 내려갈 때는 「?」가 반드시 무덤지기 방
	var kinds: Dictionary = {}
	Game.raid["special"] = ""
	var all5 := true
	for i in 1000:
		var rk: String = Game._roll_special(3)
		kinds[rk] = int(kinds.get(rk, 0)) + 1
		all5 = all5 and Game._roll_special(5) == "boss" and Game._roll_special(10) == "boss"
	Game.raid["special"] = "shop"
	var rep := false
	for i in 300:
		rep = rep or Game._roll_special(3) == "shop"
	print("T special roll spread(1000)=", kinds, " 5층·10층은 늘 무덤지기=", all5, " 같은 방 연속=", rep)
	for step in 4:
		descend()
		var sp := String(Game.raid["special"])
		enter_floor()
		await _wait(0.4)
		print("T d", Game.depth(), " special_was=", sp, " ", _mon_stats(), " tier ", _tier_stats(zone as DungeonZone), " oil=", int(Game.raid["oil"]), " deep_exp=", Game.deep_exp())
	await _shot("d6_floor6")
	var rar := [0, 0, 0]
	for i in 600:
		for it: Dictionary in roll_chest(Vector3(1, 0, 1), 1):
			rar[int(it["rarity"])] += 1
	Game.raid["gold"] = 0
	print("T d", Game.depth(), " 고급 상자 속 등급 ", rar)
	# 꺼진 랜턴에 기름을 채우면 다시 켜지는지
	Game.raid["oil"] = -5.0
	Game.raid["dark"] = true
	Game.add_oil(90.0)
	print("T relight oil=", Game.raid["oil"], " dark=", Game.raid["dark"])
	Game.p["hp"] = Game.max_hp()
	hud.close_modal()

func _autotest() -> void:
	await _wait(0.5)
	if not Game.has_character:
		await _shot("00a_title")
		hud.close_modal()
		Game.new_character("모험가", "knight", 0)
		start_game()
	await _wait(1.0)
	await _shot("01_home")
	hud.show_skills()
	await _wait(0.3)
	await _shot("01a_skills")
	print("T skills points=", Game.skill_points(), " up=", Game.skill_up("oil") if Game.skill_points() > 0 else false, " atk=", Game.atk())
	Game.skill_reset()
	hud.close_modal()
	move_path = zone.find_path(player.position, Vector3(8.5, 0, 8.0), Player.RADIUS)
	await _wait(1.5)
	await _shot("01b_home_move")
	hud.show_keeper()
	await _wait(0.3)
	await _shot("02_keeper")
	hud.close_modal()
	hud.show_shop()
	await _wait(0.3)
	await _shot("03_shop")
	hud.close_modal()
	# 상인 일괄 판매 칸 점검
	Game.add_item(ItemDB.make_rune("rune_deung", 0, Game.next_uid()))
	Game.add_item(ItemDB.make_gear("helm", 1, 1, Game.next_uid()))
	hud._shop_sell_open()
	var g0 := Game.gold()
	for sb: Dictionary in (Game.p["bag"] as Array).duplicate():
		hud._quick(int(sb["uid"]), "bag")
	await _wait(0.3)
	await _shot("03b_sell")
	var keep := int(Game.sell_items[0]["uid"])
	hud._quick(keep, "sell")
	var tot := Game.sell_total()
	hud._sell_all()
	print("T sell-all gold+", Game.gold() - g0, " expect=", tot, " sell_left=", Game.sell_items.size(), " bag=", (Game.p["bag"] as Array).size())
	Game.to_sell(keep, "bag")
	hud.close_modal()
	print("T sell-close returns sell_left=", Game.sell_items.size(), " bag=", (Game.p["bag"] as Array).size())
	for sb2: Dictionary in (Game.p["bag"] as Array).duplicate():
		Game.discard(int(sb2["uid"]))
	Game.debug_set_gold(400)
	Game.buy_bag()
	hud.show_inventory()
	await _wait(0.3)
	await _shot("04_bag")
	hud.close_modal()
	ask_raid("dungeon")
	await _wait(0.5)
	await _shot("05_pick")
	hud._c_hero = 1
	hud.show_pick("dungeon")
	await _wait(0.5)
	await _shot("05b_pick2")
	hud._pick_go()
	# 미궁 특성 점검: 나쁜 특성 둘(독가스·몰려오는 독안개)을 붙여 다시 들어간다
	hud.close_modal()
	Game.raid["mods"] = ["gas", "creep"]
	goto_zone("dungeon", 2)
	_announce_mods()
	await _wait(0.5)
	await _shot("05c_mods")
	var gas_n := 0
	for tg: Trap in zone.traps:
		if tg.kind == "gas":
			gas_n += 1
	print("T mods=", Game.raid["mods"], " reward=", Game.reward_mult(), " gas_traps=", gas_n, " modal=", hud.modal_kind)
	hud.close_modal()
	creep_el = 200.0
	await _wait(1.5)
	print("T creep r=", snappedf(creep_r, 0.1), " in=", in_creep(player.position), " hp=", Game.p["hp"])
	await _shot("05d_creep")
	for gi: int in 40:
		print("T roll ", Game._roll_mods()) if gi < 6 else Game._roll_mods()
	Game.raid["mods"] = []
	Game.raid["oil"] = float(Game.raid["oil_max"])
	creep_r = 0.0
	Game.p["hp"] = Game.max_hp()
	goto_zone("dungeon", 2)
	test_auto = true
	await _wait(1.0)
	await _shot("06_dungeon_start")
	await _wait(6.0)
	await _shot("07_dungeon_fight")
	# 미궁 레벨·능력 고르기 점검
	hud.close_modal()
	Game.raid["pending"] = 0
	Game.add_run_exp(Game.run_exp_need() + 1.0)
	last_fight_ms = 0
	hud.open_perk_choice()   # 시험: 바로 연다
	await _wait(0.9)
	await _shot("07a_perk_choice")
	print("T perk modal=", hud.modal_kind, " offer=", Game.raid.get("offer"), " rlv=", Game.run_level())
	hud._reroll_perk()
	var of2: Array = Game.raid.get("offer", [])
	if of2.size() > 0:
		hud._take_perk(String(of2[0]))
	Game.raid["pending"] = 0
	hud.close_modal()
	print("T perks=", Game.raid.get("perks"), " atk=", Game.atk(), " hp=", Game.max_hp())
	# 함정·궁수 점검: 한자리에 모아 놓고 몇 초 돌려 본다
	test_auto = false
	for mm0: Monster in zone.monsters:
		mm0.queue_free()
	zone.monsters.clear()
	var c0 := player.position
	Game.p["hp"] = 5000.0
	var hp0 := float(Game.p["hp"])
	zone.add_trap("spike", c0)
	zone.add_trap("poison", c0 + Vector3(0.5, 0, 0))
	zone.add_trap("dart", c0 + Vector3(0, 0, 0.3))
	zone.add_trap("flame", c0 + Vector3(0, 0, -1.5), Vector3(0, 0, 1))
	zone.add_trap("alarm", c0 + Vector3(-0.3, 0, 0))
	zone.add_trap("barrel", c0 + Vector3(1.2, 0, 0.6))
	zone.add_ambush(c0 + Vector3(0.5, 0, 0.5), 2)
	(zone.traps[zone.traps.size() - 1] as Trap).ignite()
	var ar := spawn_monster("archer", 2, c0 + Vector3(0, 0, 5.0), false)
	_pounce(ar, 0.0)
	player.invuln = 0.0
	await _wait(1.2)
	print("T hazards hurt hp ", hp0, "->", Game.p["hp"])
	player.invuln = 99.0
	await _wait(1.4)
	await _shot("07c_traps")
	await _wait(3.0)
	player.invuln = 0.0
	print("T hazards hp ", hp0, "->", Game.p["hp"], " monsters=", zone.monsters.size(), " traps=", zone.traps.size(), " dead=", player.dead)
	for tr0: Trap in zone.traps.duplicate():
		if tr0.position.distance_to(c0) < 4.0:
			zone.traps.erase(tr0)
			tr0.queue_free()
	for mm1: Monster in zone.monsters:
		mm1.queue_free()
	zone.monsters.clear()
	Game.p["hp"] = Game.max_hp()
	Game.raid["pending"] = 0
	hud.close_modal()
	# 상자 여는 시간 점검
	for ci: Dictionary in zone.interactables:
		if ci.has("chest"):
			test_auto = false
			for mm: Monster in zone.monsters:
				mm.queue_free()
			zone.monsters.clear()
			player.position = (ci["pos"] as Vector3) + Vector3(0, 0, 1.2)
			await _wait(0.2)
			(ci["action"] as Callable).call()
			await _wait(1.0)
			await _shot("07b_chest_opening")
			print("T chest opening on=", chan_on, " t=", snappedf(chan_t, 0.1), " modal=", hud.modal_kind)
			await _wait(2.0)
			print("T chest opened modal=", hud.modal_kind, " loot=", Game.loot.size(), " rooms=", (zone as DungeonZone).rooms.size(), " monsters_before_clear>0")
			hud.close_modal()
			await _wait(0.2)
			await _shot("07d_chest_open_lid")
			(ci["action"] as Callable).call()
			print("T chest reopen instant modal=", hud.modal_kind, " chan=", chan_on)
			hud.close_modal()
			test_auto = true
			break
	for i in 4:
		Game.add_item(ItemDB.random_drop(2, 0.3, Game.next_uid()))
	Game.add_item(ItemDB.make_rune("rune_myeol", 1, Game.next_uid()))   # 1×2 룬: 돌리기 점검용
	hud.show_inventory()
	await _wait(0.3)
	await _shot("08_bag_grid")
	# 가방 조작 점검: 돌리기 · 끌어다 놓기(칸/장비 칸) · 빠른 동작
	var bag0: Array = Game.p["bag"]
	var tw: Dictionary = {}
	for bi: Dictionary in bag0:
		if ItemDB.is_rune(bi) and ItemDB.base_size(bi) != Vector2i(1, 1):
			tw = bi
	if not tw.is_empty():
		var tu := int(tw["uid"])
		hud.sel_uid = tu
		hud.sel_src = "bag"
		hud._rotate_sel(1)
		print("T rotate rot=", tw.get("rot", 0), " size=", ItemDB.size(tw))
		await _wait(0.3)
		await _shot("08e_rotated")
		hud.drag = {"uid": tu, "src": "bag", "rot0": int(tw.get("rot", 0)), "grab": Vector2i.ZERO}
		hud._drag_rotate(1)
		hud._drag_drop(Vector2(5, 5), hud.drag, {"kind": "equip", "slot": "helm"})
		print("T wrong-slot keeps rot=", tw.get("rot", 0), " inbag=", Game.find_bag(tu) >= 0)
		hud.sel_uid = tu
		hud.sel_src = "bag"
		hud.drag = {"uid": tu, "src": "bag", "rot0": int(tw.get("rot", 0)), "grab": Vector2i.ZERO}
		hud._drag_drop(Vector2(5, 5), hud.drag, {"kind": "grid", "src": "rune", "gx": 2, "gy": 0})
		print("T drag-equip rune-board=", Game._list("rune").has(tw), " at=", tw.get("gx"), ",", tw.get("gy"), " bag=", bag0.size())
		hud.sel_uid = tu
		hud.sel_src = "rune"
		hud.drag = {"uid": tu, "src": "rune", "rot0": int(tw.get("rot", 0)), "grab": Vector2i.ZERO}
		hud._drag_drop(Vector2(5, 5), hud.drag, {"kind": "grid", "src": "bag", "gx": 4, "gy": 0})
		print("T drag-unequip inbag=", Game.find_bag(tu) >= 0, " at=", tw.get("gx"), ",", tw.get("gy"), " runes=", Game._list("rune").size())
		hud._quick(tu, "bag")
		print("T quick-equip=", Game._list("rune").has(tw))
		if bag0.size() > 0:
			var su := int(bag0[0]["uid"])
			hud.sel_uid = su
			hud.sel_src = "bag"
			hud.drag = {"uid": su, "src": "bag", "rot0": int(bag0[0].get("rot", 0)), "grab": Vector2i.ZERO}
		# 자리 바꾸기: 가방 속 다른 물건 위에 놓으면 두 물건의 자리가 서로 바뀐다
		if bag0.size() >= 2:
			var a0: Dictionary = bag0[0]
			var b0: Dictionary = bag0[1]
			var sa := ItemDB.size(a0)
			var sb := ItemDB.size(b0)
			var big: Dictionary = a0 if sa.x * sa.y >= sb.x * sb.y else b0
			var small: Dictionary = b0 if big == a0 else a0
			var bp := Vector2i(int(big.get("gx", 0)), int(big.get("gy", 0)))
			var spv := Vector2i(int(small.get("gx", 0)), int(small.get("gy", 0)))
			hud.sel_uid = int(big["uid"])
			hud.sel_src = "bag"
			hud.drag = {"uid": int(big["uid"]), "src": "bag", "rot0": int(big.get("rot", 0)), "grab": Vector2i.ZERO}
			hud._drag_drop(Vector2(5, 5), hud.drag, {"kind": "grid", "src": "bag", "gx": spv.x, "gy": spv.y})
			print("T swap big ", bp, "->", big.get("gx"), ",", big.get("gy"), " small ", spv, "->", small.get("gx"), ",", small.get("gy"), " bag=", bag0.size(), " paused=", get_tree().paused)
		await _wait(0.3)
		await _shot("08f_after_drag")
	hud.close_modal()
	hud.show_loot(roll_chest(player.position, 2), 2)
	await _wait(0.3)
	await _shot("08b_loot")
	hud.sel_uid = int(Game.loot[0]["uid"]) if Game.loot.size() > 0 else -1
	hud.sel_src = "loot"
	hud._show_inv()
	await _wait(0.3)
	await _shot("08c_loot_sel")
	hud._take_all()
	await _wait(0.3)
	await _shot("08d_loot_taken")
	hud.close_modal()
	await _depthtest()
	extract()
	await _wait(0.5)
	await _shot("09_extract")
	hud.close_modal()
	hud.show_inventory(true)
	await _wait(0.3)
	await _shot("10_stash")
	hud.close_modal()
	await _wait(0.3)
	await _shot("11_home_after")
	start_raid("dungeon")
	await _wait(2.0)
	player.invuln = 0.0
	player.take_damage(99999.0, null, false)
	await _wait(3.5)
	await _shot("12_dead")
	print("AUTOTEST DONE lv=", Game.level(), " gold=", Game.gold(), " bag=", (Game.p["bag"] as Array).size())
	get_tree().quit()


# ───────── 렉 측정: 미궁에서 자동으로 돌아다니며 구간별 시간을 잰다 ─────────
func _perftest() -> void:
	await _wait(0.5)
	if not Game.has_character:
		hud.close_modal()
		Game.new_character("모험가", "knight", 0)
		start_game()
	hud.close_modal()
	await _wait(0.5)
	start_raid("dungeon")
	hud.close_modal()
	await _wait(1.0)
	print("P grid=", zone.gw, "x", zone.gh, " monsters=", zone.monsters.size(), " traps=", zone.traps.size(), " interact=", zone.interactables.size(), " nodes=", get_tree().get_node_count())
	_scene_census()
	Perf.reset()
	Perf.on = true
	test_auto = true
	var frames := 0
	var worst := 0.0
	var spikes := 0
	var t_end := Time.get_ticks_msec() + int(float(OS.get_environment("PERF_SEC") if OS.get_environment("PERF_SEC") != "" else "40") * 1000.0)
	var last := Time.get_ticks_usec()
	var next_move := 0
	var hist: Array = []
	while Time.get_ticks_msec() < t_end:
		await get_tree().process_frame
		var nowu := Time.get_ticks_usec()
		var ft := (nowu - last) / 1000.0
		last = nowu
		frames += 1
		hist.append(ft)
		worst = maxf(worst, ft)
		if ft > 33.0:
			spikes += 1
		Game.p["hp"] = Game.max_hp()
		Game.raid["oil"] = 999.0
		if hud.modal != null:
			hud.close_modal()
		if Time.get_ticks_msec() > next_move and attack_target == null:
			next_move = Time.get_ticks_msec() + 6000
			move_path = zone.find_path(player.position, zone.random_open(0.0), Player.RADIUS)
	Perf.on = false
	hist.sort()
	print("P frames=", frames, " avg_ms=%.2f" % (hist.reduce(func(a, b): return a + b, 0.0) / frames), " p95=%.2f" % hist[int(frames * 0.95)], " p99=%.2f" % hist[int(frames * 0.99)], " worst=%.2f" % worst, " >33ms=", spikes)
	var keys: Array = Perf.acc.keys()
	keys.sort_custom(func(a, b): return int(Perf.acc[a]) > int(Perf.acc[b]))
	for k in keys:
		print("P %-12s per_frame=%.3fms calls/frame=%.1f" % [k, float(Perf.acc[k]) / frames / 1000.0, float(Perf.cnt[k]) / frames])
	print("P draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " nodes=", get_tree().get_node_count(), " monsters=", zone.monsters.size(), " explored=", zone.seen.count(1))
	print("PERFTEST DONE")
	get_tree().quit()


func _scene_census() -> void:
	var lights := 0
	var lights_vis := 0
	var shadow_lights := 0
	var mm_info: Array = []
	var meshes := 0
	var stack: Array = [zone]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is OmniLight3D:
			lights += 1
			if (n as OmniLight3D).is_visible_in_tree():
				lights_vis += 1
			if (n as OmniLight3D).shadow_enabled:
				shadow_lights += 1
		elif n is MultiMeshInstance3D:
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			var tri := 0
			if mm and mm.mesh:
				for si in mm.mesh.get_surface_count():
					var arr := mm.mesh.surface_get_arrays(si)
					var idx = arr[Mesh.ARRAY_INDEX]
					tri += (idx.size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			mm_info.append("%s inst=%d tri/inst=%d total=%d" % [n.name, mm.instance_count if mm else 0, tri, tri * (mm.instance_count if mm else 0)])
		elif n is MeshInstance3D:
			meshes += 1
	print("P lights=", lights, " visible=", lights_vis, " shadow=", shadow_lights, " meshinstances=", meshes)
	for l in mm_info:
		print("P mm ", l)
	print("P player_light shadow=", player.light.shadow_enabled if player.light else null, " msaa=", sv.msaa_3d)


# ───────── 점검: 벽 너머 공격, 황혼의 안개 (물약은 --potiontest) ─────────
func _dusktest() -> void:
	await _wait(0.5)
	if not Game.has_character:
		hud.close_modal()
		Game.new_character("모험가", "knight", 0)
		start_game()
	hud.close_modal()
	await _wait(0.5)
	start_raid("dungeon")
	hud.close_modal()
	await _wait(0.5)
	# ── 벽 너머 공격: 벽 바로 뒤에 해골을 세워 둔다
	Game.raid["mods"] = ["dusk"]
	goto_zone("dungeon", floor_level())
	hud.close_modal()
	await _wait(0.6)
	for m: Monster in zone.monsters.duplicate():
		m.queue_free()
	zone.monsters.clear()
	var spot := Vector3.INF
	var wall_side := Vector3.ZERO
	for tries in 4000:
		var c := zone.random_open(0.0)
		for dvec: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			# c 다음 칸이 벽 1칸, 그다음 칸이 빈 칸 → 얇은 벽 너머
			var w := c + dvec
			var o := c + dvec * 2.0
			if zone.is_blocked(int(floor(w.x)), int(floor(w.z))) and zone.can_stand(o, 0.35) and zone.can_stand(c, 0.35) and zone.dusk_at(c) < 0:
				spot = c
				wall_side = o
				break
		if spot != Vector3.INF:
			break
	player.position = spot
	player.invuln = 0.0
	Game.p["hp"] = Game.max_hp()
	var hp_a := float(Game.p["hp"])
	var sk := spawn_monster("skeleton", 3, wall_side, false)
	sk.state = "chase"
	sk.hunt_t = 30.0
	var attacked_through := false
	for i in 120:
		await get_tree().process_frame
		if sk.state == "windup" and not zone.line_clear(sk.position, player.position, 0.12):
			attacked_through = true
		player.position = spot
	print("T wall spot_dist=%.2f attacked_through=%s hp %d->%d mon_moved=%.2f" % [spot.distance_to(wall_side), attacked_through, int(hp_a), int(Game.p["hp"]), sk.position.distance_to(wall_side)])
	sk.queue_free()
	zone.monsters.erase(sk)
	# ── 황혼의 안개: 아무 데나 갑자기 10초 피었다 사라짐, 안에 있으면 0.7초마다 센 혼령
	player.invuln = 99.0
	player.position = zone.nearest_open(zone.spawn + Vector3(6, 0, 6), zone.spawn)
	print("T dusk start phase='", dusk_phase, "' next=%.1f r=%.1f" % [dusk_next, zone.dusk_r])
	dusk_next = 0.0
	# 내 근처에 생기는 경우를 보려고 몇 번 다시 뽑는다
	for k in 20:
		await _wait(0.05)
		if dusk_phase == "warn" and dusk_at_pos.distance_to(player.position) < 4.0:
			break
		_dusk_reset()
		dusk_next = 0.0
	print("T dusk warn phase=", dusk_phase, " near=%.1f" % dusk_at_pos.distance_to(player.position))
	await _wait(0.8)
	await _shot("x2_dusk_warn")
	await _wait(1.0)
	print("T dusk on phase=", dusk_phase, " r=", zone.dusk_r, " in=", in_dusk)
	await _wait(3.0)
	var wr := 0
	var hp_s := ""
	for m: Monster in zone.monsters:
		if m.type_id == "wraith" and not m.dead:
			wr += 1
			hp_s = "hp=%d atk=%.1f" % [int(m.max_hp), m.atk]
	var vmax := 0.0
	for d in view_d:
		vmax = maxf(vmax, d)
	print("T dusk 3s wraiths=", wr, " ", hp_s, " k=%.2f view_max=%.2f" % [dusk_k, vmax])
	await _shot("x3_dusk_fight")
	await _wait(3.5)
	var wr_max := 0
	for m: Monster in zone.monsters:
		if m.type_id == "wraith" and not m.dead:
			wr_max += 1
	print("T dusk 6.5s wraiths=", wr_max, " (max ", DUSK_MAX, ")")
	await _wait(4.0)
	print("T dusk after-life phase='", dusk_phase, "' r=", zone.dusk_r, " next=%.1f" % dusk_next)
	await _wait(3.6)
	var wr2 := 0
	for m: Monster in zone.monsters:
		if m.type_id == "wraith" and not m.dead:
			wr2 += 1
	print("T dusk gone wraiths=", wr2, " in=", in_dusk)
	# 랜턴 2분 남음: 달라붙는 혼령
	for m: Monster in zone.monsters.duplicate():
		m.queue_free()
	zone.monsters.clear()
	_dusk_reset()
	dusk_next = 999.0
	Game.raid["oil"] = 121.0
	await _wait(2.0)
	print("T hunt stage=", Game.time_stage(), " hunter_t=%.1f" % hunter_t)
	await _wait(5.0)
	var hn := 0
	var hs := ""
	for m: Monster in zone.monsters:
		if m.hunter and not m.dead:
			hn += 1
			hs = "atk=%.1f spd=%.2f" % [m.atk, float(m.t["speed"]) * m.spd_mul]
	print("T hunt after7s hunters=", hn, " ", hs, " every(100)=", Game.hunter_every(100.0), " every(50)=", Game.hunter_every(50.0), " every(20)=", Game.hunter_every(20.0))
	print("DUSKTEST DONE")
	get_tree().quit()


# ───────── 점검: 끌어서 버리기 (12-02) ─────────
func _find_slot_btn(n: Node, uid: int) -> Control:
	for c in n.get_children():
		if c is Button and "tip_it" in c and typeof(c.tip_it) == TYPE_DICTIONARY and not (c.tip_it as Dictionary).is_empty() and int(c.tip_it["uid"]) == uid:
			return c
		var r := _find_slot_btn(c, uid)
		if r:
			return r
	return null

func _mouse(ev: InputEvent) -> void:
	Input.parse_input_event(ev)
	await get_tree().process_frame

## 진짜 마우스로 칸을 잡아 창 밖(또는 안)에 놓는다
func _drag_to(uid: int, to: Vector2) -> bool:
	var b := _find_slot_btn(hud.modal, uid)
	if b == null:
		return false
	var from := b.get_global_rect().get_center()
	var mm := InputEventMouseMotion.new()
	mm.position = from
	mm.global_position = from
	await _mouse(mm)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = from
	down.global_position = from
	await _mouse(down)
	for i in 12:
		var p := from.lerp(to, float(i + 1) / 12.0)
		var m2 := InputEventMouseMotion.new()
		m2.position = p
		m2.global_position = p
		m2.button_mask = MOUSE_BUTTON_MASK_LEFT
		m2.relative = (to - from) / 12.0
		await _mouse(m2)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = to
	up.global_position = to
	await _mouse(up)
	await _wait(0.2)
	return true

func _discardtest() -> void:
	await _wait(0.5)
	if not Game.has_character:
		hud.close_modal()
		Game.new_character("모험가", "knight", 0)
		start_game()
	hud.close_modal()
	await _wait(0.5)
	start_raid("dungeon")
	hud.close_modal()
	await _wait(0.5)
	player.invuln = 999.0
	for m: Monster in zone.monsters.duplicate():
		m.queue_free()
	zone.monsters.clear()
	(Game.p["bag"] as Array).clear()
	var junk := ItemDB.random_junk(Game.next_uid())
	var rare := ItemDB.random_drop(5, 1.0, Game.next_uid(), 1.0)
	rare["rarity"] = 2
	Game.fill_loot(Game.p["bag"], junk)
	Game.fill_loot(Game.p["bag"], rare)
	Game.changed.emit()
	hud.show_inventory()
	await _wait(0.5)
	# (12-02 17:52) 창이 따로 뜬다: 가방 창 하나만 열려 있으므로 그 창 기준으로 안·밖을 잡는다
	var wr: Rect2 = (hud.modal.get_child(0) as Control).get_global_rect()
	var far := Vector2(30.0, hud.size.y * 0.5)
	print("T window rect=", wr, " far=", far)
	# 창 안 빈 곳에 놓기 → 그대로
	var inside := wr.position + Vector2(20, 20)
	var ok0 := await _drag_to(int(junk["uid"]), inside)
	print("T inside-drop dragged=", ok0, " bag=", (Game.p["bag"] as Array).size())
	# 잡동사니 → 창 밖 → 바로 발밑에
	var d0 := drops.size()
	var ok1 := await _drag_to(int(junk["uid"]), far)
	print("T junk out dragged=", ok1, " bag=", (Game.p["bag"] as Array).size(), " drops ", d0, "->", drops.size())
	# 희귀 → 창 밖 → 묻는 창
	var ok2 := await _drag_to(int(rare["uid"]), far)
	await _wait(0.3)
	print("T rare out dragged=", ok2, " ask_box=", is_instance_valid(hud._discard_box), " bag=", (Game.p["bag"] as Array).size())
	await _shot("d1_ask")
	# 「버린다」 단추를 실제로 눌러 본다 (12-02: 창이 다시 그려지며 상자가 밑에 깔려 안 눌리던 것)
	var yes_btn: Button = hud._discard_box.find_children("*", "Button", true, false)[0]
	var yc := yes_btn.get_global_rect().get_center()
	for prs in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = prs
		ev.position = yc
		ev.global_position = yc
		await _mouse(ev)
	await _wait(0.2)
	print("T rare button click box_gone=", not is_instance_valid(hud._discard_box))
	if is_instance_valid(hud._discard_box):
		hud._do_discard(int(rare["uid"]), "bag")
	print("T rare confirmed bag=", (Game.p["bag"] as Array).size(), " drops=", drops.size())
	# 착용 갑옷 버리기
	var eq: Dictionary = Game.p["equip"]
	var keys := []
	for k in eq:
		if typeof(eq[k]) == TYPE_DICTIONARY:
			keys.append(k)
	print("T equip slots=", keys)
	if eq.has("armor") and typeof(eq["armor"]) == TYPE_DICTIONARY:
		var au := int(eq["armor"]["uid"])
		hud.sel_uid = au
		hud.sel_src = "equip"
		var r := Game.take_out(au, "equip")
		print("T armor take_out=", not r.is_empty(), " still=", eq.has("armor"))
	await _shot("d2_after")
	print("DISCARDTEST DONE")
	get_tree().quit()

# ───────── 점검: 디아블로식 빛·횃불·사선 지도 ─────────
func _lighttest() -> void:
	await _wait(0.5)
	if not Game.has_character:
		hud.close_modal()
		Game.new_character("모험가", "knight", 0)
		start_game()
	hud.close_modal()
	await _wait(0.5)
	start_raid("dungeon")
	Game.raid["mods"] = []
	goto_zone("dungeon", floor_level())
	hud.close_modal()
	player.invuln = 999.0
	await _wait(1.0)
	print("T light r=", light_radius(), " torches=", zone.torches.size())
	# 지도 방향 확인: 세계의 +x, +z 방향이 화면과 지도에서 같은 쪽을 가리키는가
	var p0 := cam.unproject_position(player.position)
	var xf: Transform2D = hud._iso_xf(Vector2(player.position.x, player.position.z), 1.0, Vector2.ZERO)
	for v: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
		var sdir := (cam.unproject_position(player.position + v) - p0).normalized()
		var mdir := xf.basis_xform(Vector2(v.x, v.z)).normalized()
		print("T dir ", v, " screen=", sdir, " map=", mdir)
	await _shot("l1_start")
	# 횃불이 화면 안, 내 빛 밖에 들어오게: 횃불에서 9~12m 떨어진 빈 곳
	var found := false
	for tp: Vector3 in zone.torches:
		for tries in 60:
			var a := randf() * TAU
			var d := randf_range(9.0, 11.5)
			var sp := tp + Vector3(sin(a) * d, 0, cos(a) * d)
			sp = Vector3(floorf(sp.x) + 0.5, 0, floorf(sp.z) + 0.5)
			if zone.can_stand(sp, 0.4):
				player.position = sp
				await _wait(0.6)
				if lit_torches.size() > 0 and sp.distance_to(tp) > light_radius() + 1.0:
					found = true
					break
		if found:
			break
	print("T torch on-screen=", lit_torches.size(), " lit_cells=", lit_cells.size(), " found=", found)
	await _wait(0.4)
	await _shot("l2_torch")
	# 돌아다니며 지도 채우기
	for i in 6:
		move_path = zone.find_path(player.position, zone.random_open(0.0), Player.RADIUS)
		await _wait(2.5)
	await _shot("l3_minimap")
	hud.toggle_map()
	await _wait(0.4)
	await _shot("l4_bigmap")
	hud.toggle_map()
	print("LIGHTTEST DONE")
	get_tree().quit()


# ───────── 점검: 영혼·소울 랜턴·모르칸 ─────────
func _lanterntest() -> void:
	Game.lantern_sure = true
	await _wait(0.5)
	hud.close_modal()
	# 옛 저장 흉내: 전투 능력을 찍어 둔 캐릭터 → 랜턴으로 옮겨지는지
	Game.new_character("모험가", "knight", 0)
	Game.p["level"] = 9
	Game.p["skills"] = {"atk": 3, "hp": 2, "def": 1, "oil": 1}
	# 옛 저장 흉내: 검·방패를 끼고, 가방에 고급 검
	Game.p["equip"] = {"weapon": {"uid": 901, "base": "sword_worn", "name": "낡은 검", "slot": "weapon", "rarity": 0, "ilvl": 1, "atk": 4.0, "def": 0.0, "hp": 0.0},
		"shield": {"uid": 902, "base": "shield_wood", "name": "나무 방패", "slot": "shield", "rarity": 0, "ilvl": 1, "atk": 0.0, "def": 2.0, "hp": 0.0}}
	Game.p["bag"] = [{"uid": 903, "base": "sword_steel", "name": "강철 검", "slot": "weapon", "rarity": 1, "ilvl": 2, "atk": 9.0, "def": 0.0, "hp": 0.0, "gx": 0, "gy": 0}]
	# 옛 저장 흉내: 룬 네 칸 시절 + 비전의 룬 + 마력 각인
	Game.p.erase("runes")
	Game.p["equip"]["rune2"] = {"uid": 904, "base": "rune_arcane", "name": "비전의 룬", "slot": "rune", "rarity": 2, "ilvl": 1, "atk": 0.0, "def": 0.0, "hp": 0.0, "mag": 5.0, "gold": 0.0}
	Game.p["lantern"] = {"mag": 0, "atk": 2}
	Game._migrate()
	var eqn: Array = []
	for k in Game.p["equip"]:
		eqn.append("%s=%s" % [k, Game.p["equip"][k]["name"]])
	print("T rune-migrate equip=", eqn, " runes=", Game._list("rune").map(func(b): return "%s %s@%d,%d" % [b["name"], ItemDB.size(b), b["gx"], b["gy"]]), " bag=", (Game.p["bag"] as Array).map(func(b): return "%s %s" % [b["name"], ItemDB.size(b)]), " lantern=", Game.p["lantern"])
	# 같은 룬 두 번째부터 절반: 지금 판 = 파괴(일반 2) + 수호 + 파괴(희귀 5, 옛 비전)
	print("T rune-stack atk_sum=", Game._equip_sum("atk"), " (희귀5 + 일반2의 절반 1 = 6)")
	# 룬 판 8칸: 1×1 룬이면 8개까지
	Game.p["runes"] = []
	var n8 := 0
	for i in 9:
		var r1 := ItemDB.make_rune("rune_deung", 0, Game.next_uid())
		if Game._place("rune", r1):
			n8 += 1
	print("T rune-board 1x1 fits=", n8, " (8)")
	# 꽉 찬 판에 2×2 룬 끼기 → 실패, 1×1 룬 끼기 → 가장 약한 것과 맞바꿈
	Game.p["bag"] = []
	var big := ItemDB.make_rune("rune_deung", 2, Game.next_uid())
	Game._place("bag", big)
	var okb := Game.equip(int(big["uid"]))
	print("T full-board big2x2=", okb, " runes=", Game._list("rune").size(), " bag=", (Game.p["bag"] as Array).map(func(b): return b["name"]))
	# 상자에서 바로 끼기: 가방이 꽉 차도 밀려난 룬은 상자 쪽으로
	Game.p["runes"] = []
	for i in 8:
		Game._place("rune", ItemDB.make_rune("rune_deung", 0, Game.next_uid()))
	Game.p["bag"] = []
	while Game._place("bag", ItemDB.random_valuable(Game.next_uid())):
		pass
	Game.loot = []
	var lr := ItemDB.make_rune("rune_myeol", 2, Game.next_uid())
	Game.fill_loot(Game.loot, lr)
	var okl := Game.equip(int(lr["uid"]), "loot")
	print("T loot-rune bagfull equip=", okl, " on_board=", Game._list("rune").has(lr), " loot=", Game.loot.map(func(b): return b["name"]))
	# 갑옷: 가방 꽉 참 + 상자의 더 좋은 갑옷 → 맞바꿈 / 창고 갑옷 → 맞바꿈
	var la := ItemDB.make_gear("armor", 1, 3, Game.next_uid())
	Game.loot = []
	Game.fill_loot(Game.loot, la)
	var oka := Game.equip(int(la["uid"]), "loot")
	print("T loot-armor bagfull equip=", oka, " worn=", Game.p["equip"]["armor"]["name"], " loot=", Game.loot.map(func(b): return b["name"]))
	Game.p["stash"] = []
	var sa := ItemDB.make_gear("helm", 1, 2, Game.next_uid())
	Game._place("stash", sa)
	Game.p["equip"]["helm"] = ItemDB.make_gear("helm", 0, 1, Game.next_uid())
	var okh := Game.equip(int(sa["uid"]), "stash")
	print("T stash-helm bagfull equip=", okh, " worn=", Game.p["equip"]["helm"]["name"], " stash=", (Game.p["stash"] as Array).map(func(b): return b["name"]))
	Game.p["stash"] = []
	Game.loot = []
	Game.p["runes"] = []
	Game._place("rune", ItemDB.make_rune("rune_myeol", 0, Game.next_uid()))
	Game._place("rune", ItemDB.make_rune("rune_myeol", 2, Game.next_uid()))
	Game.p["bag"] = []
	print("T stack2 atk_sum=", Game._equip_sum("atk"), " (6)")
	print("T migrate lantern=", Game.p["lantern"], " skills=", Game.p["skills"], " points=", Game.skill_points(), " (12-02 개편: 옛 능력은 전부 돌려받음, 옮긴 6은 빼고 → 2)")
	print("T stats atk=%.2f hp=%d def=%.1f" % [Game.atk(), int(Game.max_hp()), Game.defense()])
	start_game()
	await _wait(0.6)
	hud.close_modal()
	var mk := false
	for it: Dictionary in zone.interactables:
		if String(it["label"]).begins_with("모르칸"):
			mk = true
			player.position = (it["pos"] as Vector3) + Vector3(-1.2, 0, 0.6)
	print("T morkan interact=", mk)
	await _wait(0.4)
	await _shot("k1_morkan")
	Game.p["souls"] = 500
	Game.debug_set_gold(20000)
	hud.show_lantern()
	await _wait(0.5)
	await _shot("k2_lantern")
	var c0 := Game.souls()
	var ok := Game.lantern_up("gloves")
	hud.show_lantern("gloves")
	await _wait(0.25)
	await _shot("k3_imprint")
	print("T up ok=", ok, " souls ", c0, "->", Game.souls(), " atk_lv=", Game.lantern("gloves"))
	# 4단계부터 영혼 구슬
	Game.p["souls"] = 5000
	Game.p["lantern"]["gloves"] = 3
	Game.p["souls"] = 250
	Game.p["stash"] = []
	var no_mid := Game.lantern_up("gloves")
	var c_fail := Game.craft("mid")
	for k in 3:
		Game._place("stash", ItemDB.make_mat("spirit_ash", Game.next_uid()))
	var g0 := Game.gold()
	var c_ok := Game.craft("mid")
	print("T craft mid no-ash=", c_fail, " ok=", c_ok, " mid=", Game.soul_mid(), " souls=", Game.souls(), " gold-", g0 - Game.gold(), " ash_left=", Game.count_base("spirit_ash"))
	var up4 := Game.lantern_up("gloves")
	print("T lv4 without mid=", no_mid, " with mid=", up4, " lv=", Game.lantern("gloves"), " mid=", Game.soul_mid())
	Game.p["lantern"]["gloves"] = 6
	Game.p["soul_mid"] = 3
	for k in 2:
		Game._place("stash", ItemDB.make_mat("elite_core", Game.next_uid()))
	var cb := Game.craft("big")
	var no_orb := Game.lantern_up("gloves")
	Game._place("bag", ItemDB.make_orb(Game.next_uid()))
	var with_orb := Game.lantern_up("gloves")
	print("T craft big=", cb, " big_left=", Game.soul_big(), " lv7 without orb=", no_orb, " with orb=", with_orb, " lv=", Game.lantern("gloves"), " orbs=", Game.orbs())
	Game.p["lantern"]["gloves"] = 4
	# 부위 영혼: 낀 장비에 % · 반지
	Game.p["lantern"]["armor"] = 5
	Game.p["lantern"]["ring"] = 10
	Game.p["equip"]["armor"] = ItemDB.make_gear("armor", 2, 3, Game.next_uid())
	var ar: Dictionary = Game.p["equip"]["armor"]
	print("T armor-soul def raw=", ar["def"], " x", snappedf(Game.soul_mult("armor"), 0.01), " sum_def=", snappedf(Game._equip_sum("def"), 0.1), " atk=", snappedf(Game.atk(), 0.1), " gloves_soul x", snappedf(Game.soul_mult("gloves"), 0.01))
	Game.p["equip"]["ring"] = ItemDB.make_ring("ring_beast", 2, Game.next_uid())
	print("T ring killheal=", snappedf(Game.ring_stat("killheal"), 0.1), " (3.5 x 1.61) crit_chance=", snappedf(Game.crit_chance(), 0.001), " sp=", Game.ring_special(), " text=", ItemDB.stat_text(Game.p["equip"]["ring"]))
	Game.p["equip"]["ring"] = ItemDB.make_ring("ring_time", 2, Game.next_uid())
	print("T ring cd_mult=", snappedf(Game.cd_mult(), 0.001), " (1 - 7x1.61%)")
	var rc := {}
	for k in 400:
		var dr := ItemDB.random_drop(2, 0.3, 1, 0.1)
		rc[dr["slot"]] = int(rc.get(dr["slot"], 0)) + 1
	print("T drop mix=", rc)
	hud.show_lantern()
	await _wait(0.3)
	await _shot("k4_orb")
	hud._lv_sel = "ring"
	hud.show_lantern()
	await _wait(0.3)
	await _shot("k4_hp")
	hud.close_modal()
	hud.show_lantern("", true)
	await _wait(0.3)
	await _shot("k4b_view")
	print("T view-only modal=", hud.modal_kind)
	hud.close_modal()
	# 미궁: 영혼 모으기 → 탈출하면 확정
	start_raid("dungeon")
	hud.close_modal()
	await _wait(0.6)
	print("T raid start souls=", Game.raid_souls(), " (12-02: 1층은 0)")
	var killed := 0
	for m: Monster in zone.monsters.duplicate():
		if killed >= 3:
			break
		m.take_damage(99999.0, false, Vector3(0, 0, 1), 0.0, 1.0)
		killed += 1
	await _wait(0.5)
	await _shot("k5_wisps")
	var rs := Game.raid_souls()
	Game.go_deeper()
	print("T raid souls after 3 kills=", rs, " after depth2=", Game.raid_souls())
	var keep := Game.souls()
	extract()
	await _wait(0.4)
	print("T extract souls ", keep, "->", Game.souls())
	await _shot("k6_extract")
	hud.close_modal()
	# 죽음: 이번 판 영혼 0
	start_raid("dungeon")
	hud.close_modal()
	await _wait(0.5)
	Game.add_raid_souls(40)
	var before := Game.souls()
	player.take_damage(999999.0, null, false)
	await _wait(2.5)
	print("T death souls before=", before, " after=", Game.souls(), " lantern_atk=", Game.lantern("gloves"))
	# 재료 겹치기 · 창고 정리 · 귀중품 일괄 판매
	await _wait(0.5)
	hud.close_modal()
	Game.p["stash"] = []
	Game.p["bag"] = []
	for k in 7:
		Game._place("stash", ItemDB.make_mat("spirit_ash", Game.next_uid()))
	for k in 3:
		Game._place("stash", ItemDB.make_mat("elite_core", Game.next_uid()))
	print("T stack ash stacks=", (Game.p["stash"] as Array).filter(func(o): return o["base"] == "spirit_ash").map(func(o): return ItemDB.count(o)), " ash=", Game.count_base("spirit_ash"), " core=", Game.count_base("elite_core"))
	Game.use_base("spirit_ash", 3)
	print("T use 3 ash left=", Game.count_base("spirit_ash"), " stacks=", (Game.p["stash"] as Array).filter(func(o): return o["base"] == "spirit_ash").map(func(o): return ItemDB.count(o)))
	for k in 4:
		Game._place("stash", ItemDB.random_valuable(Game.next_uid()))
	Game._place("bag", ItemDB.random_valuable(Game.next_uid()))
	var lone := ItemDB.make_mat("spirit_ash", Game.next_uid())
	(Game.p["stash"] as Array).append(lone)
	lone["gx"] = 7
	lone["gy"] = 4
	Game.tidy("stash")
	print("T tidy ash stacks=", (Game.p["stash"] as Array).filter(func(o): return o["base"] == "spirit_ash").map(func(o): return ItemDB.count(o)), " grid_ok=", Game._grid_ok("stash"))
	hud._shop_sell_open()
	await _wait(0.3)
	await _shot("k7_sell")
	var vt := Game.valuables_total()
	var gs0 := Game.gold()
	hud._sell_valuables()
	print("T sell valuables total=", vt, " gold+", Game.gold() - gs0, " left=", Game.valuables_total())
	# 잡동사니 일괄 판매: 귀중품과 따로
	for i in 13:
		Game.fill_loot(Game.p["stash"], ItemDB.random_junk(Game.next_uid()))
	Game.p["bag"].append(ItemDB.random_valuable(Game.next_uid(), 1.0))
	var jt := Game.valuables_total(true)
	var vt2 := Game.valuables_total()
	hud._shop_sell_open()
	await _wait(0.3)
	await _shot("u_sell_junk")
	var gj0 := Game.gold()
	hud._sell_junk()
	print("T sell junk total=", jt, " gold+", Game.gold() - gj0, " junk_left=", Game.valuables_total(true), " valuables_kept=", Game.valuables_total() == vt2 and vt2 > 0)
	hud.close_modal()
	# 머리 위 생명바
	Game.p["hp"] = Game.max_hp() * 0.6
	await _wait(0.3)
	await _shot("u_mini_hp")
	hud.show_settings()
	await _wait(0.3)
	await _shot("u_mini_hp_settings")
	hud.close_modal()
	await _wait(0.3)
	await _shot("k8_sold")
	print("LANTERNTEST DONE")
	get_tree().quit()


# ───────── 점검: 미궁 모양 · 탈출구 2곳 · 랜턴 시간 기믹 · 포기 · 지도 ─────────
func _timetest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	var shapes := {}
	for k in 8:
		start_raid("dungeon")
		hud.close_modal()
		await _wait(0.15)
		var dz := zone as DungeonZone
		var ex := 0
		for it: Dictionary in zone.interactables:
			if String(it["label"]).begins_with("탈출"):
				ex += 1
		shapes[dz.shape] = int(shapes.get(dz.shape, 0)) + 1
		print("T shape=", dz.shape, " grid=", zone.gw, "x", zone.gh, " rooms=", dz.rooms.size(), " exits=", ex)
		if k < 7:
			Game.give_up_raid()
			goto_zone("village")
	print("T shapes seen=", shapes)
	for fs: String in ["ell", "cup", "hourglass", "tall", "wide"]:
		DungeonZone.force_shape = fs
		Game.give_up_raid()
		goto_zone("village")
		start_raid("dungeon")
		hud.close_modal()
		await _wait(0.15)
		var dz2 := zone as DungeonZone
		# 모든 방이 이어져 있나 (시작 방에서 걸어서)
		var seen := {}
		var q: Array = [Vector2i(int(zone.spawn.x), int(zone.spawn.z))]
		seen[q[0]] = true
		while not q.is_empty():
			var c: Vector2i = q.pop_back()
			for dv: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n2 := c + dv
				if n2.x < 0 or n2.y < 0 or n2.x >= zone.gw or n2.y >= zone.gh or seen.has(n2) or zone.is_blocked(n2.x, n2.y):
					continue
				seen[n2] = true
				q.append(n2)
		var reach := 0
		for rr in dz2.rooms:
			var cc := Vector2i(rr.position.x + rr.size.x / 2, rr.position.y + rr.size.y / 2)
			if seen.has(cc):
				reach += 1
		print("T forced shape=", dz2.shape, " grid=", zone.gw, "x", zone.gh, " rooms=", dz2.rooms.size(), " reachable=", reach)
	DungeonZone.force_shape = ""
	# 지도: 나를 가운데
	await _wait(0.6)
	hud.toggle_map()
	await _wait(0.3)
	await _shot("t1_map_center")
	hud.toggle_map()
	# 시간 기믹
	var r0 := light_radius()
	Game.raid["oil"] = 481.0
	await _wait(1.5)
	print("T stage after 600=", Game.time_stage(), " light ", snappedf(r0, 0.1), "->", snappedf(light_radius(), 0.1))
	Game.raid["oil"] = 241.0
	await _wait(3.0)
	print("T stage after 300=", Game.time_stage(), " creep_on=", Game.creep_on(), " creep_r=", snappedf(creep_r, 0.1))
	await _shot("t2_creep")
	Game.raid["oil"] = 121.0
	var m0 := zone.monsters.size()
	await _wait(12.0)
	var hunters := 0
	for m: Monster in zone.monsters:
		if m.hunter:
			hunters += 1
	print("T stage after 180=", Game.time_stage(), " hunters=", hunters, " monsters ", m0, "->", zone.monsters.size())
	await _shot("t3_hunters")
	# 포기하고 탈출
	player.invuln = 99.0
	Game.add_item(ItemDB.make_rune("rune_deung", 1, Game.next_uid()))
	var lvl_exp := float(Game.p["exp"])
	hud.show_menu()
	await _wait(0.3)
	await _shot("t4_menu")
	hud._ask_give_up()
	await _wait(0.3)
	await _shot("t5_giveup_ask")
	hud.close_modal()
	give_up()
	await _wait(0.6)
	print("T gave up in_raid=", Game.in_raid(), " zone=", zone.zone_id, " bag=", (Game.p["bag"] as Array).size(), " exp kept=", is_equal_approx(lvl_exp, float(Game.p["exp"])))
	await _shot("t6_giveup_done")
	print("TIMETEST DONE")
	get_tree().quit()


## 미궁 능력 개편 점검 (2026-12-01): 카드 모양 · 단계 합계 · 마지막 숨결 · 짐꾼 줄 · 탐욕 · 기름/응급 횟수
func _perktest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	start_raid("dungeon")
	hud.close_modal()
	await _wait(0.4)
	var atk0 := Game.atk()
	var hp0 := Game.max_hp()
	var rows0 := Game.bag_rows()
	# 카드 화면: 공격·생존·탐험이 섞이게 고정해서 찍는다
	Game.raid["pending"] = 40
	Game.raid["offer"] = ["blade", "lastbreath", "pact"]
	hud.show_perk_choice(0.0)
	await _wait(0.3)
	await _shot("perk_cards_1")
	hud.close_modal()
	Game.raid["offer"] = ["skin", "pack", "greed"]
	hud.show_perk_choice(0.0)
	await _wait(0.3)
	await _shot("perk_cards_2")
	hud.close_modal()
	Game.raid["offer"] = ["execute", "leech", "trapwise"]
	hud.show_perk_choice(0.0)
	await _wait(0.3)
	await _shot("perk_cards_3")
	hud.close_modal()
	# 뽑기 분포
	var cnt := {}
	for k in 3000:
		for id: String in Game.roll_offer():
			cnt[Game.PERKS[id]["tier"]] = int(cnt.get(Game.PERKS[id]["tier"], 0)) + 1
	print("T tier counts=", cnt)
	Game.raid["offer"] = []
	for i in 2:
		Game.take_perk("blade")
	print("T blade2 atk ", atk0, "->", Game.atk(), " expect x1.07 line=", Game.perk_line("blade", 2))
	for i in 3:
		Game.take_perk("blade")
	print("T blade5 atk x", snappedf(Game.atk() / atk0, 0.001), " (1.22)")
	Game.take_perk("pact")
	print("T pact atk x", snappedf(Game.atk() / atk0, 0.001), " (1.32) hp ", hp0, "->", Game.max_hp(), " (x0.93)")
	for i in 5:
		Game.take_perk("vital")
	print("T vital5+pact hp=", Game.max_hp(), " expect=", roundf(100.0 * (1.27 - 0.07)))
	for i in 5:
		Game.take_perk("crit")
	for i in 4:
		Game.take_perk("critdmg")
	print("T crit=", snappedf(Game.crit_chance(), 0.001), " (0.27) critmult=", snappedf(Game.crit_mult(), 0.001), " (2.112)")
	for i in 4:
		Game.take_perk("skin")
	print("T taken_mult=", Game.taken_mult(), " (0.87) potion_cd=", Game.potion_cd())
	for i in 2:
		Game.take_perk("potion")
	print("T potion_cd after=", Game.potion_cd(), " (35) trap_mult=", trap_mult())
	for i in 2:
		Game.take_perk("trapwise")
	print("T trap_mult=", trap_mult(), " (0.55)")
	for i in 5:
		Game.take_perk("oil")
	print("T oil taken=", Game.perk("oil"), " max=", Game.perk_max("oil"), " offer_has_oil=", Game.roll_offer().has("oil"))
	Game.take_perk("pack")
	print("T pack rows ", rows0, "->", Game.bag_rows())
	# 짐꾼 줄에 물건을 채우고 탈출 → 넘친 것은 창고로
	while Game._place("bag", ItemDB.random_valuable(Game.next_uid())):
		pass
	var bagn := (Game.p["bag"] as Array).size()
	var st0 := (Game.p["stash"] as Array).size()
	Game.take_perk("lastbreath")
	Game.take_perk("greed")
	print("T greed mon_atk=", Game.mon_atk_mult())
	# 마지막 숨결
	player.invuln = 0.0
	player.take_damage(99999.0, null, false)
	print("T lastbreath dead=", player.dead, " hp=", Game.p["hp"], " used=", Game.raid.get("breath_used"))
	await _wait(0.3)
	await _shot("perk_lastbreath")
	print("T summary=", Game.perk_summary())
	var r := Game.finish_raid()
	print("T finish to_stash=", r.get("to_stash"), " bag ", bagn, "->", (Game.p["bag"] as Array).size(), " stash ", st0, "->", (Game.p["stash"] as Array).size(), " rows=", Game.bag_rows(), " inside=", Game._all_inside("bag"))
	# 두 번째 판: 마지막 숨결 없으면 그냥 죽는다
	goto_zone("village")
	start_raid("dungeon")
	hud.close_modal()
	await _wait(0.3)
	player.invuln = 0.0
	player.take_damage(99999.0, null, false)
	print("T no-breath dead=", player.dead)
	print("T DONE")
	get_tree().quit()

## 드롭 시험: 상자 등급별로 많이 열어 보고 나온 것을 센다 (1층·보통 기준)
func _droptest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	# 잡동사니 10개 겹치기: 녹슨 못 12개 → 10 + 2, 판매가 = 2골드 × 12
	var jl: Array = []
	for i in 12:
		var jn := ItemDB.random_junk(Game.next_uid())
		jn["base"] = "junk_nail"; jn["name"] = "녹슨 못"; jn["value"] = 2
		Game.fill_loot(jl, jn)
	var jsum := 0
	for o: Dictionary in jl:
		jsum += ItemDB.sell_price(o)
	print("T junk stacks=", jl.map(func(o): return ItemDB.count(o)), " sell=", jsum)
	# 층별 탈출구 개수 분포 (1000판씩)
	for fl in [1, 2, 3, 4, 5, 6, 7, 9]:
		var cc := {1: 0, 2: 0, 3: 0}
		for i in 1000:
			cc[DungeonZone.exit_count_for(fl)] += 1
		print("T exits floor ", fl, " ", cc)
	start_game()
	await _wait(0.5)
	start_raid("dungeon")
	hud.close_modal()
	Game.raid["mods"] = []
	await _wait(0.3)
	var dz := zone as DungeonZone
	var tc := [0, 0, 0]
	for i in 4000:
		tc[dz.roll_chest_tier()] += 1
	print("T 상자 등급 (1층·보통): 일반 %.1f%% 고급 %.1f%% 희귀 %.1f%%" % [tc[0] / 40.0, tc[1] / 40.0, tc[2] / 40.0])
	for tier in 3:
		var n := 2000
		var c := {"empty": 0, "equip": 0, "uncommon": 0, "rare": 0, "junk": 0, "valuable": 0, "ash": 0, "core": 0, "orb": 0, "bag": 0}
		for i in n:
			var items: Array = roll_chest(Vector3.ZERO, tier)
			if items.is_empty():
				c["empty"] += 1
			for it: Dictionary in items:
				var b := String(it.get("base", ""))
				if ItemDB.is_junk(it): c["junk"] += 1
				elif ItemDB.is_valuable(it): c["valuable"] += 1
				elif b == "spirit_ash": c["ash"] += 1
				elif b == "elite_core": c["core"] += 1
				elif b == "soul_orb": c["orb"] += 1
				elif String(it.get("slot", "")) == "bag": c["bag"] += 1
				else:
					c["equip"] += 1
					if int(it["rarity"]) == 1: c["uncommon"] += 1
					if int(it["rarity"]) == 2: c["rare"] += 1
		var out := []
		for k: String in c:
			out.append("%s %.1f%%" % [k, 100.0 * float(c[k]) / float(n)])
		print("T chest", tier, " (상자 100개당) ", ", ".join(out))
	get_tree().quit()

## 디버그 물건 받기 창 시험 (화면 찍기)
func _dbgtest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	Game.debug_on = true
	hud.show_debug()
	await _wait(0.3)
	await _shot("d1_debug")
	hud.show_debug_items()
	await _wait(0.3)
	await _shot("d2_items")
	for rr in 3:
		Game.debug_rarity = rr
		for rb: String in ItemDB.RUNE_ORDER:
			Game.debug_give_item("rune", rb)
	hud.show_debug_items()
	await _wait(0.3)
	await _shot("d3_items_epic")
	for b: String in ItemDB.VALUABLE_ORDER:
		Game.debug_give_item("valuable", b)
	Game.debug_give_item("junk", "junk_shard")
	Game.debug_give_item("ring", "ring_lamp")
	for gs: String in ItemDB.GEAR_SLOTS:
		Game.debug_give_item("gear", gs)
	Game.debug_give_item("starter", "starter_helm")
	var names := []
	for it: Dictionary in Game.p["bag"] + Game.p["stash"]:
		if ItemDB.is_rune(it):
			names.append("%s(%d %s 능력%d)" % [String(it["name"]), int(it.get("rarity", 0)), str(ItemDB.size(it)), ItemDB.rune_opts(it).size()])
	print("T dbg got=", names)
	get_tree().quit()

## (12-02) 방어구 개편 시험: 새 캐릭터 · 옛 저장 옮기기 · 수치 범위 · 초심자 장비 · 화면
func _geartest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	var eq: Dictionary = Game.p["equip"]
	print("T new eq=", eq.keys(), " atk=", snappedf(Game.atk(), 0.1), " def=", snappedf(Game.defense(), 0.1), " hp=", Game.max_hp(), " move=", snappedf(Game.move_mult(), 0.001), " aspd=", Game.aspd_bonus(), " bag=", Game.bag_rows(), "x", Game.GRID_W)
	# 범위 점검: 부위·등급마다 200개 뽑아 최소·최대
	for sl: String in ItemDB.GEAR_SLOTS:
		var line := "T range " + sl
		for r in 3:
			var mn := {}
			var mx := {}
			for i in 200:
				var g := ItemDB.make_gear(sl, r, 1, 1)
				for k: String in ItemDB.GEAR[sl]["stats"]:
					mn[k] = minf(float(mn.get(k, 999.0)), float(g[k]))
					mx[k] = maxf(float(mx.get(k, -1.0)), float(g[k]))
			line += " | %s " % ItemDB.GEAR[sl]["names"][r]
			for k: String in ItemDB.GEAR[sl]["stats"]:
				line += "%s %s~%s " % [k, mn[k], mx[k]]
		print(line)
	var g5 := ItemDB.make_gear("armor", 2, 5, 1)
	print("T floor5 armor=", g5, " text=", ItemDB.stat_text(g5))
	# 옛 저장 흉내: 안전 주머니 3칸 + 옛 갑옷·투구 + 무기의 영혼
	Game.p["safe"] = {"uid": 801, "base": "gem_ruby", "name": "루비", "slot": "valuable", "rarity": 0, "ilvl": 1, "atk": 0.0, "def": 0.0, "hp": 0.0, "value": 40}
	Game.p["safe2"] = {"uid": 802, "base": "armor_chain", "name": "사슬 갑옷", "slot": "armor", "rarity": 1, "ilvl": 2, "atk": 0.0, "def": 6.0, "hp": 32.0}
	Game.p["safe3"] = {}
	Game.p["equip"]["helm"] = {"uid": 803, "base": "helm_iron", "name": "철 투구", "slot": "helm", "rarity": 2, "ilvl": 1, "atk": 0.0, "def": 4.0, "hp": 25.0}
	Game.p["bag"].append({"uid": 804, "base": "armor_leather", "name": "가죽 갑옷", "slot": "armor", "rarity": 0, "ilvl": 1, "atk": 0.0, "def": 3.0, "hp": 15.0, "gx": 0, "gy": 0})
	Game.p["skills"]["safe"] = 2
	Game.p["lantern"]["weapon"] = 5
	Game.p["level"] = 8
	Game._migrate()
	var names := []
	for it: Dictionary in Game.p["bag"] + Game.p["stash"]:
		names.append("%s(%d)%s" % [String(it["name"]), int(it["rarity"]), str(ItemDB.size(it))])
	print("T migrate safe_keys=", Game.p.has("safe"), Game.p.has("safe2"), " helm=", Game.p["equip"]["helm"]["name"], " lantern=", Game.p["lantern"], " skills=", Game.p["skills"], " pts=", Game.skill_points(), " items=", names)
	# 초심자 장비 사기
	Game.debug_set_gold(200)
	var bought := []
	for sb: String in ItemDB.STARTER_ORDER:
		bought.append(Game.buy_starter(sb))
	print("T buy starter=", bought, " gold=", Game.gold(), " sell=", ItemDB.sell_price(ItemDB.make_starter("starter_armor", 1)))
	# 다 껴 보기
	Game.p["equip"] = {}
	for sl2: String in ItemDB.GEAR_SLOTS:
		Game.p["equip"][sl2] = ItemDB.make_gear(sl2, 2, 1, Game.next_uid())
	print("T full iron atk=", snappedf(Game.atk(), 0.1), " def=", snappedf(Game.defense(), 0.1), " hp=", Game.max_hp(), " move=", snappedf(Game.move_mult(), 0.001), " aspd=", Game.aspd_bonus())
	Game.p["lantern"]["gloves"] = 5
	print("T gloves soul x", snappedf(Game.soul_mult("gloves"), 0.01), " atk=", snappedf(Game.atk(), 0.1))
	Game.p["stash"] = []
	Game.p["bag"] = []
	for sl3: String in ItemDB.GEAR_SLOTS:
		for r3 in 3:
			Game._place("stash", ItemDB.make_gear(sl3, r3, 1, Game.next_uid()))
	Game._place("bag", ItemDB.make_starter("starter_armor", Game.next_uid()))
	Game._place("bag", ItemDB.make_gear("boots", 2, 3, Game.next_uid()))
	hud.show_inventory()
	await _wait(0.4)
	await _shot("g1_inventory")
	hud.close_modal()
	hud.show_inventory(true)
	await _wait(0.4)
	await _shot("g2_stash")
	hud.close_modal()
	hud.show_shop()
	await _wait(0.3)
	await _shot("g3_shop")
	hud.close_modal()
	hud.show_lantern()
	await _wait(0.4)
	await _shot("g4_lantern")
	hud.close_modal()
	Game.debug_on = true
	hud.show_debug_items()
	await _wait(0.3)
	await _shot("g5_debug")
	get_tree().quit()


# ───────── 점검: 랜턴 2분 기믹만 · 강화 확률 · 지형(덤불·물) · 강철 거미 ─────────
func _terraintest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	# 강화 확률: 4단계(90%) 2000번
	var ch: Array = []
	for n in [1, 4, 10, 20]:
		Game.p["lantern"] = {"gloves": n - 1}
		ch.append(Game.lantern_chance("gloves"))
	Game.p["lantern"] = {"gloves": 9}
	Game.p["lantern_fail"] = {}
	Game.p["soul_big"] = 2
	Game._place("bag", ItemDB.make_orb(Game.next_uid()))
	Game._place("bag", ItemDB.make_orb(Game.next_uid()))
	Game._place("bag", ItemDB.make_orb(Game.next_uid()))
	seed(7)
	var o0 := Game.orbs()
	var r1 := Game.lantern_up("gloves")
	print("T chance(1,4,10,20)=", ch, " try10 ok=", r1, " result=", Game.lantern_result, " lv=", Game.lantern("gloves"), " orbs ", o0, "->", Game.orbs(), " big=", Game.soul_big(), " next=", Game.lantern_chance("gloves"))
	Game.p["lantern"] = {"gloves": 20, "armor": 20, "helm": 20, "boots": 20, "ring": 20}
	print("T lv20 atk=", Game.atk(), " def=", Game.defense(), " hp=", Game.max_hp(), " crit=", Game.crit_chance(), " text=", Game.lantern_text("gloves", 20), " | ", Game.lantern_text("gloves", 3))
	Game.p["lantern"] = {"gloves": 12, "armor": 4}
	Game.p["soul_big"] = 0
	hud.show_lantern("")
	await _wait(0.4)
	await _shot("n1_lantern20")
	hud.close_modal()
	randomize()
	# 지형: 3층
	start_raid("dungeon")
	hud.close_modal()
	Game.raid["depth"] = 3
	var dz: DungeonZone
	for k in 12:
		goto_zone("dungeon", floor_level())
		hud.close_modal()
		await _wait(0.2)
		dz = zone as DungeonZone
		print("T terrain d3 ", dz.terrain_count, " spider_room=", dz.spider_room)
		if dz.spider_room >= 0 and dz.terrain_count["stream"] > 0 and dz.terrain_count["bush"] > 0:
			break
	player.invuln = 999.0
	var first := {}
	for zc in zone.gh:
		for x in zone.gw:
			var tk: int = zone.terrain[zc * zone.gw + x]
			if tk != 0 and not first.has(tk):
				first[tk] = Vector3(x + 0.5, 0, zc + 0.5)
	for m: Monster in zone.monsters.duplicate():
		if m.type_id != "spider":
			m.queue_free()
			zone.monsters.erase(m)
	# 덤불
	var bp: Vector3 = first[Zone.T_BUSH]
	player.position = bp + Vector3(3.0, 0, 0) if zone.can_stand(bp + Vector3(3.0, 0, 0), 0.4) else bp + Vector3(-3.0, 0, 0)
	var sk := spawn_monster("skeleton", 3, bp, false)
	sk.stun = 99.0
	await _wait(0.8)
	print("T bush outside: mon visible=", sk.visible, " state=", sk.state, " dist=", snappedf(sk.position.distance_to(player.position), 0.1))
	await _shot("n2_bush_outside")
	player.position = bp
	await _wait(0.6)
	print("T bush inside: mon visible=", sk.visible, " cur_bush=", cur_bush)
	await _shot("n3_bush_inside")
	sk.queue_free()
	zone.monsters.erase(sk)
	# 물
	var wp: Vector3 = first[Zone.T_SHALLOW] if first.has(Zone.T_SHALLOW) else first[Zone.T_STREAM]
	player.position = wp
	await _wait(0.6)
	print("T shallow mult=", zone.move_mult_at(wp, Vector3(1, 0, 0)))
	await _shot("n4_shallow")
	var st: Vector3 = first[Zone.T_STREAM]
	player.position = st
	var f: Vector3 = zone.flow_at(st)
	await _wait(1.0)
	print("T stream flow=", f, " pushed=", snappedf((player.position - st).dot(f), 0.01), "m in 1s  with=", zone.move_mult_at(st, f), " against=", zone.move_mult_at(st, -f))
	await _shot("n5_stream")
	# 강철 거미
	var spd: Monster = null
	for m: Monster in zone.monsters:
		if m.type_id == "spider":
			spd = m
	print("T spider hp=", spd.max_hp, " atk=", snappedf(spd.atk, 0.1), " def=", snappedf(spd.def, 0.1), " elite=", spd.elite)
	player.invuln = 0.0
	Game.p["hp"] = Game.max_hp()
	var pp := spd.position + Vector3(5.0, 0, 0)
	for a in 16:
		var c2 := spd.position + Vector3(cos(a * 0.4) * 5.0, 0, sin(a * 0.4) * 5.0)
		if zone.can_stand(c2, 0.4) and zone.line_clear(spd.position, c2, 0.1):
			pp = c2
			break
	player.position = pp
	spd.laser_cd = 0.0
	print("T paused=", get_tree().paused, " modal=", hud.has_modal(), " dist=", spd.position.distance_to(pp), " pl.dead=", player.dead, " hides=", zone.bush_hides(pp, spd.position))
	hud.close_modal()
	await _wait(0.6)
	print("T spider state=", spd.state, " kind=", spd.attack_kind, " laser_len=", spd.laser_len)
	await _shot("n6_spider_aim")
	var hp0 := float(Game.p["hp"])
	await _wait(0.5)
	await _shot("n7_spider_fire")
	await _wait(0.9)
	print("T laser hit dmg=", snappedf(hp0 - float(Game.p["hp"]), 0.1), " (atk x1.6=", snappedf(spd.atk * 1.6, 0.1), " before def)")
	player.invuln = 999.0
	player.position = spd.position + (pp - spd.position).normalized() * 2.2
	await _wait(1.2)
	await _shot("n8_spider_close")
	var s0 := Game.raid_souls()
	spd.take_damage(99999.0, false, Vector3(1, 0, 0), 0.0, 0.0)
	await _wait(0.8)
	print("T spider dead souls ", s0, "->", Game.raid_souls())
	await _shot("n9_spider_dead")
	# 랜턴 2분만
	hud.close_modal()
	Game.raid["oil"] = 481.0
	await _wait(0.5)
	hud.close_modal()
	var st1 := Game.time_stage()
	Game.raid["oil"] = 241.0
	await _wait(0.5)
	hud.close_modal()
	var st2 := Game.time_stage()
	Game.raid["oil"] = 119.0
	for k in 30:
		hud.close_modal()
		hunter_t = minf(hunter_t, 0.05)
		await _wait(0.1)
	var hn := 0
	for m: Monster in zone.monsters:
		if m.hunter:
			hn += 1
	print("T time stage at8m=", st1, " at4m=", st2, " at2m=", Game.time_stage(), " creep_on=", Game.creep_on(), " hunters=", hn)
	await _shot("n10_time")
	get_tree().quit()


## 점검: 떠나지 않는 혼 (이슈 #18) — 확률 · 혼 만들기 · 깃들이기 조건 · 화면
func _soultest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	Game.p["level"] = 80
	print("T skill order=", Game.SKILL_ORDER, " soul vals=", Game.SKILLS["soul"]["vals"], " pts0=", Game.skill_points())
	for i in 5:
		Game.skill_up("soul")
	print("T soul rank=", Game.skill("soul"), " val=", Game.skill_val("soul"), " spent=", Game.skill_spent("soul", 5))
	# 확률: 장비 5 + 룬 8칸을 끼고 2000번 죽기 → 평균 남는 수 (30%면 3.9)
	var tot := 0
	var runs := 2000
	var eq0 := {}
	for sl: String in ItemDB.GEAR_SLOTS:
		eq0[sl] = ItemDB.make_gear(sl, 2, 5, Game.next_uid())
	eq0["ring"] = ItemDB.make_ring("ring_beast", 2, Game.next_uid())
	eq0["bag"] = ItemDB.make("bag_pouch", 0, 1, Game.next_uid())
	var runes0: Array = []
	for i in 8:
		runes0.append(ItemDB.make_rune("rune_myeol", 0, Game.next_uid()))
	for i in runs:
		Game.p["equip"] = eq0.duplicate(true)
		Game.p["runes"] = runes0.duplicate(true)
		tot += Game._roll_souls().size()
	print("T avg kept (13 worn, 30%)=", snappedf(float(tot) / runs, 0.01))
	# 초심자 장비·가방은 혼이 안 된다
	Game.soul_sure = true
	Game.p["equip"] = {"helm": ItemDB.make_starter("starter_helm", Game.next_uid()), "bag": eq0["bag"].duplicate(true), "armor": eq0["armor"].duplicate(true)}
	Game.p["runes"] = []
	print("T starter/bag excluded: kept=", Game._roll_souls().map(func(x: Dictionary) -> String: return String(x["name"])))
	# 실제로 죽기 (12-02 15:30): 혼은 낀 자리에 그대로, 능력 꺼짐
	Game.p["equip"] = eq0.duplicate(true)
	var rd1 := ItemDB.make_rune("rune_deung", 1, Game.next_uid())
	var ry2 := ItemDB.make_rune("rune_yeong", 2, Game.next_uid())
	Game.p["runes"] = []
	Game._place("rune", rd1)
	Game._place("rune", ry2)
	var pos0 := [int(rd1["gx"]), int(rd1["gy"]), int(ry2["gx"]), int(ry2["gy"])]
	var stat_before := "atk %.1f def %.1f hp %.0f" % [Game.atk(), Game.defense(), Game.max_hp()]
	Game.p["stash"] = []
	Game.p["bag"] = [ItemDB.random_junk(Game.next_uid())]
	Game.start_raid("dungeon", 600.0)
	var r := Game.die_in_raid()
	Game.soul_sure = false
	var eqd: Dictionary = Game.p["equip"]
	var rn: Array = Game.p["runes"]
	print("T died: kept=", r["souls_kept"], " lost_items=", r["lost_items"], " equip slots=", eqd.keys(), " all soul=", eqd.values().all(func(x: Dictionary) -> bool: return ItemDB.is_soul(x)), " runes=", rn.size(), " rune pos kept=", [int(rn[0]["gx"]), int(rn[0]["gy"]), int(rn[1]["gx"]), int(rn[1]["gy"])] == pos0, " stash=", (Game.p["stash"] as Array).size(), " bag=", (Game.p["bag"] as Array).size())
	print("T stats before=", stat_before, " after=atk %.1f def %.1f hp %.0f (영웅 기본만)" % [Game.atk(), Game.defense(), Game.max_hp()], " recipe=", Game.rune_recipe().is_empty())
	print("T dialog text:\n", _souls_kept_text(r["souls_kept"]))
	var s0: Dictionary = eqd["gloves"]
	print("T soul item=", s0["name"], " size=", ItemDB.size(s0), " icon=", ItemDB.icon(s0), " text=", ItemDB.stat_text(s0))
	# 또 죽기: 혼은 그대로 남는다 (확률 0이어도)
	Game.start_raid("dungeon", 600.0)
	var r3 := Game.die_in_raid()
	print("T died again: kept new=", (r3["souls_kept"] as Array).size(), " souls still=", Game.soul_items().size(), " lost_items=", r3["lost_items"])
	# 새 장갑을 끼면 혼은 가방으로
	Game.debug_set_gold(50)
	var g2 := ItemDB.make_gear("gloves", 0, 1, Game.next_uid())
	Game._place("bag", g2)
	Game.equip(int(g2["uid"]))
	print("T wear over soul: gloves=", Game.p["equip"]["gloves"]["name"], " soul in bag=", (Game.p["bag"] as Array).any(func(x: Dictionary) -> bool: return ItemDB.is_soul(x)))
	# 혼은 빼기만 가능: 가방의 장갑 혼을 다시 끼기 → 막힘 / 가방의 룬 혼을 룬 판에 놓기 → 막힘
	var gsoul: Dictionary = {}
	for x: Dictionary in Game.p["bag"]:
		if ItemDB.is_soul(x): gsoul = x
	var re_eq := Game.equip(int(gsoul["uid"]))
	var rsoul: Dictionary = (Game.p["runes"] as Array)[0]
	Game.unequip_to(int(rsoul["uid"]), "bag", -1, -1) if false else null
	var rl: Array = Game.p["runes"]
	rl.erase(rsoul)
	rsoul.erase("gx")
	rsoul.erase("gy")
	Game._place("bag", rsoul)
	var re_rune := Game.equip(int(rsoul["uid"])) or Game.accepts("rune", rsoul)
	print("T soul re-wear blocked: gear=", not re_eq, " rune=", not re_rune, " gloves still=", Game.p["equip"]["gloves"]["name"])
	(Game.p["bag"] as Array).erase(rsoul)
	Game._place("rune", rsoul) if false else null
	rsoul["gx"] = pos0[0]
	rsoul["gy"] = pos0[1]
	rl.insert(0, rsoul)
	# 되살리기: 골드 모자람 → 실패 / 넉넉 → 그 자리에서 원래 물건
	var hs: Dictionary = eqd["helm"]
	var want: Dictionary = ItemDB.soul_of(hs)
	var poor := Game.soul_restore(int(hs["uid"]))
	Game.debug_set_gold(1000)
	var ok := Game.soul_restore(int(hs["uid"]))
	var now: Dictionary = Game.p["equip"]["helm"]
	print("T restore poor=", poor, " ok=", ok, " helm=", now["name"], " ", now["def"], "/", now["hp"], " == ", want["def"], "/", want["hp"], " gold=", Game.gold(), " souls left=", Game.soul_items().size())
	var rs: Dictionary = rn[1]
	var ok2 := Game.soul_restore(int(rs["uid"]))
	var rb: Dictionary = (Game.p["runes"] as Array)[1]
	print("T rune restore ok=", ok2, " name=", rb["name"], " opts=", rb.get("opts"), " == ", ItemDB.soul_of(rs).get("opts"), " pos=", [int(rb["gx"]), int(rb["gy"])], " gold=", Game.gold())
	var bs: Dictionary = {}
	for x: Dictionary in Game.p["bag"]:
		if ItemDB.is_soul(x): bs = x
	var ok3 := Game.soul_restore(int(bs["uid"]))
	print("T bag restore ok=", ok3, " grid ok=", Game._grid_ok("bag"), " stats now=atk %.1f def %.1f hp %.0f" % [Game.atk(), Game.defense(), Game.max_hp()])
	# 화면
	Game._place("stash", ItemDB.make_gear("armor", 2, 1, Game.next_uid()))
	Game._place("stash", ItemDB.make_gear("gloves", 2, 1, Game.next_uid()))
	hud.show_skills()
	await _wait(0.3)
	await _shot("soul_1_skills")
	hud.show_lantern()
	await _wait(0.3)
	await _shot("soul_2_morkan")
	hud.show_soul_bind()
	await _wait(0.6)
	await _shot("soul_3_bind")
	hud.show_inventory(true)
	await _wait(0.6)
	await _shot("soul_4_stash")
	hud.show_inventory(false)
	await _wait(0.6)
	await _shot("soul_5_worn")
	get_tree().quit()


## 점검: 룬 조합식 (이슈 #19) — 판정 · 보너스 적용 · 세기 재기(희귀 2개 판 = 100) · 화면
func _recipetest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	# 능력 하나의 값어치 (희귀 룬 중간값 = 1)
	var worth := {"atk": 15.0, "pen": 60.0, "elite": 26.0, "def": 7.5, "hp": 115.0, "dr": 15.5, "aspd": 19.5, "crit": 13.0, "critdmg": 49.0}
	var score := func() -> float:
		var t := 0.0
		for k: String in worth:
			t += (Game.rune_sum(k) + Game.recipe_bonus(k)) / float(worth[k])
		return t
	# 기준: 희귀 멸 + 희귀 등 (조합식 없음) 500번 평균
	var N := 500
	var base := 0.0
	for i in N:
		Game.p["runes"] = [ItemDB.make_rune("rune_myeol", 2, 1), ItemDB.make_rune("rune_deung", 2, 2)]
		base += score.call()
	base /= N
	print("T base 2R score=", snappedf(base, 0.01), " recipe=", Game.rune_recipe().is_empty())
	for r: Dictionary in ItemDB.RECIPES:
		var tot := 0.0
		var hit := 0
		var cells := 0
		for i in N:
			var rs: Array = []
			var uid := 10
			for k: String in (r["need"] as Dictionary):
				var b := k.get_slice(":", 0)
				var gr := int(k.get_slice(":", 1))
				var st: Array = (ItemDB.RUNES[b]["stats"] as Array).duplicate()
				for j in int(r["need"][k]):
					uid += 1
					rs.append(ItemDB.make_rune(b, gr, uid, String(st[j % st.size()])))   # 같은 종류 일반 룬은 서로 다른 능력으로 (잘 짠 판)
			Game.p["runes"] = rs
			if i == 0:
				for it: Dictionary in rs:
					var sz := ItemDB.size(it)
					cells += sz.x * sz.y
			if String(Game.rune_recipe().get("id", "")) == String(r["id"]):
				hit += 1
			tot += score.call()
		print("T recipe ", r["name"], " cells=", cells, " on=", hit == N, " 세기=", int(roundf(tot / N / base * 100.0)), "  bonus=", ItemDB.recipe_bonus_text(r))
	# 하나만 달라도 꺼진다 / 보너스가 실제 능력에 들어가나
	Game.p["runes"] = [ItemDB.make_rune("rune_deung", 2, 1), ItemDB.make_rune("rune_yeong", 1, 2), ItemDB.make_rune("rune_myeol", 0, 3, "atk")]
	var a0 := Game.atk()
	var e0 := Game.elite_bonus()
	var as0 := Game.aspd_bonus()
	var gap: Array = ItemDB.recipe_gap(ItemDB.RECIPES[2], Game.p["runes"])
	print("T 7칸: recipe=", Game.rune_recipe().get("name", "없음"), " 사냥꾼까지 모자람=", gap)
	(Game.p["runes"] as Array).append(ItemDB.make_rune("rune_myeol", 0, 4, "pen"))
	print("T 8칸: recipe=", Game.rune_recipe().get("name", "없음"), " elite ", e0, "→", Game.elite_bonus(), " aspd ", snappedf(as0, 0.1), "→", snappedf(Game.aspd_bonus(), 0.1), " atk ", snappedf(a0, 0.1), "→", snappedf(Game.atk(), 0.1), " crit=", snappedf(Game.crit_chance(), 0.001))
	# 받는 피해 감소 상한: 일반 등 8개 (전부 받는 피해 감소)
	var dr8: Array = []
	for i in 8:
		dr8.append(ItemDB.make_rune("rune_deung", 0, 20 + i, "dr"))
	Game.p["runes"] = dr8
	print("T dr cap: raw=", Game.rune_sum("dr"), " used=", Game.rune_dr(), " taken_mult=", Game.taken_mult())
	# 화면: 사냥꾼 켜진 판 / 한 개 모자란 판
	Game.p["runes"] = []
	for sp: Array in [["rune_deung", 2, ""], ["rune_yeong", 1, ""], ["rune_myeol", 0, "atk"], ["rune_myeol", 0, "elite"]]:
		Game._place("rune", ItemDB.make_rune(String(sp[0]), int(sp[1]), Game.next_uid(), String(sp[2])))
	hud.show_inventory()
	await _wait(0.8)
	await _shot("recipe_1_on")
	hud.close_modal()
	(Game.p["runes"] as Array).pop_back()
	hud.show_inventory()
	await _wait(0.8)
	await _shot("recipe_2_near")
	get_tree().quit()

# ───────── 점검: 소울 랜턴 개편 (본체 · 부위 10단계 · 각인 · 옛 저장 변환) ─────────
func _lantern2test() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "rogue", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	Game.p["souls"] = 20000
	Game.p["soul_mid"] = 40
	Game.p["soul_big"] = 60
	Game.debug_set_gold(5000)
	for k in 30:
		Game._place("stash", ItemDB.make_orb(Game.next_uid()))
	var a0 := Game.atk()
	Game.lantern_sure = true
	for k in 12:
		Game.lantern_up("gloves")
	for k in 5:
		Game.lantern_up("armor")
	print("T gloves lv=", Game.lantern("gloves"), " text=", Game.lantern_text("gloves", 10), " atk ", snappedf(a0, 0.1), "->", snappedf(Game.atk(), 0.1), " armor=", Game.lantern_text("armor", Game.lantern("armor")))
	print("T chance 1..10=", Game.LANTERN_CHANCE, " need10=", Game.LANTERN_NEED[10])
	for k in 12:
		Game.core_up()
	print("T core lv=", Game.core_lv(), " text=", Game.core_text(Game.core_lv()), " orbs_left=", Game.orbs(), " big_left=", Game.soul_big())
	var ok1 := Game.inscribe("gloves", 5, 1)
	var ok2 := Game.inscribe("gloves", 10, 0)
	var g0 := Game.gold()
	var ok3 := Game.inscribe("gloves", 5, 0)
	var nok := Game.inscribe("helm", 5, 0)
	print("T inscribe ", ok1, ok2, ok3, " helm(no)=", nok, " swap gold -", g0 - Game.gold(), " rapid=", Game.ins_on("rapid"), " prey=", Game.ins_on("prey"), " execute=", Game.ins_on("execute"), " pending armor=", Game.ins_pending("armor"))
	# 실패: 구슬은 돌려받는다
	Game.lantern_sure = false
	var fails := 0
	var orb0 := 0
	var big0 := 0
	for tr in 20:
		Game.p["lantern"]["helm"] = 9
		Game.p["lantern_fail"] = {}
		orb0 = Game.orbs()
		big0 = Game.soul_big()
		if not Game.lantern_up("helm"):
			fails = 1
			break
	print("T after fail next chance=", Game.lantern_chance("helm"))
	print("T helm 9->10 fails=", fails, " lv=", Game.lantern("helm"), " big ", big0, "->", Game.soul_big(), " orbs ", orb0, "->", Game.orbs(), " (구슬은 성공 때만 2개)")
	# 화면
	hud._lv_sel = "core"
	hud.show_lantern()
	await _wait(0.4)
	await _shot("l1_core")
	hud._lv_sel = "gloves"
	hud.show_lantern()
	await _wait(0.4)
	await _shot("l2_gloves")
	hud._lv_ins = true
	hud.show_lantern()
	await _wait(0.4)
	await _shot("l3_inscribe")
	hud._lv_ins = false
	hud._lv_tab = true
	hud.show_lantern()
	await _wait(0.4)
	await _shot("l4_table")
	hud._lv_tab = false
	hud._lv_sel = "boots"
	Game.p["lantern"]["boots"] = 0
	hud.show_lantern()
	await _wait(0.4)
	await _shot("l5_boots0")
	hud.close_modal()
	# 옛 저장 변환
	Game.p["lantern"] = {"gloves": 20, "ring": 7, "armor": 1}
	Game.p["lantern_v"] = 1
	Game._migrate()
	print("T migrate ", Game.p["lantern"], " v=", Game.p.get("lantern_v"))
	# 출격: 기름 · 불씨
	start_raid("dungeon")
	hud.close_modal()
	await _wait(0.4)
	print("T raid oil=", Game.raid["oil"], " (840+200) light=", snappedf(light_radius(), 0.01))
	Game.p["hp"] = 5.0
	player.invuln = 0.0
	player.take_damage(9999.0, null, false)
	print("T ember dead=", player.dead, " hp=", Game.p["hp"], " used=", Game.raid.get("ember_used"))
	player.invuln = 0.0
	player.take_damage(9999.0, null, false)
	print("T ember second dead=", player.dead)
	get_tree().quit()

# ───────── 점검: 소울 랜턴 창 개편 (영혼 제련대 · 가죽 장부 · 나무 받침) ─────────
## 화면만 바뀌었으므로 화면을 찍고, 진짜 마우스로 홈 고르기·넣기·각인·단계표·혼 되살리기·창 끌기·닫기를 눌러 본다.
func _lanternuitest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	var rar := {"helm": 2, "armor": 2, "gloves": 1, "boots": 1}
	for sl: String in ItemDB.GEAR_SLOTS:
		Game.p["equip"][sl] = ItemDB.make_gear(sl, int(rar[sl]), 5, Game.next_uid())
	Game.p["equip"]["ring"] = ItemDB.make_ring("ring_beast", 2, Game.next_uid())
	Game.p["souls"] = 460
	Game.p["soul_mid"] = 2
	Game.p["soul_big"] = 1
	Game.debug_set_gold(1280)
	Game._place("stash", ItemDB.make_orb(Game.next_uid()))
	for k in 4:
		Game._place("stash", ItemDB.make_mat("spirit_ash", Game.next_uid()))
	Game._place("stash", ItemDB.make_mat("elite_core", Game.next_uid()))
	Game.p["lantern"] = {"gloves": 7, "armor": 5, "helm": 3, "boots": 1, "ring": 0}
	Game.p["lantern_core"] = 4
	Game.p["lantern_fail"] = {"gloves": 1}
	Game.p["inscribe"] = {"gloves": {"5": 0}}
	Game.p["hp"] = Game.max_hp()
	# 1) 장갑 7→8: 재료 두 가지(대형 2 · 구슬 1, 대형이 모자람) · 확률 60% + 실패 보정
	hud._lv_sel = "gloves"
	hud.show_lantern()
	await _wait(0.5)
	await _shot("u1_gloves_short")
	print("T modal kind=", hud.modal_kind, " paused=", get_tree().paused, " win=", hud._lv_win_size(), " pos=", hud._lv_win_pos())
	# 2) 진짜 마우스로 홈 누르기: 랜턴 본체 → 갑옷(각인 고를 때)
	var v: LanternView = hud._lv_view
	await _stash_click(v.global_position + v._core())
	print("T click core -> sel=", hud._lv_sel)
	await _shot("u2_core")
	v = hud._lv_view
	await _stash_click(v.global_position + (LanternView.POS["armor"] as Vector2) * v._k())
	print("T click armor -> sel=", hud._lv_sel, " pending=", Game.ins_pending("armor"))
	await _shot("u3_armor_pending")
	# 3) 「각인」 단추 → 하나 고르기
	var ib := _find_btn(hud.modal, "각인")
	if ib != null:
		await _stash_click(ib.get_global_rect().get_center())
	await _shot("u4_inscribe")
	var ob := _find_btn(hud.modal, "버팀")
	if ob != null:
		await _stash_click(ob.get_global_rect().get_center())
	print("T inscribe armor5=", Game.inscribed("armor", 5), " page ins=", hud._lv_ins)
	var bk := _find_btn(hud.modal, "돌아가기")
	if bk != null:
		await _stash_click(bk.get_global_rect().get_center())
	# 4) 단계표 (반지: 글이 가장 김)
	v = hud._lv_view
	await _stash_click(v.global_position + (LanternView.POS["ring"] as Vector2) * v._k())
	var tb := _find_btn(hud.modal, "단계표")
	if tb != null:
		await _stash_click(tb.get_global_rect().get_center())
	await _shot("u5_table_ring")
	bk = _find_btn(hud.modal, "돌아가기")
	if bk != null:
		await _stash_click(bk.get_global_rect().get_center())
	print("T table closed=", not hud._lv_tab)
	# 5) 영혼 넣기 (투구 3→4: 중형 1) → 성공 연출
	v = hud._lv_view
	await _stash_click(v.global_position + (LanternView.POS["helm"] as Vector2) * v._k())
	Game.lantern_sure = true
	var go := _find_btn(hud.modal, "영혼 넣기")
	var mid0 := Game.soul_mid()
	if go != null:
		await _stash_click(go.get_global_rect().get_center())
	Game.lantern_sure = false
	print("T helm lv=", Game.lantern("helm"), " mid ", mid0, "->", Game.soul_mid())
	await _shot("u6_helm_up")
	# 6) 제련 단추 (중형 영혼: 영혼 100 + 혼령의 재 3 + 50골드)
	var cb := _find_btn(hud.modal, "중형 영혼 제련")
	var g0 := Game.gold()
	if cb != null:
		print("T craft mid enabled=", not cb.disabled)
		await _stash_click(cb.get_global_rect().get_center())
	print("T craft mid ", mid0 - 1, "->", Game.soul_mid(), " gold -", g0 - Game.gold(), " ash left=", Game.count_base("spirit_ash"))
	# 7) 혼 되살리기: 갑옷·반지를 혼으로 만들어 놓고 목록 → 하나 되살리기
	Game.p["equip"]["armor"] = ItemDB.make_soul(Game.p["equip"]["armor"], Game.next_uid())
	Game.p["equip"]["ring"] = ItemDB.make_soul(Game.p["equip"]["ring"], Game.next_uid())
	hud.show_lantern()
	await _wait(0.3)
	var sb := _find_btn(hud.modal, "혼 되살리기")
	if sb != null:
		await _stash_click(sb.get_global_rect().get_center())
	await _shot("u7_soul_list")
	var n0: int = Game.soul_items().size()
	var rb := _find_btn(hud.modal, "착용 중")
	if rb != null:
		await _stash_click(rb.get_global_rect().get_center())
	print("T soul restore ", n0, "->", Game.soul_items().size(), " modal=", hud.modal_kind)
	await _shot("u8_soul_one_left")
	bk = _find_btn(hud.modal, "돌아가기")
	if bk != null:
		await _stash_click(bk.get_global_rect().get_center())
	# 8) 창 끌기: 장부 쇠 막대를 잡고 왼쪽 위로
	var p0: Vector2 = hud._lv_win_pos()
	var grip := p0 + Vector2(hud.LV_ALTAR + hud.LV_GAP + 120.0, 44.0)
	await _mouse_to(grip)
	var dn := InputEventMouseButton.new()
	dn.button_index = MOUSE_BUTTON_LEFT
	dn.pressed = true
	dn.position = grip
	dn.global_position = grip
	await _mouse(dn)
	await _mouse_to(grip + Vector2(-90, 24))
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = grip + Vector2(-90, 24)
	up.global_position = grip + Vector2(-90, 24)
	await _mouse(up)
	print("T drag ", p0, "->", hud._lv_win_pos(), " (기대 -90, +24)")
	await _shot("u9_moved")
	# 다시 그려도 옮긴 자리 그대로
	v = hud._lv_view
	await _stash_click(v.global_position + (LanternView.POS["boots"] as Vector2) * v._k())
	print("T after redraw pos=", hud._lv_win_pos(), " sel=", hud._lv_sel)
	hud.lv_pos = Vector2.INF
	# 9) 닫기 단추 · Esc
	var xb: Button = null
	for xc: Button in hud.modal.find_children("*", "Button", true, false):
		if xc.has_meta("close_x"):
			xb = xc
	if xb != null:
		await _stash_click(xb.get_global_rect().get_center())
	print("T closed by x=", hud.modal == null, " paused=", get_tree().paused)
	# 10) L 키 보기 전용 (받침 없음 · 단추 없음)
	hud._lv_sel = "gloves"
	hud.show_lantern("", true)
	await _wait(0.4)
	await _shot("u10_view_only")
	print("T view only: go=", _find_btn(hud.modal, "영혼 넣기") != null, " craft=", _find_btn(hud.modal, "중형 영혼 제련") != null, " kind=", hud.modal_kind)
	hud.close_modal()
	# 11) 아무것도 안 낀 새 캐릭터 · 0단계
	Game.p["equip"] = {}
	Game.p["lantern"] = {}
	Game.p["lantern_core"] = 0
	Game.p["souls"] = 12
	hud._lv_sel = "core"
	hud.show_lantern()
	await _wait(0.4)
	await _shot("u11_fresh")
	hud.close_modal()
	# 12) 다섯 혼이 모두 켜진 모습
	Game.p["lantern"] = {"gloves": 10, "armor": 8, "helm": 6, "boots": 4, "ring": 2}
	Game.p["lantern_core"] = 7
	Game.p["inscribe"] = {"gloves": {"5": 0, "10": 1}, "armor": {"5": 1}}
	Game.p["souls"] = 2400
	hud._lv_sel = "helm"
	hud.show_lantern()
	await _wait(0.6)
	await _shot("u12_all_lit")
	hud.close_modal()
	get_tree().quit()

## 글자가 들어간 단추 찾기 (단추 안 글 상자도 본다)
func _find_btn(n: Node, text: String) -> Button:
	if n == null:
		return null
	if n is Button and (n as Button).is_visible_in_tree():
		if (n as Button).text.contains(text):
			return n as Button
		for c: Node in n.find_children("*", "Label", true, false):
			if (c as Label).text.contains(text):
				return n as Button
	for c: Node in n.get_children():
		var r := _find_btn(c, text)
		if r != null:
			return r
	return null

# ───────── 점검: 창고 창 아래 설명이 길어도 창이 옆으로 넓어지지 않는다 ─────────
func _invwtest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	var r1: Dictionary = ItemDB.make_rune("rune_deung", 2, Game.next_uid())
	var r2: Dictionary = ItemDB.make_rune("rune_yeong", 1, Game.next_uid())
	Game._place("bag", r1)
	Game._place("bag", r2)
	hud.show_inventory(true)
	await _wait(0.3)
	var w0: float = hud.modal.get_child(0).size.x if hud.modal != null else 0.0
	await _shot("w0_none")
	for it: Dictionary in [r1, r2]:
		hud._select_item(int(it["uid"]), "bag")
		await _wait(0.3)
		print("T inv width none=", w0, " sel=", hud.modal.get_child(0).size.x)
		await _shot("w_sel_%d" % int(it["rarity"]))
	# 가방(I) · 장비(U) 따로 열기
	hud.close_modal()
	hud.show_inventory()
	await _wait(0.3)
	print("T bag only: eq=", hud.inv_eq, " bag=", hud.inv_bag, " w=", hud.modal.get_child(0).size.x)
	await _shot("w_bag")
	hud._select_item(int(r2["uid"]), "bag")
	await _wait(0.3)
	await _shot("w_bag_sel")
	hud.close_modal()
	hud.show_equipment()
	await _wait(0.3)
	print("T equip only: eq=", hud.inv_eq, " bag=", hud.inv_bag, " w=", hud.modal.get_child(0).size.x)
	await _shot("w_equip")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_I
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(0.4)
	print("T both: eq=", hud.inv_eq, " bag=", hud.inv_bag, " w=", hud.modal.get_child(0).size.x)
	await _shot("w_both")
	var ev2 := InputEventKey.new()
	ev2.physical_keycode = KEY_U
	ev2.pressed = true
	Input.parse_input_event(ev2)
	await _wait(0.4)
	print("T after U: eq=", hud.inv_eq, " bag=", hud.inv_bag, " modal=", hud.modal != null)
	Input.parse_input_event(ev)
	await _wait(0.4)
	print("T after I: modal=", hud.modal != null)
	get_tree().quit()

# ───────── 점검: 덤불 비밀 · 기둥/상자 · 층별 특성 · 갈림길 · 조합식 맞추기 (12-02) ─────────
func _bushtest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	# 조합식 맞추기: 판에 일반 멸 1(처음 지급) + 가방에 「수호의 창」 재료(희귀 등 · 고급 멸 · 고급 영)
	for mk: Array in [["rune_deung", 2], ["rune_myeol", 1], ["rune_yeong", 1]]:
		Game._place("bag", ItemDB.make_rune(String(mk[0]), int(mk[1]), Game.next_uid()))
	var spear: Dictionary = ItemDB.RECIPES[0]
	print("T recipe can=", Game.recipe_can(spear), " on_before=", Game.rune_recipe().get("id", "-"), " bag=", Game._list("bag").size(), " board=", Game._list("rune").size())
	hud.show_equipment()
	await _wait(0.3)
	await _shot("b1_recipe_can")
	hud._fit_recipe("spear")
	await _wait(0.3)
	print("T recipe on_after=", Game.rune_recipe().get("id", "-"), " bag=", Game._list("bag").size(), " board=", Game._list("rune").size(), " can_again=", Game.recipe_can(spear))
	await _shot("b2_recipe_on")
	# 가방이 꽉 차면 바꾸지 않는다
	Game._list("bag").clear()
	Game._list("rune").clear()
	Game._place("rune", ItemDB.make_rune("rune_myeol", 2, Game.next_uid()))
	Game._place("rune", ItemDB.make_rune("rune_myeol", 2, Game.next_uid()))
	for mk: Array in [["rune_deung", 2], ["rune_myeol", 1], ["rune_yeong", 1]]:
		Game._place("bag", ItemDB.make_rune(String(mk[0]), int(mk[1]), Game.next_uid()))
	var guard := 0
	while guard < 60 and Game._place("bag", ItemDB.make_rune("rune_yeong", 0, Game.next_uid())):
		guard += 1
	var b0 := Game._list("bag").size()
	var ok_full := Game.recipe_apply(spear)
	print("T recipe full bag: applied=", ok_full, " bag same=", Game._list("bag").size() == b0, " board=", Game._list("rune").size())
	Game._list("bag").clear()
	hud.close_modal()
	# 미궁: 덤불 비밀 · 기둥/상자 겹침
	var overlap := 0
	var chests := 0
	var bc := 0
	var bm := 0
	var clumps := 0
	for i in 12:
		start_raid("dungeon")
		await _wait(0.15)
		hud.close_modal()
		var dz := zone as DungeonZone
		bc += dz.bush_chests
		bm += dz.bush_mons
		clumps += int(dz.terrain_count["bush"])
		for it: Dictionary in dz.interactables:
			if it.has("chest"):
				chests += 1
				for it2: Dictionary in dz.interactables:
					if it2 != it and (it2["pos"] as Vector3).distance_to(it["pos"]) < 0.9:
						overlap += 1
		if i < 11:
			Game.give_up_raid()
			goto_zone("village")
			await _wait(0.1)
			hud.close_modal()
	print("T 12 mazes: bush clumps=", clumps, " bush chests=", bc, " bush monsters=", bm, " chests=", chests, " overlaps=", overlap)
	# 숨은 몬스터: 밖에서는 안 보이고 가만히, 들어서면 덮친다
	var dz2 := zone as DungeonZone
	var hm: Monster = null
	var tries := 0
	while hm == null and tries < 30:
		for m: Monster in zone.monsters:
			if m.bush_hide:
				hm = m
		if hm == null:
			tries += 1
			Game.give_up_raid()
			goto_zone("village")
			await _wait(0.05)
			start_raid("dungeon")
			await _wait(0.1)
			hud.close_modal()
	if hm != null:
		Game.debug_god = true if "debug_god" in Game else false
		player.position = hm.position + Vector3(4.0, 0, 0)
		await _wait(0.6)
		print("T hidden mon far: state=", hm.state, " visible=", hm.visible, " hide=", hm.bush_hide)
		player.position = hm.position + Vector3(0.9, 0, 0)
		await _wait(0.6)
		print("T hidden mon near: state=", hm.state, " visible=", hm.visible, " hide=", hm.bush_hide)
		await _shot("b3_bush_ambush")
	else:
		print("T hidden mon: none found")
	# 층별 특성 · 갈림길
	var same := 0
	var kinds := {}
	var shown := [0, 0, 0]
	var same_kind := 0
	var boss5 := 0
	var N := 400
	for i in N:
		Game.raid["depth"] = 1 + (i % 6)
		var m0: Array = (Game.raid["mods"] as Array).duplicate()
		Game.go_deeper()
		var m1: Array = Game.raid["mods"]
		for id: String in m1:
			if m0.has(id):
				same += 1
		var fk: Array = Game.raid["fork"]
		for d: Dictionary in fk:
			kinds[d["kind"]] = int(kinds.get(d["kind"], 0)) + 1
		shown[int(bool(fk[0]["shown"])) + int(bool(fk[1]["shown"]))] += 1
		if String(fk[0]["kind"]) == String(fk[1]["kind"]):
			same_kind += 1
		if Game.depth() % 5 == 0 and (String(fk[0]["kind"]) == "boss" or String(fk[1]["kind"]) == "boss"):
			boss5 += 1
	print("T ", N, " descents: repeated mods=", same, " kinds=", kinds, " shown 0/1/2=", shown, " same kind=", same_kind, " boss on x5 floors=", boss5)
	Game.raid["depth"] = 1
	descend()
	await _wait(0.4)
	print("T fork=", Game.raid["fork"], " mods_off=", Game.mods_off, " mods=", Game.raid["mods"], " has_mod any=", Game.has_mod(String(Game.raid["mods"][0])) if not (Game.raid["mods"] as Array).is_empty() else false)
	await _shot("b4_fork")
	enter_fork(0)
	await _wait(0.4)
	print("T entered zone=", zone.zone_id, " mods_off=", Game.mods_off)
	await _shot("b5_after_fork")
	get_tree().quit()

## 서리의 반지 점검 (12-02): 옛 갈증의 반지 변환 · 확률 · 느려짐 · 정예 절반
func _frosttest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	# 옛 저장: 낀 반지·가방·혼 속 갈증의 반지
	var old := {"uid": Game.next_uid(), "base": "ring_thirst", "name": "갈증의 반지", "slot": "ring", "rarity": 2, "ilvl": 1, "atk": 0.0, "def": 0.0, "hp": 0.0, "leech": 1.5, "sp": "grit"}
	Game.p["equip"]["ring"] = old
	var old_b := old.duplicate(true)
	old_b["rarity"] = 0
	old_b["uid"] = Game.next_uid()
	Game.p["bag"] = [old_b]
	var sl := {"uid": Game.next_uid(), "base": "soul", "name": "갈증의 반지의 혼", "slot": "material", "rarity": 1, "of": old.duplicate(true)}
	(sl["of"] as Dictionary)["rarity"] = 1
	Game.p["stash"] = [sl]
	Game._migrate()
	var e: Dictionary = Game.p["equip"]["ring"]
	print("T equip ", e["base"], " ", e["name"], " frost=", e.get("frost"), " leech=", e.get("leech"), " sp=", e.get("sp"))
	var b: Dictionary = (Game.p["bag"] as Array)[0]
	print("T bag ", b["base"], " frost=", b.get("frost"))
	var so: Dictionary = ((Game.p["stash"] as Array)[0] as Dictionary)["of"]
	print("T soul-of ", so["base"], " frost=", so.get("frost"), " icon=", ItemDB.icon((Game.p["stash"] as Array)[0]))
	print("T soul name=", ((Game.p["stash"] as Array)[0] as Dictionary)["name"])
	for rb: String in ItemDB.RING_ORDER:
		var rs := ItemDB.make_soul(ItemDB.make_ring(rb, 0, Game.next_uid()), Game.next_uid())
		print("T ring soul icon ", rb, " -> ", ItemDB.icon(rs), " file=", ItemDB.has_soul_icon(rb))
	print("T text: ", ItemDB.stat_text(e))
	print("T chance rare=", Game.frost_chance())
	Game.p["lantern"]["ring"] = 10
	print("T chance rare + ring soul 10=", snappedf(Game.frost_chance(), 0.001), " (cap 0.3)")
	Game.p["lantern"]["ring"] = 0
	# 뽑기: 서리의 반지 비중
	var cnt := {}
	for i in 4000:
		var r := ItemDB.random_ring(0, Game.next_uid())
		cnt[r["base"]] = int(cnt.get(r["base"], 0)) + 1
	print("T ring drop mix=", cnt)
	# 실제로 때리기
	start_raid("dungeon")
	hud.close_modal()
	await _wait(0.4)
	player.invuln = 999.0
	var ms: Array = zone.monsters.filter(func(x: Monster) -> bool: return not x.dead and not x.is_boss)
	if ms.is_empty():
		print("T no monster")
		get_tree().quit()
		return
	var m: Monster = ms[0]
	m.max_hp = 1e9
	m.hp = 1e9
	var hits := 0
	var chilled := 0
	for i in 2000:
		m.frost_t = 0.0
		deal(m, 0.01, Vector3(1, 0, 0), 0.0, 0.0)
		hits += 1
		if m.frost_t > 0.0:
			chilled += 1
	print("T hits=", hits, " chilled=", chilled, " rate=", snappedf(float(chilled) / hits, 0.001), " (기대 0.18)")
	m.frost_t = 0.0
	m.chill(1.5)
	print("T normal frost_t=", m.frost_t)
	m.frost_t = 0.0
	m.elite = true
	var t2 := 0.0
	for i in 300:
		deal(m, 0.01, Vector3(1, 0, 0), 0.0, 0.0)
		t2 = maxf(t2, m.frost_t)
		if t2 > 0.0:
			break
	print("T elite frost_t=", t2, " (0.75)")
	# 실제 이동 속도: 1초 동안 움직인 거리 비교
	m.elite = false
	m.stun = 0.0
	var p0 := m.position
	m.frost_t = 0.0
	m._move(Vector3(1, 0, 0), 4.0, 0.1)
	var d_norm := (m.position - p0).length()
	p0 = m.position
	m.frost_t = 1.0
	m._move(Vector3(1, 0, 0), 4.0, 0.1)
	var d_frost := (m.position - p0).length()
	print("T move normal=", snappedf(d_norm, 0.001), " frost=", snappedf(d_frost, 0.001), " ratio=", snappedf(d_frost / maxf(0.0001, d_norm), 0.01))
	get_tree().quit()

# ───────── 점검: 가방·장비 창 개편 (가안 B) 화면 ─────────
func _find_tip(n: Node, uid: int) -> Control:
	if n is ItemTipButton and not (n as ItemTipButton).tip_it.is_empty() and int((n as ItemTipButton).tip_it["uid"]) == uid:
		return n as Control
	for c: Node in n.get_children():
		var r := _find_tip(c, uid)
		if r != null:
			return r
	return null

func _mouse_to(p: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = p
	mm.global_position = p
	Input.parse_input_event(mm)
	await _wait(0.25)

func _invbtest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	var eq: Dictionary = Game.p["equip"]
	eq["helm"] = ItemDB.make_gear("helm", 2, 5, Game.next_uid())
	eq["armor"] = ItemDB.make_gear("armor", 1, 3, Game.next_uid())
	eq["ring"] = ItemDB.make_ring("ring_beast", 2, Game.next_uid())
	eq["bag"] = ItemDB.make("bag_raider", 0, 1, Game.next_uid())
	Game._list("rune").clear()
	for mk: Array in [["rune_deung", 2], ["rune_myeol", 1], ["rune_myeol", 0]]:
		Game._place("rune", ItemDB.make_rune(String(mk[0]), int(mk[1]), Game.next_uid()))
	var sel_it: Dictionary = ItemDB.make_rune("rune_yeong", 1, Game.next_uid())
	Game._place("bag", ItemDB.make_rune("rune_yeong", 2, Game.next_uid()))
	Game._place("bag", ItemDB.make_gear("boots", 1, 4, Game.next_uid()))
	Game._place("bag", sel_it)
	Game._place("bag", ItemDB.make_gear("gloves", 2, 5, Game.next_uid()))
	Game.debug_set_gold(1280)
	hud.show_inventory()
	await _wait(0.4)
	await _shot("v0_bag_only")
	hud.close_modal()
	hud.show_equipment()
	await _wait(0.4)
	await _shot("v0_eq_only")
	hud._inv_open(false)
	await _wait(0.5)
	await _shot("v1_inv_b")
	hud._select_item(int(sel_it["uid"]), "bag")
	await _wait(0.4)
	await _shot("v2_inv_b_sel")
	# (12-02 17:52) 올려 둔 물건에 R 회전 · P 판매, 창 윗부분 끌어 옮기기
	var tb := _find_tip(hud.modal, int(sel_it["uid"]))
	await _mouse_to(tb.get_global_rect().get_center())
	print("T hover=", hud._hover_item(), " hint=", (tb as ItemTipButton).tip_hint)
	_key(KEY_R)
	await _wait(0.3)
	print("T rot after R=", int(hud._find_any(int(sel_it["uid"]), "bag").get("rot", 0)))
	await _mouse_to(_find_tip(hud.modal, int(sel_it["uid"])).get_global_rect().get_center())
	_key(KEY_P)
	await _wait(0.3)
	print("T ask box after P=", is_instance_valid(hud._discard_box))
	await _shot("v7_p_sell")
	hud._close_discard_box()
	var w_eq: Control = hud.modal.get_child(0) if hud.inv_top == "bag" else hud.modal.get_child(1)
	var p0 := w_eq.position
	var gp := w_eq.global_position + Vector2(300, 30)
	await _mouse_to(gp)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = gp
	mb.global_position = gp
	Input.parse_input_event(mb)
	await _wait(0.1)
	await _mouse_to(gp + Vector2(-90, 24))
	var mb2 := mb.duplicate() as InputEventMouseButton
	mb2.pressed = false
	mb2.position = gp + Vector2(-90, 24)
	mb2.global_position = mb2.position
	Input.parse_input_event(mb2)
	await _wait(0.2)
	print("T window moved ", p0, " -> ", hud.inv_pos, " top=", hud.inv_top)
	await _mouse_to(Vector2(640, 700))
	await _shot("v8_moved")
	hud.inv_pos.clear()
	# 조합표 보기
	hud.inv_recipes = true
	hud._show_inv()
	await _wait(0.4)
	await _shot("v6_recipes")
	hud.inv_recipes = false
	# 가방을 벗으면 줄이 줄어든다: 겉 그림·틀 크기는 그대로, 아래만 빈다
	hud.close_modal()
	var bag_it: Dictionary = eq["bag"]
	eq.erase("bag")
	print("T no bag dims=", Game._dims("bag"))
	hud.show_inventory()
	await _wait(0.5)
	await _shot("v4_inv_b_nobag")
	hud.close_modal()
	eq["bag"] = bag_it
	hud.show_inventory(true)
	await _wait(0.5)
	await _shot("v5_stash")
	hud.close_modal()
	start_raid("dungeon")
	await _wait(0.3)
	hud.close_modal()
	hud.show_inventory()
	await _wait(0.5)
	await _shot("v3_inv_b_raid")
	get_tree().quit()

## 판매 확인 점검 (12-02): 고급·희귀·재료·혼은 묻고, 일반·귀중품·잡동사니는 바로
func _click_box_btn(idx: int) -> void:
	var b: Button = hud._discard_box.find_children("*", "Button", true, false)[idx]
	var c := b.get_global_rect().get_center()
	for prs in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = prs
		ev.position = c
		ev.global_position = c
		await _mouse(ev)
	await _wait(0.2)

func _selltest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	(Game.p["bag"] as Array).clear()
	var common := ItemDB.make_gear("helm", 0, 3, Game.next_uid())
	var rare := ItemDB.make_gear("armor", 2, 3, Game.next_uid())
	var good := ItemDB.make_gear("gloves", 1, 3, Game.next_uid())
	var junk := ItemDB.random_junk(Game.next_uid())
	for it: Dictionary in [common, rare, good, junk]:
		Game.add_item(it)
	hud._shop_sell_open()
	await _wait(0.4)
	var g0 := Game.gold()
	print("T needs_ask common=", hud._sell_needs_ask(common), " rare=", hud._sell_needs_ask(rare), " good=", hud._sell_needs_ask(good), " junk=", hud._sell_needs_ask(junk))
	# 일반: 바로 팔림
	hud._select_item(int(common["uid"]), "bag")
	hud._sell_one(hud._sell_sel)
	await _wait(0.2)
	print("T common sold_now=", Game.gold() > g0, " box=", is_instance_valid(hud._discard_box))
	# 희귀: 묻고 → 그만둔다 → 그대로
	g0 = Game.gold()
	hud._select_item(int(rare["uid"]), "bag")
	hud._sell_one(hud._sell_sel)
	await _wait(0.3)
	print("T rare ask box=", is_instance_valid(hud._discard_box), " gold_same=", Game.gold() == g0)
	await _shot("sell_ask")
	await _click_box_btn(1)
	print("T rare cancel box_gone=", not is_instance_valid(hud._discard_box), " gold_same=", Game.gold() == g0, " bag=", (Game.p["bag"] as Array).size())
	# 희귀: 묻고 → 판매한다
	hud._select_item(int(rare["uid"]), "bag")
	hud._sell_one(hud._sell_sel)
	await _wait(0.3)
	await _click_box_btn(0)
	print("T rare confirm box_gone=", not is_instance_valid(hud._discard_box), " gold_up=", Game.gold() > g0, " bag=", (Game.p["bag"] as Array).size())
	# 모두 판매: 고급이 섞이면 한 번 묻는다 / 잡동사니만이면 바로
	g0 = Game.gold()
	Game.to_sell(int(junk["uid"]), "bag")
	hud._sell_all()
	await _wait(0.2)
	print("T sell_all junk only now=", Game.gold() > g0, " box=", is_instance_valid(hud._discard_box))
	g0 = Game.gold()
	Game.to_sell(int(good["uid"]), "bag")
	hud._show_inv()
	await _wait(0.2)
	hud._sell_all()
	await _wait(0.3)
	print("T sell_all good ask box=", is_instance_valid(hud._discard_box), " gold_same=", Game.gold() == g0)
	await _shot("sell_all_ask")
	await _click_box_btn(0)
	print("T sell_all confirm gold_up=", Game.gold() > g0, " left=", Game.sell_items.size())
	get_tree().quit()


## 디버그 패널·시험방 점검 (12-02): 패널의 모든 단추를 실제로 눌러 오류가 없는지 + 시험방 들고 나기
func _panel_buttons() -> Array:
	return hud.dbg_panel._list.find_children("*", "Button", true, false)

func _panel_press(text: String) -> bool:
	for b: Button in _panel_buttons():
		if b.text == text and not b.disabled:
			b.pressed.emit()
			return true
	return false

func _dbg2test() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	Game.debug_on = true
	hud.open_debug_panel()
	for k: String in hud.dbg_panel.folded:
		hud.dbg_panel.folded[k] = false
	await _wait(0.5)
	print("T panel visible=", hud.dbg_panel.visible, " open=", hud.dbg_panel.open, " buttons=", _panel_buttons().size(), " paused=", get_tree().paused)
	await _shot("p0_home")
	# 접기·펴기
	hud.dbg_panel.toggle()
	await _wait(0.2)
	print("T folded box_visible=", hud.dbg_panel._box.visible)
	hud.dbg_panel.toggle()
	await _wait(0.2)
	# 은신처: 미궁 전용 단추는 꺼져 있어야 한다
	var dis := 0
	for b: Button in _panel_buttons():
		if b.disabled:
			dis += 1
	print("T home disabled=", dis)
	# 시험방 들어가기: 들어가기 전 상태 기억
	var g0 := Game.gold()
	var lv0: int = Game.level()
	var bag0 := (Game.p["bag"] as Array).size()
	print("T enter=", _panel_press("시험방 들어가기"))
	await _wait(0.8)
	print("T test zone=", zone is TestZone, " raid=", Game.in_raid(), " test=", Game.debug_test, " grid=", zone.gw, "x", zone.gh, " monsters=", zone.monsters.size(), " traps=", zone.traps.size(), " oil_hold=", Game.debug_oil_hold)
	var oil0 := float(Game.raid["oil"])
	await _wait(1.0)
	print("T oil held=", is_equal_approx(oil0, float(Game.raid["oil"])))
	await _shot("p1_room")
	# 모든 단추를 한 번씩 누른다 (나가기·끄기·죽기·층 이동은 뒤에 따로)
	Game.debug_god = true
	var skip := ["시험방 나가기 (원래대로)", "디버그 끄기", "바로 죽기", "다음 층으로", "방 비우고 다시 만들기", "이 층 다시 만들기", "미궁 레벨 +1", "모두 지우기", "모두 처치", "함정 지우기", "바닥 물건 지우기"]
	var names: Array = []
	for b: Button in _panel_buttons():
		if not b.disabled and not skip.has(b.text) and not b.text.begins_with("▼") and not b.text.begins_with("▶") and not b.text.begins_with("무적") and not names.has(b.text):
			names.append(b.text)
	var pressed := 0
	for nm: String in names:
		var mc0 := zone.monsters.size()
		if _panel_press(nm):
			pressed += 1
		await get_tree().process_frame
		await get_tree().process_frame
		if hud.modal != null:
			print("T   modal after [", nm, "] kind=", hud.modal_kind)
			hud.close_modal()
		if get_tree().paused or player.dead or Engine.time_scale != 1.0:
			print("T   !! after [", nm, "] paused=", get_tree().paused, " dead=", player.dead, " ts=", Engine.time_scale, " modal=", hud.modal_kind)
			get_tree().paused = false
	await _wait(0.5)
	print("T pressed=", pressed, "/", names.size(), " monsters=", zone.monsters.size(), " traps=", zone.traps.size(), " interact=", zone.interactables.size(), " mods=", Game.raid.get("mods", []), " depth=", Game.depth())
	await _shot("p2_spawned")
	# 소환 수량·정예 (함정에 죽은 몬스터로 미궁 레벨이 올라 능력 고르기 창이 떠 있으면 닫는다 — 그 창은 게임을 멈춘다)
	print("T perk modal after kills=", hud.modal_kind, " paused=", get_tree().paused)
	main_dbg_reset()
	hud.dbg_panel.spawn_n = 5
	hud.dbg_panel.spawn_elite = true
	dbg_spawn("skeleton", 5, true)
	var el := 0
	for m: Monster in zone.monsters:
		if m.elite:
			el += 1
	print("T spawn 5 elite skeleton -> monsters=", zone.monsters.size(), " elite=", el)
	dbg_spawn("rat", 10, false)
	var el2 := 0
	for m: Monster in zone.monsters:
		if m.elite:
			el2 += 1
	print("T spawn 10 plain rat -> monsters=", zone.monsters.size(), " elite still=", el2)
	print("T clear monsters=", dbg_clear("monsters"), " left=", zone.monsters.size())
	for td: Array in DebugPanel.TRAPS:
		dbg_trap(String(td[0]))
	print("T traps=", zone.traps.size(), " clear=", dbg_clear("traps"), " left=", zone.traps.size())
	# 기름 맞추기 · 특성 켜고 끄기 · 황혼
	dbg_oil(121.0)
	dbg_mod("fog")
	print("T oil=", Game.raid["oil"], " fog=", Game.has_mod("fog"))
	dbg_mod("fog")
	main_dbg_reset()
	dbg_dusk_here()
	print("T dusk phase=", dusk_phase, " mod=", Game.has_mod("dusk"))
	await _wait(2.0)
	print("T dusk after 2s phase=", dusk_phase, " paused=", get_tree().paused, " dead=", player.dead, " zone=", zone.zone_id, " calm=", zone.calm, " hasmod=", Game.has_mod("dusk"), " view_on=", view_on)
	Game.raid["mods"] = []
	await _wait(0.2)
	# 방 다시 만들기
	dbg_spawn("skeleton", 3, false)
	dbg_rebuild()
	await _wait(0.6)
	print("T rebuild zone=", zone is TestZone, " monsters=", zone.monsters.size())
	# 시험방에서 물건·골드를 잔뜩 받고 죽어도, 끝내면 원래대로
	Game.add_gold(5000)
	Game.debug_give_item("gear", "armor")
	main_dbg_reset()
	Game.debug_god = false
	Game.soul_sure = true
	dbg_die()
	await _wait(3.2)
	hud.close_modal()
	print("T died -> zone=", zone.zone_id, " raid=", Game.in_raid(), " test=", Game.debug_test)
	print("T re-enter=", dbg_enter_test(), " zone=", zone is TestZone)
	await _wait(0.5)
	dbg_exit_test()
	await _wait(0.5)
	print("T exit zone=", zone.zone_id, " raid=", Game.in_raid(), " test=", Game.debug_test, " gold_same=", Game.gold() == g0, " lv_same=", Game.level() == lv0, " bag_same=", (Game.p["bag"] as Array).size() == bag0)
	await _shot("p3_back")
	# 진짜 미궁에서도 패널이 돈다
	start_raid("dungeon")
	hud.close_modal()
	await _wait(0.8)
	print("T real raid enter_test refused=", not dbg_enter_test())
	dbg_spawn("spider", 1, false)
	dbg_trap("spike")
	dbg_chest(2)
	dbg_bush()
	await _wait(0.5)
	await _shot("p4_dungeon")
	print("T dungeon ok monsters=", zone.monsters.size())
	# 끄기
	Game.debug_off()
	await _wait(0.3)
	print("T off panel visible=", hud.dbg_panel.visible)
	get_tree().quit()

func main_dbg_reset() -> void:
	Game.raid["pending"] = 0
	hud.close_modal()
	get_tree().paused = false
	dbg_clear("monsters")
	dbg_clear("traps")
	Game.raid["mods"] = []
	Game.raid["depth"] = 1


## 벽·물건 겹침 점검 (12-02): 기둥·상자·내려가는 길 같은 「놓인 물건」 칸이 벽 덩어리로 그려지지 않는지, 상자가 기둥에서 떨어져 있는지
func _walltest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	var bad_wall := 0
	var near_pillar := 0
	var chests := 0
	var props := 0
	var shot_pos := Vector3.INF
	for run in 8:
		start_raid("dungeon")
		hud.close_modal()
		await _wait(0.3)
		var dz: DungeonZone = zone
		# 방·통로를 판 뒤에 막힌 칸 = 놓인 물건
		for zc in dz.gh:
			for x in dz.gw:
				var i := zc * dz.gw + x
				if dz.blocked[i] != 0 and dz.wall_snap[i] == 0:
					props += 1
					if dz._is_wall_cell(x, zc):
						bad_wall += 1
		for it: Dictionary in dz.interactables:
			if not it.get("chest", false) or it.has("bush"):
				continue
			chests += 1
			var cp: Vector3 = it["pos"]
			var cx := int(cp.x)
			var cz := int(cp.z)
			var touch := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				var j := (cz + d.y) * dz.gw + cx + d.x
				if dz.blocked[j] != 0 and dz.wall_snap[j] == 0:
					touch = true
			if touch:
				near_pillar += 1
			# 기둥이 있는 보물 방의 상자 앞에서 한 장 찍는다
			if shot_pos == Vector3.INF and dz.blocked[(cz) * dz.gw + cx - 2] != 0 and dz.wall_snap[cz * dz.gw + cx - 2] == 0:
				shot_pos = cp + Vector3(0.5, 0, 2.0)
		if shot_pos != Vector3.INF and shot_pos != Vector3.ZERO:
			player.invuln = 999.0
			for m: Monster in zone.monsters.duplicate():
				m.queue_free()
			zone.monsters.clear()
			player.position = shot_pos
			cam_target = player.position
			hud.close_modal()
			get_tree().paused = false
			hud._dbg_reveal()
			await _wait(1.5)
			hud.close_modal()
			hud.logs.clear()
			hud.title_t = 99.0
			await _wait(0.3)
			await _shot("wall_chest")
			# 「보물 방」 글자: 글자 밑에 서면 숨고, 멀어지면 보인다
			for lb: Dictionary in zone.labels:
				if bool(lb.get("dodge", false)) and (lb["pos"] as Vector3).distance_to(player.position) < 12.0:
					var lp: Vector3 = lb["pos"]
					for dd: float in [1.0, 1.8, 2.6]:
						player.position = Vector3(lp.x - dd, 0, lp.z - dd)
						await _wait(0.6)
						var lsp: Vector2 = world_to_screen(lp)
						var feet: Vector2 = world_to_screen(player.position)
						var head: Vector2 = world_to_screen(player.position + Vector3(0, 2.3, 0))
						print("T label d=", dd, " label_y-feet_y=", int(lsp.y - feet.y), " label_y-head_y=", int(lsp.y - head.y), " dx=", int(lsp.x - feet.x))
						await _shot("label_under_%d" % int(dd * 10.0))
					player.position = Vector3(lp.x - 2.5, 0, lp.z + 2.5)
					await _wait(0.6)
					await _shot("label_side")
					break
			shot_pos = Vector3.ZERO   # 한 번만
		give_up()
		hud.close_modal()
		await _wait(0.2)
	print("T walltest runs=8 props=", props, " drawn_as_wall=", bad_wall, " chests=", chests, " chest_touching_prop=", near_pillar, " shot=", shot_pos == Vector3.ZERO)
	get_tree().quit()


# ───────── 점검: 창고 창 = 나무 궤짝 그림 (12-02 18:07) ─────────
## 화면 찍기 + 진짜 마우스로 넣고 빼기 · 우클릭 · 「창고 정리」 · 스크롤 · 창 끌기 · 닫기
func _stash_click(c: Vector2, btn := MOUSE_BUTTON_LEFT) -> void:
	await _mouse_to(c)
	for prs in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = btn
		ev.pressed = prs
		ev.position = c
		ev.global_position = c
		await _mouse(ev)
	await _wait(0.25)

## 가방 스크롤 (12-04 팀장님 「진행해」): ① 물건을 옮겨도 보던 줄 그대로 ② 휠 한 칸 = 한 줄
func _bagscrolltest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	Game.p["bag_up"] = 3
	Game.p["equip"]["bag"] = ItemDB.make("bag_raider", 0, 1, Game.next_uid())
	var rows := Game.bag_rows()
	var ring: Dictionary = ItemDB.make_ring("ring_frost", 1, Game.next_uid())
	Game._place("bag", ring)
	hud.show_inventory()
	await _wait(0.4)
	print("T rows=", rows, " view_h=", hud._bag_sc.size.y, " max_scroll=", (rows - 5) * 54)
	# ① 두 줄 내려 둔 채 물건을 옮긴다 (진짜 마우스로 같은 가방 안 다른 칸에)
	hud._bag_sc.scroll_vertical = 108
	await _wait(0.3)
	var to: Vector2 = hud._bag_sc.global_position + Vector2(4 * 54 + 27, 4 * 54 + 27)
	var ok := await _drag_to(int(ring["uid"]), to)
	await _wait(0.3)
	print("T move ok=", ok, " moved=", int(ring.get("gy", -1)), " scroll after move=", hud._bag_sc.scroll_vertical, " (want 108)")
	hud._show_inv()
	await _wait(0.3)
	print("T scroll after redraw=", hud._bag_sc.scroll_vertical, " (want 108)")
	await _shot("b1_kept")
	# ② 휠 한 칸 = 한 줄
	hud._bag_sc.scroll_vertical = 0
	await _wait(0.2)
	var wc: Vector2 = hud._bag_sc.global_position + Vector2(100, 100)
	await _mouse_to(wc)
	for step in 2:
		for prs in [true, false]:
			var wv := InputEventMouseButton.new()
			wv.button_index = MOUSE_BUTTON_WHEEL_DOWN
			wv.pressed = prs
			wv.position = wc
			wv.global_position = wc
			wv.factor = 1.0
			await _mouse(wv)
		await _wait(0.2)
		print("T wheel ", step + 1, " -> ", hud._bag_sc.scroll_vertical, " (want ", (step + 1) * 54, ")")
	await _shot("b2_wheel")
	get_tree().quit()

func _stashtest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	seed(7)
	var kinds := ["gear0", "gear1", "gear2", "ring", "rune", "valuable", "junk", "orb", "ash", "core", "rune", "gear2", "valuable", "rune", "gear1", "junk", "ring", "rune", "gear0", "valuable", "gear2", "rune"]
	for k: String in kinds:
		var before: Array = Game.p["bag"].duplicate()
		Game.debug_give_kind(k)
		for it: Dictionary in Game.p["bag"].duplicate():
			if not before.has(it):
				Game.p["bag"].erase(it)
				if not Game._place("stash", it):
					Game._place("bag", it)
	var ring: Dictionary = ItemDB.make_ring("ring_frost", 1, Game.next_uid())
	var junk: Dictionary = ItemDB.random_junk(Game.next_uid())
	Game._place("bag", ring)
	Game._place("bag", junk)
	Game.debug_give_kind("valuable")
	var n_stash0: int = Game.p["stash"].size()
	var n_bag0: int = Game.p["bag"].size()
	hud.show_inventory(true)
	await _wait(0.4)
	var sw: Control = hud._stash_sc.get_parent()
	print("T stash win size=", sw.size, " pos=", sw.position, " children=", hud.modal.get_child_count(), " rows=", Game.stash_rows(), " used=", Game.cells_used("stash"))
	print("T fits screen=", sw.position.y >= 0.0 and sw.position.y + sw.size.y <= hud.size.y and sw.position.x >= 0.0)
	await _shot("s1_open")
	# ① 가방 → 창고: 진짜 마우스로 끌어다 빈 칸에 놓기 (맨 아래 줄까지 스크롤한 뒤 마지막 칸)
	hud._stash_sc.scroll_vertical = 108
	await _wait(0.3)
	var drop_at: Vector2 = hud._stash_sc.global_position + Vector2(8 * 54 - 27, 6 * 54 - 27)
	var ok1 := await _drag_to(int(ring["uid"]), drop_at)
	print("T drag bag->stash ok=", ok1, " in_stash=", Game.p["stash"].has(ring), " in_bag=", Game.p["bag"].has(ring), " scroll kept=", hud._stash_sc.scroll_vertical)
	await _shot("s2_dragged_in")
	# ② 창고 → 가방: 우클릭
	var rb := _find_slot_btn(hud.modal, int(ring["uid"]))
	if rb != null:
		await _stash_click(rb.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	print("T rclick stash->bag in_bag=", Game.p["bag"].has(ring), " in_stash=", Game.p["stash"].has(ring))
	# ③ 가방 → 창고: 우클릭
	var jb := _find_slot_btn(hud.modal, int(junk["uid"]))
	if jb != null:
		await _stash_click(jb.get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	var junk_in_stash := false
	for it2: Dictionary in Game.p["stash"]:
		if String(it2.get("base", "")) == String(junk.get("base", "?")):
			junk_in_stash = true
	print("T rclick bag->stash junk_in_stash=", junk_in_stash, " bag_has=", Game.p["bag"].has(junk))
	# ④ 「창고 정리」 이름판 단추를 진짜로 누르기
	var cells0: int = Game.cells_used("stash")
	var lay0 := str(Game.p["stash"].map(func(i: Dictionary) -> Array: return [int(i["uid"]), int(i.get("gx", -1)), int(i.get("gy", -1))]))
	var tidy_c := Vector2(-1, -1)
	for b: Button in hud.modal.find_children("*", "Button", true, false):
		if b.text == "창고 정리":
			tidy_c = b.get_global_rect().get_center()
	if tidy_c.x >= 0.0:
		await _stash_click(tidy_c)
	var lay1 := str(Game.p["stash"].map(func(i: Dictionary) -> Array: return [int(i["uid"]), int(i.get("gx", -1)), int(i.get("gy", -1))]))
	print("T tidy found=", tidy_c.x >= 0.0, " layout changed=", lay0 != lay1, " cells ", cells0, " -> ", Game.cells_used("stash"), " modal alive=", hud.modal != null and hud.modal_kind == "inventory")
	await _shot("s3_tidied")
	# ⑤ 휠 한 칸 = 한 줄
	hud._stash_sc.scroll_vertical = 0
	await _wait(0.2)
	var wc: Vector2 = hud._stash_sc.global_position + Vector2(200, 150)
	await _mouse_to(wc)
	for prs2 in [true, false]:
		var wv := InputEventMouseButton.new()
		wv.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wv.pressed = prs2
		wv.position = wc
		wv.global_position = wc
		wv.factor = 1.0
		await _mouse(wv)
	await _wait(0.3)
	print("T wheel scroll=", hud._stash_sc.scroll_vertical)
	await _shot("s4_scrolled")
	# ⑥ 뚜껑을 잡고 창 끌기 (PC)
	sw = hud._stash_sc.get_parent()
	var p0 := sw.position
	var gp := sw.global_position + Vector2(260, 40)
	await _mouse_to(gp)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = gp
	mb.global_position = gp
	Input.parse_input_event(mb)
	await _wait(0.1)
	await _mouse_to(gp + Vector2(-70, 30))
	var mb2 := mb.duplicate() as InputEventMouseButton
	mb2.pressed = false
	mb2.position = gp + Vector2(-70, 30)
	mb2.global_position = mb2.position
	Input.parse_input_event(mb2)
	await _wait(0.2)
	print("T window moved ", p0, " -> ", hud.inv_pos.get("stash", "없음"), " top=", hud.inv_top)
	await _mouse_to(Vector2(640, 700))
	await _shot("s5_moved")
	hud.inv_pos.clear()
	hud.inv_top = "bag"
	# ⑦ 창 밖에 놓으면 버리기 확인이 뜬다 (창고 물건)
	hud._show_inv()
	await _wait(0.3)
	var any_it: Dictionary = Game.p["stash"][0]
	await _drag_to(int(any_it["uid"]), Vector2(640, 706))
	print("T drop outside -> ask box=", is_instance_valid(hud._discard_box), " still in stash=", Game.p["stash"].has(any_it))
	hud._close_discard_box()
	# ⑧ 가방 ✕ 로 닫기
	var x_c := Vector2(-1, -1)
	for b2: Button in hud.modal.find_children("*", "Button", true, false):
		if b2.has_meta("close_x"):
			x_c = b2.get_global_rect().get_center()
	if x_c.x >= 0.0:
		await _stash_click(x_c)
	print("T closed by X=", hud.modal == null, " count stash ", n_stash0, " -> ", Game.p["stash"].size(), " bag ", n_bag0, " -> ", Game.p["bag"].size())
	# ⑨ 창고를 늘려도(+2줄) 틀 크기는 그대로, 안쪽만 스크롤
	Game.p["stash_up"] = 2
	hud.show_inventory(true)
	await _wait(0.4)
	print("T after +4 rows: win size=", (hud._stash_sc.get_parent() as Control).size, " rows=", Game.stash_rows())
	await _shot("s6_more_rows")
	hud.close_modal()
	Game.p["stash_up"] = 0
	# ⑩ 터치 화면: 어두운 막 + 가방 아래 단추, 창은 고정
	hud.pc_mode = false
	hud.show_inventory(true)
	await _wait(0.4)
	await _shot("s7_touch")
	hud.close_modal()
	hud.pc_mode = true
	# ⑪ 상인 판매창도 열린다 (12-02 19:06부터 그림 틀 창)
	hud._shop_sell_open()
	await _wait(0.4)
	print("T sell modal ok=", hud.modal != null, " free_layout=", hud.modal != null and hud.modal.has_meta("free_layout"))
	await _shot("s8_sell_unchanged")
	hud.close_modal()
	print("STASHTEST DONE")
	get_tree().quit()


## 늪 점검 (12-02): 크기(12~20칸·폭 3 이상)·층당 개수 / 밟으면 점점 느려지고 나오면 돌아오는지 / 몬스터·혼령
func _swamptest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	var per_floor: Array = []
	var sizes: Array = []
	var thin := 0
	var with_pond := 0
	var shot_done := false
	for run in 14:
		start_raid("dungeon")
		hud.close_modal()
		await _wait(0.2)
		var dz: DungeonZone = zone
		per_floor.append(int(dz.terrain_count["swamp"]))
		sizes.append_array(dz.swamp_sizes)
		# 방마다: 늪 칸의 테두리 상자 폭, 같은 방에 얕은 물이 있는지
		for r: Rect2i in dz.rooms:
			var lo := Vector2i(9999, 9999)
			var hi := Vector2i(-1, -1)
			var pond := false
			var n := 0
			for zc in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					var k: int = dz.terrain[zc * dz.gw + x]
					if k == Zone.T_SWAMP:
						n += 1
						lo = Vector2i(mini(lo.x, x), mini(lo.y, zc))
						hi = Vector2i(maxi(hi.x, x), maxi(hi.y, zc))
					elif k == Zone.T_SHALLOW:
						pond = true
			if n > 0:
				if hi.x - lo.x + 1 < 3 or hi.y - lo.y + 1 < 3:
					thin += 1
				if pond:
					with_pond += 1
		if not shot_done and not dz.swamp_cells.is_empty():
			shot_done = true
			var sc: Vector3 = dz.swamp_cells[dz.swamp_cells.size() / 2]
			player.invuln = 999.0
			for m: Monster in zone.monsters.duplicate():
				m.queue_free()
			zone.monsters.clear()
			player.position = sc + Vector3(2.5, 0, 2.5)
			hud._dbg_reveal()
			await _wait(1.5)
			hud.close_modal()
			get_tree().paused = false
			hud.logs.clear()
			hud.title_t = 99.0
			await _wait(1.0)
			await _shot("swamp_maze")
		give_up()
		hud.close_modal()
		await _wait(0.1)
	sizes.sort()
	print("T swamp 14 floors: per_floor=", per_floor, " total=", sizes.size(), " size min=", sizes[0] if sizes.size() > 0 else 0, " max=", sizes[sizes.size() - 1] if sizes.size() > 0 else 0, " thin=", thin, " room_with_pond=", with_pond)
	# 시험방의 늪에서 속도 재기
	Game.debug_on = true
	dbg_enter_test()
	await _wait(0.6)
	hud.close_modal()
	var sw := Vector3(TestZone.PAD + 5.0, 0, TestZone.PAD + TestZone.ROOM - 6.0)
	print("T test swamp terrain=", zone.terrain_at(sw), " (4=늪)")
	player.position = sw
	await get_tree().process_frame
	await get_tree().process_frame
	print("T enter: bog=%.2f mult=%.2f" % [player.bog, zone.bog_mult(player.position, player.bog)])
	await _wait(1.25)
	print("T 1.25s: bog=%.2f mult=%.2f" % [player.bog, zone.bog_mult(player.position, player.bog)])
	await _wait(1.4)
	print("T 2.65s: bog=%.2f mult=%.2f told=%s" % [player.bog, zone.bog_mult(player.position, player.bog), swamp_told])
	await _shot("swamp_in")
	# 실제로 걸어서 거리 재기: 늪 안 1초 vs 맨바닥 1초
	player.position = sw + Vector3(-1.5, 0, 0)
	player.bog = 1.0
	var p0 := player.position
	move_path = [sw + Vector3(1.5, 0, 0)]
	await _wait(1.0)
	var d_swamp := player.position.distance_to(p0)
	move_path.clear()
	player.position = Vector3(TestZone.PAD + 15.0, 0, TestZone.PAD + 15.0)
	await _wait(1.0)
	print("T out 1.0s: bog=%.2f mult=%.2f" % [player.bog, zone.bog_mult(player.position, player.bog)])
	p0 = player.position
	move_path = [p0 + Vector3(6.0, 0, 0)]
	await _wait(1.0)
	var d_floor := player.position.distance_to(p0)
	move_path.clear()
	print("T walk 1s: swamp(deep)=%.2fm floor=%.2fm ratio=%.2f" % [d_swamp, d_floor, d_swamp / maxf(0.01, d_floor)])
	# 몬스터: 해골은 빠지고 혼령은 안 빠진다
	Game.debug_god = true
	var sk := spawn_monster("skeleton", 1, sw, false, false, true)
	var wr := spawn_monster("wraith", 1, sw + Vector3(1, 0, 0), false, false, true)
	await _wait(3.0)
	print("T monsters in swamp 3s: skeleton bog=%.2f wraith bog=%.2f" % [sk.bog if is_instance_valid(sk) else -1.0, wr.bog if is_instance_valid(wr) else -1.0])
	dbg_exit_test()
	get_tree().quit()

## 상점·상자 창 점검 (12-02): 잡화점 · 판매 · 상자 3등급 · 떠돌이 상인
func _shopchesttest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	var eq: Dictionary = Game.p["equip"]
	eq["bag"] = ItemDB.make("bag_raider", 0, 1, Game.next_uid())
	Game._place("bag", ItemDB.make_gear("boots", 1, 4, Game.next_uid()))
	Game._place("bag", ItemDB.make_rune("rune_yeong", 2, Game.next_uid()))
	Game._place("bag", ItemDB.random_junk(Game.next_uid()))
	Game.debug_set_gold(1280)
	hud.show_shop()
	await _wait(0.5)
	await _shot("s1_shop")
	hud._shop_sell_open()
	await _wait(0.5)
	await _shot("s2_sell")
	# 판매대에 물건을 올린 모습 + 물건 고른 모습
	var sell_it: Dictionary = (Game.p["bag"] as Array)[0]
	Game.to_sell(int(sell_it["uid"]), "bag")
	hud._show_inv()
	await _wait(0.4)
	await _shot("s2b_sell_item")
	print("T sell free_layout=", hud.modal.has_meta("free_layout"), " sell_items=", Game.sell_items.size(), " total=", Game.sell_total())
	hud.close_modal()
	print("T sell closed -> returned to bag: sell_items=", Game.sell_items.size(), " bag=", (Game.p["bag"] as Array).size())
	start_raid("dungeon")
	await _wait(0.4)
	hud.close_modal()
	for t in [0, 1, 2]:
		hud.show_loot(roll_chest(player.position, t), t)
		await _wait(0.5)
		await _shot("c%d_loot" % (t + 1))
		if t == 2 and Game.loot.size() > 0:
			hud._select_item(int(Game.loot[0]["uid"]), "loot")
			await _wait(0.4)
			await _shot("c4_loot_sel")
		hud.close_modal()
	Game.raid["special"] = "shop"
	enter_special()
	await _wait(0.8)
	hud.show_deep_shop(zone as SpecialZone)
	await _wait(0.5)
	await _shot("s3_deepshop")
	hud._shop_sell_open()
	await _wait(0.5)
	await _shot("s4_deepsell")
	hud.close_modal()
	get_tree().quit()

## 가방 칸 점검 (12-02 19:27): 가방이 줄 단위가 아니라 칸 단위 · 범위 안 무작위 · 마지막 줄 막힌 칸 · 초심자의 허리 주머니
func _open_cells(src: String) -> int:
	var probe := {"uid": -99, "base": "junk_nail", "slot": "junk"}
	var d: Vector2i = Game._dims(src)
	var n := 0
	for y in d.y:
		for x in d.x:
			if Game.fits([], probe, x, y, d):
				n += 1
	return n

func _bagcelltest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	# ① 범위: 300개씩 뽑아 나온 칸 수
	for b: String in ["bag_starter", "bag_pouch", "bag_satchel", "bag_raider"]:
		var seen := {}
		for i in 300:
			var c := ItemDB.bag_cells(ItemDB.make(b, 0, 1, -1))
			seen[c] = int(seen.get(c, 0)) + 1
		var ks: Array = seen.keys()
		ks.sort()
		print("T roll ", b, " cells=", ks, " counts=", ks.map(func(k: int) -> int: return int(seen[k])))
	# ② 옛 저장(칸 수 없음) = 가장 큰 값
	for b2: String in ["bag_pouch", "bag_satchel", "bag_raider"]:
		print("T old ", b2, " -> ", ItemDB.bag_cells({"base": b2, "slot": "bag"}))
	# ③ 가방 없이: 20칸, 4줄, 막힌 칸 0
	var eq: Dictionary = Game.p["equip"]
	eq.erase("bag")
	(Game.p["bag"] as Array).clear()
	print("T none total=", Game.cells_total("bag"), " rows=", Game.bag_rows(), " blocked=", Game.bag_blocked(), " open=", _open_cells("bag"))
	# ④ 잡화점: 초심자의 허리 주머니 50골드 · 2칸 · 되팔면 1골드
	Game.debug_set_gold(500)
	var ok := Game.buy_bag()
	var sb: Dictionary = (Game.p["bag"] as Array)[0]
	print("T buy ok=", ok, " name=", sb["name"], " cells=", ItemDB.bag_cells(sb), " gold_left=", Game.gold(), " sell=", ItemDB.sell_price(sb), " stat=", ItemDB.stat_text(sb))
	hud.show_shop()
	await _wait(0.5)
	await _shot("b1_shop")
	hud.close_modal()
	Game.equip(int(sb["uid"]), "bag")
	print("T starter on total=", Game.cells_total("bag"), " rows=", Game.bag_rows(), " blocked=", Game.bag_blocked(), " open=", _open_cells("bag"))
	hud.show_inventory()
	await _wait(0.5)
	await _shot("b2_starter_2")
	hud.close_modal()
	# ⑤ 칸 수마다: 열린 칸 = 20 + 칸 수, 막힌 칸에는 못 놓는다
	for tc: Array in [["bag_pouch", 3], ["bag_satchel", 4], ["bag_satchel", 7], ["bag_raider", 8], ["bag_raider", 10]]:
		var bg: Dictionary = ItemDB.make(String(tc[0]), 0, 1, Game.next_uid())
		bg["cells"] = int(tc[1])
		eq["bag"] = bg
		(Game.p["bag"] as Array).clear()
		var d: Vector2i = Game._dims("bag")
		var bl := Game.bag_blocked()
		var probe := {"uid": -98, "base": "junk_nail", "slot": "junk"}
		var last_open: bool = Game.fits([], probe, d.x - bl - 1, d.y - 1, d)
		var first_blocked: bool = bl > 0 and Game.fits([], probe, d.x - bl, d.y - 1, d)
		var big: Dictionary = ItemDB.make_gear("boots", 0, 1, -97)   # 2×2
		var big_over: bool = bl > 0 and Game.fits([], big, d.x - bl - 1, d.y - 2, d)
		print("T ", tc[0], " +", tc[1], " total=", Game.cells_total("bag"), " rows=", d.y, " blocked=", bl, " open=", _open_cells("bag"), " last_open_ok=", last_open, " blocked_refused=", not first_blocked, " 2x2_over_blocked_refused=", not big_over)
		if int(tc[1]) in [3, 8]:
			Game._place("bag", ItemDB.make_gear("boots", 1, 2, Game.next_uid()))
			Game._place("bag", ItemDB.make_rune("rune_yeong", 2, Game.next_uid()))
			hud.show_inventory()
			await _wait(0.5)
			await _shot("b3_%s_%d" % [String(tc[0]), int(tc[1])])
			hud.close_modal()
	# ⑥ 가방을 가득 채운다: 1칸짜리가 정확히 칸 수만큼 들어간다
	(Game.p["bag"] as Array).clear()
	var put := 0
	for i in 60:
		var one: Dictionary = ItemDB.make_ring("ring_beast", 0, Game.next_uid())
		if ItemDB.size(one) != Vector2i(1, 1) or not Game._place("bag", one):
			break
		put += 1
	print("T fill 1x1 placed=", put, " total=", Game.cells_total("bag"), " used=", Game.cells_used("bag"), " inside=", Game._all_inside("bag"))
	# ⑦ 꽉 찬 채로 가방을 벗으면 거절 (칸이 줄어드니까)
	var bu := int(eq["bag"]["uid"])
	var off: bool = Game.unequip_to(bu, "bag", -1, -1)
	print("T unequip full -> ", off, " still_on=", eq.has("bag"))
	# 늘어난 칸만 비우면 벗을 수 있다 (벗은 가방 2×2가 들어갈 자리까지)
	var bagl: Array = Game.p["bag"]
	bagl.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["gy"]) * 10 + int(a["gx"]) > int(b["gy"]) * 10 + int(b["gx"]))
	for i in 20:
		bagl.remove_at(0)
	off = Game.unequip_to(bu, "bag", -1, -1)
	print("T unequip after clearing 20 -> ", off, " total=", Game.cells_total("bag"), " rows=", Game.bag_rows(), " inside=", Game._all_inside("bag"))
	# ⑧ 떠돌이 상인의 여행 가방: 4~7칸
	start_raid("dungeon")
	await _wait(0.3)
	hud.close_modal()
	Game.raid["special"] = "shop"
	enter_special()
	await _wait(0.6)
	var sz := zone as SpecialZone
	var sbag: Dictionary = sz.stock[sz.stock.size() - 1]
	print("T deep shop bag=", sbag["name"], " cells=", ItemDB.bag_cells(sbag["item"]), " price=", sbag["price"])
	get_tree().quit()

# ───────── 소리 점검 (--audiotest): 음원이 다 있는지 · 상황별 곡 전환 · 발소리 · 창 소리 · 짧은 곡 ─────────
const AUDIO_NEED := ["alarm", "ambush", "arrow", "awaken", "block", "boss_roar", "bush", "buy", "charge", "chest", "coin", "craft", "crit",
	"dash", "death", "drop", "dusk", "empower", "equip", "enter", "explosion", "extract", "fail", "fire", "fuse", "gas", "growl", "hit", "hit_heavy",
	"hurt", "inscribe", "kill", "lantern_out", "lantern_up", "laser", "levelup", "omen", "perfect", "perk", "pickup", "pickup_potion", "place",
	"plate", "potion", "revive", "rune_set", "sell", "shout", "slam", "soul", "soul_bind", "spike", "spring", "stairs", "step", "step_swamp",
	"step_water", "swing", "swing_heavy", "ui_click", "ui_close", "ui_deny", "ui_open", "wave", "wraith"]
var _audio_bad := 0
func _audio_expect(what: String, got: String, want: String) -> void:
	var ok := got == want
	if not ok:
		_audio_bad += 1
	print("T ", "ok " if ok else "!! ", what, ": ", got, "" if ok else "  (기대: " + want + ")")

func _audiotest() -> void:
	await _wait(0.6)
	# 1) 음원 파일
	var files := 0
	for k: String in sfx.streams.keys():
		files += (sfx.streams[k] as Array).size()
	for nm: String in AUDIO_NEED:
		if not sfx.has(nm) or not ((sfx.streams[nm] as Array)[0] is AudioStreamOggVorbis):
			_audio_bad += 1
			print("T !! 효과음 음원 없음: ", nm)
	print("T 효과음 ", sfx.streams.size(), "종 · 음원 ", files, "개")
	for nm: String in ["title", "home", "dungeon_a", "dungeon_b", "dusk", "boss", "death", "extract"]:
		if music._stream("music/" + nm, nm != "death" and nm != "extract") == null:
			_audio_bad += 1
			print("T !! 곡 없음: ", nm)
	for nm: String in ["amb_dungeon", "amb_home"]:
		if music._stream("amb/" + nm, true) == null:
			_audio_bad += 1
			print("T !! 환경음 없음: ", nm)
	# 2) 상황별 곡
	_audio_expect("타이틀 화면", music.cur, "title")
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	await _wait(0.5)
	_audio_expect("은신처", music.cur, "home")
	_audio_expect("은신처 환경음", music.cur_amb, "amb_home")
	start_raid("dungeon")
	hud.close_modal()
	Game.debug_god = true
	await _wait(0.5)
	dbg_clear("monsters")
	_audio_expect("미궁 1층", music.cur, "dungeon_a")
	_audio_expect("미궁 환경음", music.cur_amb, "amb_dungeon")
	dbg_depth(Music.DEEP_FLOOR)
	await _wait(0.5)
	_audio_expect("미궁 %d층" % Music.DEEP_FLOOR, music.cur, "dungeon_b")
	dbg_depth(1)
	dbg_oil(Music.DUSK_OIL - 10.0)
	await _wait(0.5)
	_audio_expect("기름 2분 아래", music.cur, "dusk")
	dbg_clear("monsters")
	dbg_oil(600.0)
	await _wait(0.5)
	_audio_expect("기름 채움", music.cur, "dungeon_a")
	# 곡이 바뀌는 2초 뒤: 한 곡만 나오고 있어야 한다
	await _wait(Music.FADE + 0.4)
	var playing := 0
	for d: Dictionary in music.decks:
		if (d["p"] as AudioStreamPlayer).playing:
			playing += 1
	_audio_expect("전환 뒤 나오는 곡 수", str(playing), "1")
	dbg_spawn("boss", 1, false)
	await _wait(0.5)
	_audio_expect("무덤지기가 쫓아옴", music.cur, "boss")
	dbg_clear("monsters")
	await _wait(0.5)
	_audio_expect("무덤지기 사라짐", music.cur, "dungeon_a")
	# 3) 발소리: 6m 걸으면 3번쯤
	sfx.last_ms.erase("step")
	var steps := 0
	var seen := -1
	for i in 60:
		player.position += Vector3(0.1, 0, 0)
		await _wait(0.03)       # 실제 걷는 빠르기쯤 (초당 3.3m)
		var ms := int(sfx.last_ms.get("step", -1)) + int(sfx.last_ms.get("step_water", -1)) + int(sfx.last_ms.get("step_swamp", -1))
		if ms != seen:
			seen = ms
			steps += 1
	_audio_expect("6m 걷는 동안 발소리", "3~4번" if (steps - 1 >= 3 and steps - 1 <= 4) else str(steps - 1) + "번", "3~4번")
	# 4) 창 여닫는 소리
	sfx.last_ms.erase("ui_open")
	sfx.last_ms.erase("ui_close")
	hud.show_settings()
	await get_tree().process_frame
	await get_tree().process_frame
	_audio_expect("창 여는 소리", str(sfx.last_ms.has("ui_open")), "true")
	if DisplayServer.get_name() != "headless":      # 화면 없이 돌릴 때는 찍지 않는다
		await _shot("audio_settings")
	hud.close_modal()
	await get_tree().process_frame
	await get_tree().process_frame
	_audio_expect("창 닫는 소리", str(sfx.last_ms.has("ui_close")), "true")
	# 5) 설정: 배경 음악 0% → 소리 없음
	Game.settings["bgm"] = 0.0
	await _wait(0.2)
	var loud := -80.0
	for d: Dictionary in music.decks:
		if (d["p"] as AudioStreamPlayer).playing:
			loud = maxf(loud, (d["p"] as AudioStreamPlayer).volume_db)
	_audio_expect("배경 음악 0%", "꺼짐" if loud <= -79.0 else "%.0fdB" % loud, "꺼짐")
	Game.settings["bgm"] = 0.6
	# 6) 쓰러짐: 음악이 멈추고 쓰러짐 곡 → 은신처에서 다시 은신처 곡
	Game.debug_god = false
	dbg_die()
	await _wait(0.5)
	_audio_expect("쓰러짐: 배경 음악", music.cur, "")
	_audio_expect("쓰러짐: 짧은 곡", str(music.sting_p.playing), "true")
	await _wait(3.2)
	hud.close_modal()
	_audio_expect("쓰러진 뒤 은신처 (짧은 곡 중)", music.cur, "")
	await _wait(5.0)
	_audio_expect("짧은 곡 끝난 뒤", music.cur, "home")
	# 7) 모든 효과음 한 번씩 (오류 없이 나오는지)
	for nm: String in AUDIO_NEED:
		sfx.last_ms.erase(nm)
		sfx.play(nm)
		await get_tree().process_frame
	print("T 소리 점검 끝 — ", "모두 정상" if _audio_bad == 0 else "문제 %d건" % _audio_bad)
	get_tree().quit()


## 미궁 첫 입장 연출 점검 (--introtest): 검은 화면 → 소리 → 밝아짐 → 1.8초 뒤 안내 창. 그동안 게임은 멈춤.
func _introtest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	await _wait(0.3)
	var shots := DisplayServer.get_name() != "headless"
	sfx.last_ms.erase("enter")
	sfx.last_ms.erase("omen")
	start_raid("dungeon")
	var oil0 := float(Game.raid.get("oil", 0.0))
	await _wait(0.15)
	_audio_expect("입장 0.15초: 검은 막", str(is_instance_valid(intro_layer)), "true")
	_audio_expect("입장 0.15초: 게임 멈춤", str(get_tree().paused), "true")
	_audio_expect("입장 0.15초: 소리 아직", str(sfx.last_ms.has("enter")), "false")
	_audio_expect("입장 0.15초: 안내 창 아직", str(hud.has_modal()), "false")
	await _wait(0.9)
	_audio_expect("입장 1.05초: 소리 남", str(sfx.last_ms.has("enter")), "true")
	_audio_expect("입장 1.05초: 배경 음악 쉼", music.cur, "")
	_audio_expect("입장 1.05초: 안내 창 아직", str(hud.has_modal()), "false")
	if shots:
		await _shot("intro_mid")
	await _wait(1.0)
	_audio_expect("입장 2.05초: 안내 창 뜸", str(hud.has_modal()), "true")
	_audio_expect("입장 2.05초: 검은 막 사라짐", str(is_instance_valid(intro_layer)), "false")
	_audio_expect("첫 입장에 「불길한 기운」 소리 없음", str(sfx.last_ms.has("omen")), "false")
	_audio_expect("연출 동안 기름 그대로", str(is_equal_approx(float(Game.raid.get("oil", 0.0)), oil0)), "true")
	if shots:
		await _shot("intro_end")
	hud.close_modal()
	await _wait(1.6)
	_audio_expect("쉰 뒤 미궁 곡", music.cur, "dungeon_a")
	_audio_expect("창 닫은 뒤 게임 진행", str(get_tree().paused), "false")
	print("T 입장 연출 점검 끝 — ", "모두 정상" if _audio_bad == 0 else "문제 %d건" % _audio_bad)
	get_tree().quit()

## (시험, 이슈 #33) 아르켄 새 3D: --arken 과 같이 실행. 서 있기 → 달리기 → 평타(Cast) 화면 3장
func _arkentest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "mage", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	dbg_enter_test()
	await _wait(0.6)
	hud.close_modal()
	hud.title_t = 99.0
	player.invuln = 9999.0
	for m: Monster in zone.monsters.duplicate():
		m.queue_free()
	zone.monsters.clear()
	var ma := player.vis as ModelActor
	print("T arken on=", ModelActor.arken_test(), " set=", ma.set_name if ma else "-", " anims=", ma.anim.get_animation_list() if ma and ma.anim else [])
	var dm := spawn_monster("skeleton", 3, player.position + Vector3(3.0, 0, -1.0), false)
	dm.max_hp = 99999.0
	dm.hp = 99999.0
	dm.stun = 999.0
	await _wait(0.5)
	print("T idle cur=", ma.cur)
	await _shot("a1_idle")
	hud.touch_move = Vector2(-1, 0)
	await _wait(0.5)
	print("T run cur=", ma.cur)
	await _shot("a2_run")
	hud.touch_move = Vector2.ZERO
	await _wait(0.4)
	hud.attack_held = true
	await _wait(0.35)
	print("T cast cur=", ma.cur)
	await _shot("a3_cast")
	hud.attack_held = false
	await _wait(0.8)
	# (12-04) 스페이스 구르기: 4m · 무적 · 재사용 3초
	var r0 := player.position
	player.intent["roll"] = true
	await _wait(0.2)
	print("T roll cur=", ma.cur, " invuln_ok=", player.invuln > 0.0)
	await _shot("a4_roll")
	await _wait(0.4)
	print("T roll dist=", snappedf(player.position.distance_to(r0), 0.01), " cd=", snappedf(player.roll_cd, 0.1))
	player.intent["roll"] = true
	await _wait(0.1)
	print("T roll again blocked=", player.roll_t <= 0.0)
	# (12-04) 가만히 4초 → 두리번 한 번
	await _wait(1.0)
	print("T stand cur=", ma.cur)
	await _shot("a5_stand")
	await _wait(3.6)
	print("T fidget cur=", ma.cur, " fidget=", ma.fidget)
	await _shot("a6_fidget")
	hud.touch_move = Vector2(1, 0)
	await _wait(0.2)
	print("T fidget cut by move cur=", ma.cur, " fidget=", ma.fidget)
	hud.touch_move = Vector2.ZERO
	await _wait(0.4)
	get_tree().quit()

## 마법사 전용 기술(황혼의 룬 술사, 이슈 #30) 점검: 평타·Q·W(낙인 번짐)·E(순간이동·벽)·R(마법진)·D(룬 공전·해방)·기사는 그대로
func _magetest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "mage", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	dbg_enter_test()
	await _wait(0.6)
	hud.close_modal()
	hud.logs.clear()
	hud.title_t = 99.0
	var shots := DisplayServer.get_name() != "headless"
	player.invuln = 9999.0
	for m: Monster in zone.monsters.duplicate():
		m.queue_free()
	zone.monsters.clear()
	var c := player.position
	var dummies: Array = []
	var spots := [Vector3(2.4, 0, -2.8), Vector3(3.5, 0, -2.2), Vector3(2.9, 0, -3.8), Vector3(4.1, 0, -3.4), Vector3(-4.5, 0, 4.0)]
	for sp: Vector3 in spots:
		var m := spawn_monster("skeleton", 3, c + sp, false)
		m.max_hp = 99999.0
		m.hp = 99999.0
		m.stun = 999.0
		dummies.append(m)
	var hold := func() -> void:
		for m: Monster in dummies:
			if is_instance_valid(m):
				m.stun = maxf(m.stun, 50.0)
				m.hp = maxf(m.hp, 50000.0)
	var hp_sum := func() -> float:
		var t := 0.0
		for m: Monster in dummies:
			t += m.hp if is_instance_valid(m) else 0.0
		return t
	await _wait(0.3)
	print("T mage=", player.is_mage(), " kit=", player.kit != null, " skills=", player.skill_list().map(func(x: Dictionary) -> String: return String(x["name"])), " reach=", player.reach())
	var target: Monster = dummies[0]
	var aim_at := func(p: Vector3) -> void:
		player.intent["aim_pt"] = p
		player.intent["aim_pt_ok"] = true
		var d := p - player.position
		d.y = 0
		player.intent["aim"] = d.normalized()
	# 평타 3번
	var h0: float = hp_sum.call()
	for k in 3:
		player.atk_cd = 0.0
		player.lock_t = 0.0
		player.combo_t = 1.0 if k > 0 else 0.0
		aim_at.call(target.position)
		player._basic_attack()
		await _wait(0.45)
	await _wait(0.4)
	print("T basic dmg=", int(h0 - float(hp_sum.call())), " orbs=", snappedf(player.orbs, 0.01), " bolts_left=", player.kit.bolts.size())
	# W: 낙인 + 번짐
	hold.call()
	player.orbs = 0.0
	h0 = hp_sum.call()
	aim_at.call(target.position)
	player.skill_cd[1] = 0.0
	player._use_skill(1)
	await _wait(0.32)
	if shots:
		await _shot("mage_w")
	await _wait(0.5)
	print("T W dmg=", int(h0 - float(hp_sum.call())), " marks=", player.kit.marks.size(), " orbs=", snappedf(player.orbs, 0.01))
	# Q: 낙인 터뜨리기
	h0 = hp_sum.call()
	var marks0: int = player.kit.marks.size()
	aim_at.call(target.position)
	player.lock_t = 0.0
	player.skill_cd[0] = 0.0
	player._use_skill(0)
	await _wait(0.27)
	if shots:
		await _shot("mage_q")
	await _wait(0.6)
	print("T Q dmg=", int(h0 - float(hp_sum.call())), " marks ", marks0, "->", player.kit.marks.size())
	# R: 마법진
	hold.call()
	var wm := func(m: Monster) -> void: player.kit.mark(m)
	for m: Monster in dummies:
		wm.call(m)
	h0 = hp_sum.call()
	aim_at.call(c + Vector3(3.2, 0, -3.1))
	player.lock_t = 0.0
	player.skill_cd[3] = 0.0
	var fx_base := zone.get_child_count()
	player._use_skill(3)
	await _wait(0.8)
	if shots:
		await _shot("mage_r_build")
	var fx_nodes0 := zone.get_child_count()
	await _wait(0.28)
	print("T R fx nodes: before=", fx_base, " build=", fx_nodes0, " boom=", zone.get_child_count(), " fps=", Engine.get_frames_per_second())
	if shots:
		await _shot("mage_r_boom")
	await _wait(0.6)
	var stunned := 0
	for m: Monster in dummies.slice(0, 4):
		stunned += 1 if m.stun > 0.0 else 0
	print("T R dmg=", int(h0 - float(hp_sum.call())), " stunned=", stunned, "/4 marks_left=", player.kit.marks.size(), " far_dummy_hit=", float(dummies[4].hp) < 50000.0 - 1.0)
	# E: 순간이동 (거리·벽)
	await _wait(0.4)
	player.lock_t = 0.0
	player.skill_cd[2] = 0.0
	var p0 := player.position
	aim_at.call(p0 + Vector3(0, 0, -20.0))
	player._use_skill(2)
	var moved := (player.position - p0).length()
	await _wait(0.05)
	if shots:
		await _shot("mage_e")
	print("T E moved=", snappedf(moved, 0.01), " stand=", zone.can_stand(player.position, Player.RADIUS), " clear=", zone.line_clear(p0, player.position, 0.05))
	# 벽 쪽으로 계속: 벽을 넘으면 안 된다
	var gw: int = zone.gw
	for k in 6:
		await _wait(0.25)
		player.lock_t = 0.0
		player.skill_cd[2] = 0.0
		p0 = player.position
		aim_at.call(p0 + Vector3(0, 0, -20.0))
		player._use_skill(2)
	print("T E wall: pos=", player.position, " in_grid=", player.position.z > 0.0 and player.position.x < float(gw), " stand=", zone.can_stand(player.position, Player.RADIUS))
	player.position = c
	await _wait(0.3)
	# D: 룬 공전 · 강화 · 해방
	player.orbs = 2.4
	await _wait(0.4)
	var vis_n := 0
	for e: Variant in player.kit.orbit_nodes:
		if e is Dictionary and is_instance_valid(e["node"]) and (e["node"] as Node3D).visible:
			vis_n += 1
	print("T orbit orbs=2.4 visible=", vis_n)
	if shots:
		for m: Monster in dummies:
			m.position = m.position + Vector3(0, 0, 30)
		await _wait(0.3)
		await _shot("mage_orbit")
	player.orbs = 1.3
	player._try_awaken()
	await _wait(0.07)
	if shots:
		await _shot("mage_empower")
	print("T empower=", player.empower, " orbs=", snappedf(player.orbs, 0.01))
	player.empower = false
	player.orbs = 3.0
	await _wait(0.5)
	player._try_awaken()
	await _wait(0.1)
	if shots:
		await _shot("mage_awaken")
	await _wait(0.5)
	print("T awaken=", snappedf(player.awaken_t, 0.1), " orbs=", player.orbs)
	if shots:
		await _shot("mage_awaken2")
	# 자동 사냥: 멀리서 쏘고, 붙으면 균열로 빠진다
	player.awaken_t = 0.0
	player.orbs = 0.0
	for mv: Variant in dummies:
		if is_instance_valid(mv):
			(mv as Node).queue_free()
	zone.monsters.clear()
	await _wait(0.2)
	var wild: Array = []
	for sp: Vector3 in [Vector3(9.0, 0, 0.0), Vector3(9.5, 0, 2.0), Vector3(-8.0, 0, -1.0)]:
		wild.append(spawn_monster("skeleton", 2, player.position + sp, false))
	test_auto = true
	var min_d := 99.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 14000:
		await _wait(0.1)
		var alive_n := 0
		for mv: Variant in wild:
			if is_instance_valid(mv) and not (mv as Monster).dead:
				alive_n += 1
				min_d = minf(min_d, (mv as Monster).position.distance_to(player.position))
		if alive_n == 0:
			break
	test_auto = false
	var left_n := 0
	for mv: Variant in wild:
		if is_instance_valid(mv) and not (mv as Monster).dead:
			left_n += 1
	print("T auto: cleared=", left_n == 0, " sec=", snappedf((Time.get_ticks_msec() - t0) / 1000.0, 0.1), " closest=", snappedf(min_d, 0.1), " runes=", snappedf(player.orbs, 0.01))
	# 기사로 바꾸면 검사 기술 그대로
	Game.p["hero"] = "knight"
	player.rebuild_visual()
	await _wait(0.3)
	print("T knight skills=", player.skill_list()[0]["name"], " kit_cleared=", player.kit == null, " reach=", player.reach())
	print("T magetest done")
	get_tree().quit()


# ───────── 점검: 5층 관문 · 6층 바로 시작 · 창고 칸 · 은신처 치유 · 시작 장비 · 스페이스 공격 (12-02 23:41) ─────────
func _gatetest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.debug_test = true
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.5)
	hud.close_modal()
	var eq: Dictionary = Game.p["equip"]
	print("T start equip=", eq.keys(), " runes=", (Game.p["runes"] as Array).size(), " bag_item=", eq.has("bag"))
	print("T stash cells=", Game.stash_cells(), " rows=", Game.stash_rows(), " total=", Game.cells_total("stash"), " price=", Game.stash_cell_price())
	Game.debug_set_gold(1000)
	var prices: Array = []
	for i in 3:
		prices.append(Game.stash_cell_price())
		Game.buy_stash_cell()
	print("T bought 3 prices=", prices, " cells=", Game.stash_cells(), " gold=", Game.gold(), " rows=", Game.stash_rows())
	hud.show_inventory(true)
	await _wait(0.5)
	await _shot("gate_1_stash")
	hud.close_modal()
	# 은신처 치유
	Game.p["hp"] = 5.0
	player.slow_t = 3.0
	goto_zone("village", 1)
	await _wait(0.3)
	print("T home heal hp=", Game.p["hp"], "/", Game.max_hp(), " slow=", player.slow_t)
	# 1층 몬스터 레벨 · 특성
	start_raid("dungeon")
	await _wait(0.5)
	hud.close_modal()
	var lv1 := {}
	for m: Monster in zone.monsters:
		lv1[m.level] = int(lv1.get(m.level, 0)) + 1
	print("T floor1 levels=", lv1, " mods=", Game.raid["mods"], " chests=", _count_chests())
	# 스페이스 대상
	var st := _space_target()
	print("T space target(none near)=", st != null)
	# 스페이스 평타: 사거리 밖이면 아무 동작 안 함 · 안이면 반드시 맞음
	for m0: Monster in zone.monsters.duplicate():
		m0.dead = true
	zone.monsters.clear()
	var far_m := spawn_monster("skeleton", 1, player.position + Vector3(4.0, 0, 0), false, false, true)
	far_m.state = "idle"
	far_m.set_physics_process(false)
	far_m.set_process(false)
	var p0 := player.position
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(0.6)
	print("T space far: hit=", far_m.hp < far_m.max_hp, " player_moved=", snappedf(player.position.distance_to(p0), 0.01), " swung=", player.combo_i != 0)
	var near_m := spawn_monster("skeleton", 1, player.position + Vector3(-1.2, 0, 0.6), false, false, true)
	near_m.state = "idle"
	await _wait(0.8)
	print("T space near: hit=", near_m.hp < near_m.max_hp, " far_still_full=", is_equal_approx(far_m.hp, far_m.max_hp))
	var ev2 := InputEventKey.new()
	ev2.physical_keycode = KEY_SPACE
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await _wait(0.2)
	# 5층 → 무덤지기의 관문 → 빛의 길 → 6층
	Game.raid["depth"] = 5
	goto_zone("dungeon", floor_level())
	await _wait(0.5)
	hud.close_modal()
	var maze_boss := 0
	for m: Monster in zone.monsters:
		if m.is_boss:
			maze_boss += 1
	print("T floor5 maze_boss=", maze_boss, " k=", Game.depth_power())
	ask_descend()
	await _wait(0.2)
	print("T gate ask dialog=", hud.modal != null)
	hud.close_modal()
	go_gate()
	await _wait(0.5)
	var sz := zone as SpecialZone
	print("T gate zone kind=", sz.kind if sz else "-", " depth=", Game.depth(), " monsters_before=", zone.monsters.size(), " exits=", sz.exit_count, " calm=", sz.calm)
	await _shot("gate_4_door")
	_gate_enter()
	await _wait(0.3)
	var gboss: Monster = null
	for m: Monster in zone.monsters:
		if m.is_boss:
			gboss = m
	print("T boss_mega=", gboss != null and gboss.mega)
	print("T entered pos=", player.position, " calm=", sz.calm)
	await _shot("gate_5_boss")
	if gboss:
		gboss.hp = 1.0
		gboss.dead = true
		on_monster_dead(gboss)
	await _wait(0.5)
	var has_light := false
	for it: Dictionary in zone.interactables:
		if String(it.get("label", "")).contains("빛 속으로"):
			has_light = true
	print("T after boss gate5=", Game.p.get("gate5", false), " light=", has_light, " exits=", sz.exit_count)
	Game.raid["pending"] = 0
	hud.close_modal()
	player.position = Vector3(14.0, 0, 13.0)
	await _wait(0.6)
	hud.close_modal()
	await _shot("gate_6_light")
	light_ascend()
	await _wait(0.8)
	await _shot("gate_7_rise")
	await _wait(1.6)
	await _shot("gate_8_land")
	await _wait(1.5)
	hud.close_modal()
	print("T after light depth=", Game.depth(), " zone=", zone.zone_id, " paused=", get_tree().paused)
	Game.raid["active"] = false
	goto_zone("village", 1)
	await _wait(0.3)
	Game.p["start6"] = true
	ask_raid("dungeon")
	await _wait(0.5)
	await _shot("gate_2_pick")
	hud.close_modal()
	start_raid("dungeon")
	await _wait(0.5)
	hud.close_modal()
	var lv6 := {}
	for m: Monster in zone.monsters:
		lv6[m.level] = int(lv6.get(m.level, 0)) + 1
	print("T start6 depth=", Game.depth(), " levels=", lv6, " k=", Game.depth_power())
	await _shot("gate_3_floor6")
	print("GATETEST DONE")
	get_tree().quit()

func _count_chests() -> int:
	var n := 0
	for it: Dictionary in zone.interactables:
		if it.has("tier"):
			n += 1
	return n


# ───────── 점검: 일반 시전 범위 표시 · 능력 고르기 자동 창 (12-03) ─────────
func _casttest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.debug_test = true
	Game.new_character("모험가", "mage", 0)
	start_game()
	await _wait(0.5)
	hud.close_modal()
	start_raid("dungeon")
	await _wait(0.6)
	hud.close_modal()
	for m0: Monster in zone.monsters.duplicate():
		m0.dead = true
	zone.monsters.clear()
	Game.settings["normal_cast"] = true
	test_look = Vector3(1, 0, 0.4)
	for i in 4:
		_skill_key(i)
		await _wait(0.25)
		print("T mage key ", i, " pending=", pending_cast, " cd=", player.skill_cd[i])
		await _shot("cast_mage_%d" % i)
	var cd0: float = player.skill_cd[3]
	_skill_key(3)
	await _wait(0.4)
	print("T same key casts: pending=", pending_cast, " cd_before=", cd0, " cd_after=", snappedf(player.skill_cd[3], 0.1))
	_skill_key(0)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	_unhandled_key_input(ev)
	print("T esc cancels pending=", pending_cast, " modal=", hud.modal_kind)
	Game.settings["normal_cast"] = false
	await _wait(1.5)
	_skill_key(1)
	await _wait(0.3)
	print("T quick mode pending=", pending_cast, " W cd=", snappedf(player.skill_cd[1], 0.1))
	# 능력 고르기: 마우스로 걷는 중에도 뜨는가
	Game.raid["pending"] = 1
	world_hold = true
	await _wait(1.2)
	print("T perk while walking modal=", hud.modal_kind, " in_combat=", in_combat())
	hud.close_modal()
	print("CASTTEST DONE")
	get_tree().quit()


# ───────── (12-04) 황야 · 고블린 점검 ─────────
## 판 만들기 12번(조각 종류 · 고블린 수 · 상자 · 탈출구 · 길 막힘) → 은신처 두 문 · 황야 전경 화면
## → 고블린 시야(등 뒤 4m는 못 봄 · 앞 6m는 「?」→「!」 · 무리 전체가 덤빔) → 붙는 전사 둘까지 → 기술 사용 → 치유 끊기 → 구역 복귀 · 체력 회복
func _wildstest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.4)
	hud.close_modal()
	var shots := DisplayServer.get_name() != "headless"
	# 은신처: 두 문
	player.position = Vector3(11.5, 0, 6.0)
	cam_target = player.position
	await _wait(0.6)
	if shots:
		await _shot("w0_home_gates")
	var ok := true
	var kinds_seen := {}
	var tot_g := 0
	var min_g := 999
	var max_g := 0
	var bad_reach := 0
	var carved_tot := 0
	for run in 12:
		var t0 := Time.get_ticks_msec()
		start_raid("wilds")
		hud.close_modal()
		await _wait(0.1)
		var wz: WildsZone = zone
		var ms := Time.get_ticks_msec() - t0
		var ks: Array = []
		for L: Dictionary in wz.layout:
			ks.append("%s r%d%s" % [String(L["kind"]), int(L["rot"]), "m" if bool(L["mir"]) else ""])
			kinds_seen[String(L["kind"])] = true
		var gob := 0
		var roles := {}
		var others := 0
		for m: Monster in zone.monsters:
			if m is Goblin:
				gob += 1
				roles[(m as Goblin).role] = int(roles.get((m as Goblin).role, 0)) + 1
			else:
				others += 1
		var chests := 0
		for it: Dictionary in zone.interactables:
			if it.has("tier"):
				chests += 1
		# 시작에서 탈출구 · 상자 · 고블린까지 걸어서 가는가
		var reach := wz._flood(zone.spawn)
		var unreach := 0
		for ep: Vector3 in wz.exit_list:
			if reach[wz._ci(int(ep.x), int(ep.z))] == 0:
				unreach += 1
		for m2: Monster in zone.monsters:
			if reach[wz._ci(int(m2.position.x), int(m2.position.z))] == 0:
				unreach += 1
		bad_reach += unreach
		carved_tot += wz.carved
		tot_g += gob
		min_g = mini(min_g, gob)
		max_g = maxi(max_g, gob)
		var near := 999.0
		for m3: Monster in zone.monsters:
			near = minf(near, m3.position.distance_to(zone.spawn))
		print("T run%d build=%dms kinds=%s goblins=%d roles=%s others=%d exits=%d chests=%d unreach=%d carved=%d nearest=%.1f" % [run, ms, str(ks), gob, str(roles), others, wz.exit_list.size(), chests, unreach, wz.carved, near])
		if others > 0 or wz.exit_list.size() != 3 or unreach > 0 or near < 12.0:
			ok = false
		Game.raid["active"] = false
	print("T kinds_seen=", kinds_seen.keys(), " goblins avg=%.1f min=%d max=%d unreach_total=%d carved_total=%d" % [float(tot_g) / 12.0, min_g, max_g, bad_reach, carved_tot])
	# ── 전경 (지형 다 드러내고 멀리서) ──
	WildsZone.force_kinds = ["fort", "grave", "forest", "hamlet"]
	start_raid("wilds")
	WildsZone.force_kinds = []
	hud.close_modal()
	await _wait(0.3)
	hud.title_t = 99.0
	Game.debug_god = true
	Game.debug_oil_hold = true
	var wz2: WildsZone = zone
	if shots:
		var keep_size := cam.size
		view_on = false
		for nd in zone.fog_nodes:
			(nd as Node3D).visible = false
		for c in zone.fog_decor:
			for nd2 in zone.fog_decor[c]:
				if is_instance_valid(nd2):
					(nd2 as Node3D).visible = true
		for m4: Monster in zone.monsters:
			m4.visible = true
		test_no_dark = true
		hud.logs.clear()
		cam.size = 96.0
		player.position = Vector3(zone.gw * 0.5, 0, zone.gh * 0.5)
		cam_target = player.position
		await _wait(0.5)
		await _shot("w1_overview")
		cam.size = 34.0
		for cp: Dictionary in wz2.camps:
			if bool(cp["main"]) and String(cp["kind"]) == "fort":
				player.position = cp["pos"] + Vector3(0, 0, 9.0)
		cam_target = player.position
		await _wait(0.4)
		await _shot("w2_fort")
		cam.size = keep_size
		test_no_dark = false
	# ── 시야 점검: 본진 하나 골라 ──
	var camp: Dictionary = {}
	for cp2: Dictionary in wz2.camps:
		if bool(cp2["main"]) and (cp2["pos"] as Vector3).distance_to(zone.spawn) >= 14.0:
			camp = cp2
			break
	var pack: Array = []
	var pid := -1
	for m5: Monster in zone.monsters:
		if m5 is Goblin and (m5 as Goblin).position.distance_to(camp["pos"]) < 4.0:
			pid = (m5 as Goblin).pack_id
	for m6: Monster in zone.monsters:
		if m6 is Goblin and (m6 as Goblin).pack_id == pid:
			pack.append(m6)
	var g0: Goblin = pack[0]
	for g: Goblin in pack:
		g.wander_wait = 999.0
		g.wander_to = g.position
	# (12-05) 알비온식 알아채기: 방향과 상관없이 7m 안이면 덤빈다. 9m는 그대로 둔다.
	var cpos: Vector3 = camp["pos"]
	for g: Goblin in pack:
		g.facing = (g.position - cpos).normalized()
	g0.facing = (cpos - g0.position).normalized()   # g0은 모닥불 쪽을 본다 (나는 등 뒤)
	var outd := (g0.position - cpos)
	outd.y = 0
	outd = outd.normalized()
	for tries in 16:
		var dd := outd.rotated(Vector3.UP, (float(tries % 2) * 2.0 - 1.0) * 0.35 * float((tries + 1) / 2))
		var p6 := g0.position + dd * 6.0
		var p9 := g0.position + dd * 9.0
		if zone.can_stand(p6, 0.45) and zone.can_stand(p9, 0.45) and zone.line_clear(g0.position, p9, 0.1):
			outd = dd
			break
	player.position = g0.position + outd * 9.0
	var near_min := 99.0
	for g: Goblin in pack:
		near_min = minf(near_min, g.position.distance_to(player.position))
	await _wait(0.4)
	var calm9 := 0
	for g: Goblin in pack:
		if g.state == "idle":
			calm9 += 1
	print("T aggro 9m: idle=", calm9, "/", pack.size(), " nearest_goblin=%.1f" % near_min)
	if near_min > Goblin.AGGRO_R and calm9 < pack.size():
		ok = false
	# 등 뒤 6m: 바로 덤비고 무리 전체가 싸운다
	player.position = g0.position + outd * 6.0
	await _wait(0.2)
	var s1 := g0.state
	var mark1 := g0.alert_mark
	if shots:
		cam_target = player.position
		await _shot("w3_aggro")
	var fighting := 0
	for g: Goblin in pack:
		if g.state == "fight" or g.state == "recover" or g.busy():
			fighting += 1
	print("T aggro behind 6m: after0.2=", s1, "/", mark1, " pack_fighting=", fighting, "/", pack.size())
	if s1 == "idle" or fighting < pack.size():
		ok = false
	if shots:
		await _shot("w4_alert")
	# 둘러싸기를 보려고 같은 무리 전사 둘을 더 부른다
	for k in 2:
		var ex := spawn_monster("goblin", 1, cpos + Vector3(1.5 * (k * 2 - 1), 0, -1.5), false, false, true) as Goblin
		ex.pack_id = pid
		ex.state = "fight"
		pack.append(ex)
	# 붙는 전사 수 · 기술 쓰기 (15초 동안 지켜본다)
	var max_eng := 0
	var used := {}
	var circ := 0
	for i in 150:
		await _wait(0.1)
		var eng := 0
		for g: Goblin in _alive_gob(pack):
			if not g.dead:
				if g.role == "warrior" and g.engaged:
					eng += 1
				if g.state == "cast":
					used[g.skill] = true
				if g.role == "warrior" and not g.engaged and g.state == "fight":
					circ += 1
		max_eng = maxi(max_eng, eng)
		if shots and i == 40:
			await _shot("w5_fight")
		if shots and used.size() > 0 and not used.has("_shot"):
			for g: Goblin in _alive_gob(pack):
				if g.state == "cast":
					used["_shot"] = true
					await _shot("w6_cast_" + g.skill)
					break
		# 플레이어는 가만히 서서 맞는다 (무적). 전사가 다치도록 조금씩 때린다
		if i % 10 == 0:
			for g: Goblin in _alive_gob(pack):
				if g.role == "warrior" and not g.dead:
					g.take_damage(5.0, false, Vector3(0, 0, 1), 0.0, 0.0)
	used.erase("_shot")
	print("T fight: max_engaged=", max_eng, " circling_samples=", circ, " skills_used=", used.keys())
	if max_eng > Goblin.ENGAGE_MAX:
		ok = false
	# 치유 끊기
	var sh: Goblin = null
	for g: Goblin in _alive_gob(pack):
		if g.role == "shaman":
			sh = g
	if sh:
		var tgt: Goblin = pack[0]
		tgt.hp = tgt.max_hp * 0.4
		sh.skill_target = tgt
		sh._begin_cast("heal", "치유", Goblin.HEAL_WIND)
		await _wait(0.3)
		sh.take_damage(5.0, false, Vector3(0, 0, 1), 0.0, 0.0)
		print("T heal interrupt: state=", sh.state, " s1_cd=%.1f" % sh.s1_cd, " target_hp=%.0f/%.0f" % [tgt.hp, tgt.max_hp])
		if sh.state == "cast":
			ok = false
	# 구역 복귀: 멀리 달아나면 돌아가고, 돌아가면 체력이 다 찬다
	for g: Goblin in _alive_gob(pack):
		g.hp = g.max_hp * 0.5
		g.hit_t = 0.0
	var far_p := Vector3(zone.spawn)
	for r: Dictionary in wz2.road_ends:
		if (r["pos"] as Vector3).distance_to(cpos) > far_p.distance_to(cpos):
			far_p = r["pos"]
	player.position = far_p
	cam_target = player.position
	var ret := 0
	var full := 0
	for i in 120:
		await _wait(0.1)
	for g: Goblin in _alive_gob(pack):
		if g.state == "return" or g.state == "idle":
			ret += 1
		if g.state == "idle" and g.hp >= g.max_hp - 0.5:
			full += 1
	var sts: Array = []
	for g: Goblin in _alive_gob(pack):
		sts.append("%s:%s(%.0fm)" % [g.role, g.state, g.position.distance_to(g.home)])
	print("T leash states=", sts)
	print("T leash: back_or_returning=", ret, "/", _alive_gob(pack).size(), " home_full_hp=", full)
	if ret < _alive_gob(pack).size():
		ok = false
	print("WILDSTEST ", "OK" if ok else "FAIL")
	get_tree().quit()

func _alive_gob(list: Array) -> Array:
	var out: Array = []
	for g in list:
		if is_instance_valid(g) and not (g as Goblin).dead:
			out.append(g)
	return out


# ───────── (12-04) 은신처 둥근 홀 점검 (이슈 #35) ─────────
## 게임 카메라로 문 · 가운데 깔개 · 창고 쪽 · 쉼터 쪽을 찍고, 홀 전체를 한 장 찍는다.
func _hideouttest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.6)
	hud.close_modal()
	var hz: HomeZone = zone
	var spots := {"h1_gates": Vector3(0, 0, -6), "h2_center": Vector3(0, 0, 2.5), "h3_stash": Vector3(-5, 0, -3.5), "h4_rest": Vector3(4, 0, 4.5)}
	for k: String in spots:
		player.position = hz.L(spots[k])
		cam_target = player.position
		await _wait(0.6)
		await _shot(k)
	var keep := cam.size
	cam.size = 26.0
	player.position = hz.C
	cam_target = player.position
	await _wait(0.6)
	await _shot("h0_wide")
	cam.size = keep
	print("T hideout ok")
	get_tree().quit()


# ───────── 점검: 치유 물약 개편 · 연금술사 제작 · 금화 (12-04 이슈 #36) ─────────
func _potiontest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	hud.close_modal()
	await _wait(0.5)
	print("T new char pot_lo=", Game.potions("lo"), " pot_hi=", Game.potions("hi"), " gold=", Game.gold(), " stash_gold=", Game.count_in("stash", ItemDB.GOLD_BASE), " has_vault=", Game.p.has("gold"))
	# ── 금화: 은신처 내기·받기
	Game.debug_set_gold(500)
	var paid := Game.pay(120)
	var over := Game.pay(100000)
	print("T pay ok=", paid, " over_blocked=", not over, " left=", Game.gold())
	Game.give_gold(25000, ["stash"])
	var stacks: Array = (Game.p["stash"] as Array).filter(func(o: Dictionary) -> bool: return ItemDB.is_gold(o)).map(func(o: Dictionary) -> int: return ItemDB.count(o))
	print("T gold stacks=", stacks, " total=", Game.gold(), " sell_price=", ItemDB.sell_price({"base": ItemDB.GOLD_BASE, "n": 10}))
	# ── 제작
	Game.debug_set_gold(0)
	var fail0 := Game.brew("lo")
	for b: String in ["blood_herb", "life_moss", "beast_essence"]:
		var m := ItemDB.make_mat(b, Game.next_uid())
		m["n"] = 10
		Game._place("stash", m)
	var mx_lo := Game.brew_max("lo")
	var mx_hi := Game.brew_max("hi")
	var ok_lo := Game.brew("lo", 2)
	var ok_hi := Game.brew("hi", 1)
	print("T brew no-mat=", not fail0, " max lo/hi=", mx_lo, "/", mx_hi, " ok=", ok_lo, ok_hi, " pots lo/hi=", Game.potions("lo"), "/", Game.potions("hi"),
		" left herb/moss/ess=", Game.count_base("blood_herb"), "/", Game.count_base("life_moss"), "/", Game.count_base("beast_essence"), " (expect 3/4/9)")
	# ── 미궁: 지속 회복
	start_raid("dungeon")
	hud.close_modal()
	await _wait(0.6)
	Game.debug_god = true
	var mh := Game.max_hp()
	Game.p["hp"] = 1.0
	player.potion_cd = 0.0
	Game.p["pot_sel"] = "lo"
	player.intent["potion"] = true
	await _wait(0.1)
	var hp_1s := float(Game.p["hp"])
	player.hurt_ms = Time.get_ticks_msec()   # 맞아도 안 끊긴다
	await _wait(10.5)
	var got_lo := float(Game.p["hp"]) - 1.0
	print("T hot lo after0.1s=%.1f total=%.1f expect=%.1f maxhp_same=%s" % [hp_1s - 1.0, got_lo, mh * 0.15, str(is_equal_approx(mh, Game.max_hp()))])
	var c_before := Game.potions_total()
	player.intent["potion"] = true
	await _wait(0.1)
	print("T shared cd blocked=", Game.potions_total() == c_before, " cd=", int(player.potion_cd))
	Game.p["hp"] = 1.0
	player.potion_cd = 0.0
	Game.cycle_potion_sel()
	player.intent["potion"] = true
	await _wait(10.5)
	print("T hot hi total=%.1f expect=%.1f sel=%s" % [float(Game.p["hp"]) - 1.0, mh * 0.25, Game.potion_sel()])
	await _shot("p1_potion_btn")
	# ── 미궁 금화: 가방만 쓴다
	Game.give_gold(300, ["bag"])
	print("T raid gold(bag only)=", Game.gold(), " pay_bag=", Game.pay(100), " bag_left=", Game.count_in("bag", ItemDB.GOLD_BASE), " stash_gold_same=", Game.count_in("stash", ItemDB.GOLD_BASE))
	Game.debug_god = false
	var r := Game.die_in_raid()
	print("T died lost_pots=", r.get("lost_potions"), " bag_gold=", Game.count_in("bag", ItemDB.GOLD_BASE), " stash_gold=", Game.count_in("stash", ItemDB.GOLD_BASE), " pots=", Game.potions_total())
	goto_zone("village")
	await _wait(0.5)
	# ── 옛 저장 전환
	Game.p["gold"] = 777
	Game.p["potions"] = 4
	Game._migrate()
	print("T migrate gold->stash=", Game.count_in("stash", ItemDB.GOLD_BASE), " pot_lo=", Game.potions("lo"), " vault_gone=", not Game.p.has("gold"))
	# ── 화면: 연금술 작업대 · 창고(금화) · 가방 · 잡화점 · 은신처 작업대 자리
	for b2: String in ["blood_herb", "life_moss", "beast_essence"]:
		var m2 := ItemDB.make_mat(b2, Game.next_uid())
		m2["n"] = 7 if b2 != "beast_essence" else 1
		Game._place("stash", m2)
	Game.give_gold(30, ["bag"])
	hud.close_modal()
	hud.show_alchemy()
	await _wait(0.4)
	await _shot("p2_alchemy")
	hud._alc_n["lo"] = 3
	hud.show_alchemy()
	await _wait(0.3)
	await _shot("p3_alchemy_n3")
	hud._alc_brew("lo", 3)
	await _wait(0.3)
	print("T ui brew pots lo=", Game.potions("lo"), " herb=", Game.count_base("blood_herb"))
	await _shot("p4_alchemy_after")
	hud.close_modal()
	hud.show_inventory(true)
	await _wait(0.5)
	await _shot("p5_stash")
	hud.close_modal()
	hud.show_shop()
	await _wait(0.4)
	await _shot("p6_shop")
	hud.close_modal()
	var hz := zone as HomeZone
	player.position = hz.L(Vector3(-6.6, 0, -0.6))
	cam_target = player.position
	await _wait(1.0)
	await _shot("p7_bench")
	print("POTIONTEST DONE")
	get_tree().quit()


# ───────── (12-04) 고블린 전사 전용 3D 점검 (이슈 #34) ─────────
## 은신처에 고블린 전사 모형 셋을 세워 서 있기 · 공격 · 맞기 · 쓰러지기를 가까이서 찍는다
func _gobtest() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	await _wait(0.6)
	hud.close_modal()
	player.position = zone.spawn + Vector3(0, 0, 1.0)
	var c := player.position + Vector3(0, 0, 1.6)
	var gs: Array[ModelActor] = []
	for i in 3:
		var ga := ModelActor.new()
		zone.add_child(ga)
		ga.position = c + Vector3(-1.6 + 1.6 * i, 0, 0)
		ga.setup_model("goblin")
		gs.append(ga)
	print("T gob set=", gs[0].set_name, " anims=", gs[0].anim.get_animation_list() if gs[0].anim else [])
	var keep := cam.size
	cam.size = 6.0
	cam_target = player.position
	await _wait(0.8)
	await _shot("g1_idle")
	gs[0].play_attack(0.35)
	gs[1].hit_react(1.0)
	gs[2].die()
	await _wait(0.25)
	await _shot("g2_attack_hit_die")
	await _wait(1.2)
	await _shot("g3_after")
	cam.size = keep
	print("T gob ok")
	get_tree().quit()

# ───────── 점검: 새 1층 (12-04 20:57 팀장님) — 큰 방 · 넓은 통로 · 고블린 소수 정예 · 아래층 막힘 ─────────
func _f1_map_png(path: String) -> void:
	var z := zone as DungeonZone
	var k := 6
	var img := Image.create(z.gw * k, z.gh * k, false, Image.FORMAT_RGB8)
	img.fill(Color(0.08, 0.08, 0.1))
	for x in z.gw:
		for y in z.gh:
			if not z.is_blocked(x, y):
				img.fill_rect(Rect2i(x * k, y * k, k, k), Color(0.62, 0.6, 0.56))
	for ri in z.rooms.size():
		var r: Rect2i = z.rooms[ri]
		var c := Color(0.45, 0.65, 1.0) if ri == 0 else Color(0.78, 0.75, 0.68)
		img.fill_rect(Rect2i(r.position.x * k, r.position.y * k, r.size.x * k, 2), c)
	for it: Dictionary in z.interactables:
		var pp: Vector3 = it["pos"]
		var col := Color(1.0, 0.85, 0.2) if bool(it.get("chest", false)) else Color(0.3, 1.0, 0.4)
		img.fill_rect(Rect2i(int(pp.x * k) - 6, int(pp.z * k) - 6, 12, 12), col)
	for m in z.monsters:
		if is_instance_valid(m):
			var mc := Color(0.95, 0.2, 0.2) if String(m.type_id) == "goblin" else (Color(1.0, 0.5, 0.15) if String(m.type_id) == "goblin_archer" else Color(0.8, 0.3, 1.0))
			img.fill_rect(Rect2i(int(m.position.x * k) - 4, int(m.position.z * k) - 4, 9, 9), mc)
	img.fill_rect(Rect2i(int(z.stairs_pos.x * k) - 7, int(z.stairs_pos.z * k) - 7, 14, 14), Color(0.55, 0.55, 0.6))
	img.fill_rect(Rect2i(int(z.spawn.x * k) - 7, int(z.spawn.z * k) - 7, 14, 14), Color(0.3, 0.6, 1.0))
	img.save_png(path)

func _f1test() -> void:
	await _wait(0.5)
	hud.close_modal()
	Game.new_character("모험가", "knight", 0)
	start_game()
	hud.close_modal()
	await _wait(0.4)
	for run in 3:
		start_raid("dungeon")
		hud.close_modal()
		await _wait(0.8)
		var z := zone as DungeonZone
		var sizes: Array = z.rooms.map(func(r: Rect2i) -> String: return "%dx%d" % [r.size.x, r.size.y])
		var types := {}
		for m in z.monsters:
			types[String(m.type_id)] = int(types.get(String(m.type_id), 0)) + 1
		var desc := false
		for it: Dictionary in z.interactables:
			if String(it.get("prompt", "")).contains("내려가"):
				desc = true
		print("T f1 run=", run, " info=", z.f1_info, " sizes=", sizes, " mons=", types, " descent=", desc, " depth=", Game.depth())
		_f1_map_png("/tmp/shots/f1_map_%d.png" % run)
		if run == 0:
			await _shot("f1_start")
			# 큰 방 하나로 옮겨 고블린 무리를 본다 (몬스터는 잠깐 멈춤)
			var big := 1
			for i in range(1, z.rooms.size()):
				if z.rooms[i].get_area() > z.rooms[big].get_area():
					big = i
			for m in z.monsters:
				m.set_physics_process(false)
				m.set_process(false)
			var rc: Vector3 = z._center(z.rooms[big])
			await _shot("f1_start_room")
			player.position = rc + Vector3(-3.0, 0, 3.5)
			cam_target = player.position
			await _wait(0.8)
			hud._dbg_reveal()
			await _shot("f1_room_dark")
			test_no_dark = true
			await _wait(0.3)
			await _shot("f1_room")
			test_no_dark = false
			hud.toggle_map()
			await _wait(0.4)
			await _shot("f1_bigmap")
			hud.toggle_map()
		if run == 0:
			# 고블린 전사 공격 흐름: 평타(예고 없음)와 강타(부채꼴) 횟수
			for m in z.monsters:
				m.set_physics_process(true)
				m.set_process(true)
			Game.debug_god = true
			var gw: Goblin = null
			for m in z.monsters:
				if m is Goblin and (m as Goblin).role == "warrior":
					gw = m
					break
			if gw:
				gw.position = player.position + Vector3(1.2, 0, 0)
				gw.home = gw.position   # 구역 밖으로 옮겨 놓으면 바로 집에 돌아가므로 집도 함께 옮긴다
				gw.state = "fight"
				var cnt := {}
				var was := false
				var t_end := Time.get_ticks_msec() + 15000
				var tele_auto := 0
				while Time.get_ticks_msec() < t_end and not gw.dead:
					await get_tree().process_frame
					var on := gw.state == "windup"
					if on and not was:
						cnt[gw.attack_kind] = int(cnt.get(gw.attack_kind, 0)) + 1
						if gw.attack_kind == "auto" and gw.tele != null:
							tele_auto += 1
						if gw.attack_kind == "smash":
							await _shot("f1_smash")
					was = on
				print("T goblin 15s attacks=", cnt, " auto_with_floor_mark=", tele_auto)
			Game.debug_god = false
		goto_zone("village")
		await _wait(0.4)
	print("F1TEST DONE")
	get_tree().quit()
