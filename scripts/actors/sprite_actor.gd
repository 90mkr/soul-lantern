class_name SpriteActor
extends Humanoid
## 그림(도트 스프라이트)으로 그리는 캐릭터. Humanoid(상자 모형)와 같은 창구를 써서 서로 갈아 끼울 수 있다.
## 방향은 좌우 뒤집기만 한다(그림 기본 방향 = 오른쪽).

const SETS := {
	"hero_m": {"idle": "hero_m_idle", "walk": "hero_m_walk", "attack": "hero_m_attack", "block": "hero_m_block", "h": 1.75},
	"hero_f": {"idle": "hero_f_idle", "walk": "hero_f_walk", "attack": "hero_f_attack", "block": "hero_f_block", "h": 1.75},
	"rat": {"idle": "rat_idle", "attack": "rat_attack", "h": 0.62, "shadow": 0.45},
	"skeleton": {"idle": "skel_idle", "attack": "skel_attack", "h": 1.7},
	"thief": {"idle": "thief_idle", "attack": "thief_attack", "h": 1.65},
	"boss": {"idle": "boss_idle", "h": 4.6, "shadow": 1.4},
	"npc_priest": {"idle": "npc_priest", "h": 1.75},
	"npc_smith": {"idle": "npc_smith", "h": 1.75},
	"npc_merchant": {"idle": "npc_merchant", "h": 1.7},
	"npc_scholar": {"idle": "npc_scholar", "h": 1.75},
	"npc_keeper": {"idle": "npc_keeper", "h": 1.65},
	"npc_instructor": {"idle": "npc_instructor", "h": 1.8},
	"npc_gatekeeper": {"idle": "npc_gatekeeper", "h": 1.85},
}

var spr: Sprite3D
var frames: Dictionary = {}
var height := 1.7
var flip := false
var anim_t := 0.0
var shadow: MeshInstance3D

static func available(set_name: String) -> bool:
	return SETS.has(set_name) and Art.tex("sprites/" + String(SETS[set_name]["idle"])) != null

func setup_sprite(set_name: String) -> void:
	var s: Dictionary = SETS[set_name]
	for k: String in ["idle", "walk", "attack", "block"]:
		if s.has(k):
			var t := Art.tex("sprites/" + String(s[k]))
			if t and set_name.begins_with("hero"):
				var hi := int(Game.p.get("hair", 0)) % Game.HAIR_COLORS.size()
				t = Art.hair_tex("sprites/" + String(s[k]), hi, Game.HAIR_COLORS[hi])
			if t:
				frames[k] = t
	height = float(s["h"])
	base_s = height / 1.7
	spr = Sprite3D.new()
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.shaded = true
	spr.double_sided = true
	spr.centered = true
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON   # (12-05) 해 방향으로 몸 모양 그림자
	add_child(spr)
	_set_frame("idle")
	shadow = Art.fan(float(s.get("shadow", 0.42)), 360.0, Color(0, 0, 0, 0.24))
	shadow.scale = Vector3(1.0, 1.0, 0.6)
	shadow.position.y = 0.03
	add_child(shadow)

func set_lit(dark: bool) -> void:
	if spr:
		spr.shaded = dark

func _set_frame(k: String) -> void:
	var t: Texture2D = frames.get(k, frames.get("idle"))
	if t == null or spr.texture == t:
		return
	# 모든 프레임의 키를 같게 맞춘다 (가장 높은 기본 그림 기준)
	var ref: Texture2D = frames["idle"]
	spr.texture = t
	spr.pixel_size = height / float(ref.get_height())
	spr.offset = Vector2(0, t.get_height() * 0.5)

func setup(_c: Dictionary) -> void:
	pass

func play_attack(dur: float) -> void:
	attack_t = 0.0
	attack_dur = maxf(0.2, dur * 1.3)

func play_spin() -> void:
	spin_t = 0.0

func flash() -> void:
	flash_t = 0.12

func hit_react(power: float) -> void:
	punch = maxf(punch, power)

func die() -> void:
	dead = true
	dead_t = 0.0

func revive() -> void:
	dead = false
	dead_t = 0.0
	spr.modulate = Color(1, 1, 1)
	spr.scale = Vector3.ONE
	spr.position = Vector3.ZERO

func set_flame_scale(_s: float) -> void:
	pass

func _process(delta: float) -> void:
	if not Perf.on:
		_proc_body(delta)
		return
	var _t0 := Time.get_ticks_usec()
	_proc_body(delta)
	Perf.add("sprite", Time.get_ticks_usec() - _t0)

func _proc_body(delta: float) -> void:
	if spr == null:
		return
	# 좌우 방향
	var cam := get_viewport().get_camera_3d()
	var side := global_transform.basis.z.dot(cam.global_transform.basis.x) if cam else global_transform.basis.z.x
	if side < -0.12:
		flip = true
	elif side > 0.12:
		flip = false
	spr.flip_h = flip
	if shadow:
		shadow.visible = ModelActor.blob_on   # (12-05) 해 그림자가 지는 맵에선 발밑 둥근 그림자 끔
	var col := Color(1, 1, 1)
	if flash_t > 0.0:
		flash_t -= delta
		col = Color(3.2, 3.2, 3.2)
	if dead:
		dead_t += delta
		var k := minf(1.0, dead_t / 0.35)
		spr.scale = Vector3(1.0 + 0.25 * k, 1.0 - 0.75 * k, 1.0)
		spr.modulate = Color(1, 1, 1).lerp(Color(0.25, 0.27, 0.35), k)
		shadow.scale = Vector3(1.0 - k * 0.5, 1.0, 0.6 - k * 0.3)
		return
	spr.modulate = col
	var sx := 1.0
	var sy := 1.0
	if punch > 0.0:
		punch = maxf(0.0, punch - delta * 6.5)
		var pw := punch * punch
		sx += 0.3 * pw
		sy -= 0.22 * pw
	anim_t += delta
	var frame := "idle"
	var bob := 0.0
	if moving:
		walk_t += delta * 11.0
		bob = absf(sin(walk_t)) * 0.07
		if frames.has("walk") and fposmod(walk_t, TAU) > PI:
			frame = "walk"
		sy *= 1.0 - 0.04 * absf(sin(walk_t))
	else:
		sy *= 1.0 + sin(anim_t * 2.6) * 0.018
	if blocking:
		frame = "block"
	if attack_t >= 0.0:
		attack_t += delta / attack_dur
		frame = "attack"
		var k2 := clampf(attack_t, 0.0, 1.0)
		sx *= 1.0 + 0.12 * sin(k2 * PI)
		if attack_t >= 1.0:
			attack_t = -1.0
	if spin_t >= 0.0:
		spin_t += delta / 0.35
		frame = "attack"
		spr.flip_h = int(spin_t * 6.0) % 2 == 1
		if spin_t >= 1.0:
			spin_t = -1.0
	_set_frame(frame)
	spr.scale = Vector3(sx, sy, 1.0)
	spr.position = Vector3(0, bob, 0)
